// 영웅 조명: 구역별 색조 + 불빛 쪽 테두리(림 라이트) + 피격 번쩍임.
// 값은 배경 메타데이터(assets/prologue/maps/zones.json의 lighting)에서 온다.
shader_type canvas_item;

uniform vec3 tint_color = vec3(1.0);
uniform float tint_strength = 0.0;
uniform vec3 rim_color = vec3(1.0, 0.5, 0.2);
uniform float rim_strength = 0.0;
// 아틀라스 px 단위. 빛이 오는 쪽으로 이만큼 떨어진 곳이 비어 있으면 테두리로 본다.
uniform float rim_width = 4.0;
// 화면 기준 빛 방향(위가 -y). 좌우 반전된 몸은 스크립트가 x 부호를 바꿔 넘긴다.
uniform vec2 light_dir = vec2(0.18, -0.98);
uniform float flash = 0.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	c.rgb = mix(c.rgb, c.rgb * tint_color, tint_strength);
	vec2 off = normalize(light_dir) * rim_width * TEXTURE_PIXEL_SIZE;
	float edge = clamp(c.a - texture(TEXTURE, UV + off).a, 0.0, 1.0);
	c.rgb += rim_color * rim_strength * edge;
	c.rgb = mix(c.rgb, vec3(1.0), clamp(flash, 0.0, 1.0));
	COLOR = c * COLOR;
}
