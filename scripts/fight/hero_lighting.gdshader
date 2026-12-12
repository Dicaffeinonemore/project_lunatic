// 영웅 조명: 구역별 색조 + 불빛 쪽 테두리(림 라이트) + 피격 번쩍임.
// 값은 배경 메타데이터(assets/prologue/maps/zones.json의 lighting)에서 온다.
// 구 게임 godot/phase2/presentation/hero_env_rim.gdshader(legacy-final)를 옮기고 flash를 더했다.
//
// 주의: fragment()의 COLOR는 이미 "정점 색 × 텍스처"다. 텍스처를 직접 읽어 다시 곱하면 색이 제곱돼 어두워지므로
// 정점 색(모듈레이트)은 vertex()에서 따로 넘겨받는다.
shader_type canvas_item;

uniform vec3 tint_color = vec3(1.05, 0.96, 0.89);
uniform float tint_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec3 rim_color = vec3(1.0, 0.48, 0.16);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.0;
// 아틀라스 px 단위
uniform float rim_width : hint_range(0.5, 6.0) = 2.0;
// 화면 기준 빛 방향(위가 -y)
uniform vec2 light_dir = vec2(0.18, -0.98);
// 몸이 좌우 반전돼 그려지면 -1 (텍스처 좌표의 빛 방향을 맞춘다)
uniform float facing = 1.0;
uniform float flash = 0.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a <= 0.01) {
		COLOR = vec4(0.0);
	} else {
		float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
		// 따뜻한 색조는 중간·밝은 톤에만 준다 (검은 외곽선은 그대로)
		float tint_mask = smoothstep(0.05, 0.22, lum) * tint_strength;
		vec3 col = mix(tex.rgb, tex.rgb * tint_color, tint_mask);

		if (rim_strength > 0.001) {
			vec2 dir = normalize(vec2(light_dir.x * facing, light_dir.y));
			// 빛 방향 ±35°도 함께 봐서 둥근 어깨·투구·머리카락 윗선을 잡는다
			float c = 0.81915;
			float s = 0.57358;
			vec2 dir_l = vec2(dir.x * c - dir.y * s, dir.x * s + dir.y * c);
			vec2 dir_r = vec2(dir.x * c + dir.y * s, -dir.x * s + dir.y * c);
			vec2 step_uv = TEXTURE_PIXEL_SIZE * rim_width;
			float a_c = texture(TEXTURE, UV + dir * step_uv).a;
			float a_l = texture(TEXTURE, UV + dir_l * step_uv).a;
			float a_r = texture(TEXTURE, UV + dir_r * step_uv).a;
			float a_inner = texture(TEXTURE, UV + dir * (step_uv * 0.5)).a;
			float edge_main = 1.0 - min(a_c, min(a_l, a_r));
			float edge_soft = 1.0 - a_inner;
			float rim_edge = clamp(max(edge_main, edge_soft * 0.9), 0.0, 1.0);
			float surface_weight = 0.45 + 0.55 * smoothstep(0.02, 0.25, lum);
			col += rim_color * (rim_edge * rim_strength * surface_weight);
		}

		col = mix(col, vec3(1.0), clamp(flash, 0.0, 1.0));
		COLOR = vec4(col * v_modulate.rgb, tex.a * v_modulate.a);
	}
}
