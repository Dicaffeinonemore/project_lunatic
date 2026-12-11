// 바렐 Rika AI 모션 (assets/barel/rika-source → tools/build-barel-rika.py → barel-rika-data.js)
// 모든 시트는 서 있는 자세(0번)에서 시작하므로, 게임에서는 동작이 시작되는 장부터 재생한다.
// 타임라인: [시트의 장 번호(0부터), 그 장이 끝나는 ms] 목록. 판정 시점은 combat-data.js / game.js 와 맞춘다.
(function(root){
  'use strict';
  const clips={};
  // ?barelRika=off 이면 이전 모션(BarelCombo0 등)으로 그린다 — 이전 모션 검사용
  let mode=(root.location?.search&&new URLSearchParams(root.location.search).get('barelRika'))||root.BAREL_RIKA_CONFIG?.mode||'rika';
  if(!['rika','off'].includes(mode))mode='rika';
  for(const [name,clip] of Object.entries(root.BAREL_RIKA_DATA||{})){
    const image=new Image();image.src=clip.path;
    clips[name]={...clip,image,frames:clip.frames.map((f,index)=>({image,atlas:f.atlas,anchor:f.anchor,renderScale:clip.renderScale,smooth:true,clip:name,index}))};
  }
  const TIMELINES={
    // 지상 3연타: 판정 시작(일섬 128.5 / 역일섬 105 / 참격 249ms)에 칼이 지나가는 장이 오도록
    combo0:[[2,25],[3,50],[4,80],[6,125],[7,210],[8,280],[9,350]],
    combo1:[[0,35],[1,70],[2,105],[3,165],[4,215],[5,260],[6,310]],                          // 2타 7장: 앞으로 겨눈 칼을 위로 올려벤다
    combo2:[[1,30],[2,60],[3,90],[4,120],[5,150],[7,180],[9,210],[11,240],[12,270],[13,320],[14,420],[15,680]],
    // 공중 베기: 착지할 때까지 마지막 장 유지
    air:[[1,50],[5,100],[6,170],[7,400]],
    dash:[[5,30],[6,70],[7,110],[8,150],[9,190]],
    cast:[[1,60],[2,120],[3,180],[4,240],[5,300],[6,380],[7,470],[8,560],[9,640]],
    skill:{
      // 견제 찌르기 23장: 4 칼을 내림 → 5~11 웅크려 칼을 뒤로 당김 → 12 칼을 들어 → 13 찌르기
      // → 14 칼끝 초승달(220ms 판정 시작) → 15 뻗은 채(~320ms 판정 끝) → 16~18 거둠 → 19 선다
      thrust:[[4,30],[5,60],[7,100],[9,130],[11,165],[12,200],[13,220],[14,270],[15,320],[16,370],[17,420],[18,460],[19,520]],
      slam:[[0,45],[1,90],[2,135],[3,180],[4,230],[5,280],[6,330],[7,430],[8,560],[9,820]], // 내려찍기 착지: 330ms
      // 회전 베기 25장: 2~8 몸을 틀어 칼을 뒤로 겨눔 → 9 회전 → 10 첫 베기(200) → 11~13 회오리
      // → 14 큰 회오리(330) → 15~16 → 17 큰 회오리(460) → 18 남은 바람 → 19~21 칼을 거두고 선다
      whirl:[[2,35],[3,70],[4,105],[5,135],[7,165],[9,195],[10,230],[11,265],[12,300],[13,330],[14,370],[15,410],
             [16,450],[17,495],[18,550],[19,620],[20,690],[21,760]],
      leap:[[1,60],[2,120],[3,210],[4,300],[5,390],[6,470],[7,530],[8,560],[9,960]],           // 560ms 착지 일격
      redwave:[[2,40],[3,90],[4,140],[5,190],[6,240],[7,300],[8,450],[9,720]],                  // 예전 흑월참 4타 시트의 수평 베기 (300ms 발사)
    },
    // 대시 찌르기 25장 (틱 단위로 적고 ms 로 바꾼다. combat-data.js dashAttack: 이동 3~17틱, 판정 14~23틱, 끝 47틱)
    // 3 웅크려 칼 당김 → 5 → 6 돌진 바람(이동) → 7 찌르기 불꽃(14틱 판정) → 8~10·12 뻗은 채 → 18 거둠 → 19 일어섬
    dashThrust:[[3,3],[5,7],[6,14],[7,17],[8,20],[9,23],[10,29],[12,35],[18,41],[19,47]].map(([i,tick])=>[i,tick*1000/60]),
    // 흑월참 (game.js SPECIAL: 돌진 450~620, 베기 620+213.3k 에서 +80/+80/+160ms 적중, 마무리 1580, 끝 2100)
    // 시동 16장: 3 칼에 붉은 기운 → 4~6 검은 기운 → 7~12 웅크려 칼을 뒤로 → 13~14 초승달을 두르고 돌진(450~620)
    special1:[[3,60],[4,120],[5,180],[6,240],[7,290],[8,330],[9,370],[10,400],[11,425],[12,450],[13,510],[14,620]],
    // 3연 베기 25장: 5 칼을 내림 → 6 올려베는 큰 초승달(700) → 7~9 → 11~13 몸을 틀어 → 14 수평 고리(913)
    // → 15~21 고리를 이어 돌리고 낮게 → 22 머리 위 초승달 → 23 내려벤 초승달·땅 충격(1207) → 24
    special2:[[5,650],[6,710],[7,745],[8,775],[9,800],[11,830],[12,860],[13,895],[14,935],[15,970],[16,1000],
              [17,1030],[18,1060],[19,1090],[20,1120],[21,1150],[22,1195],[23,1235],[24,1260]],
    // 마무리 25장: 2~4 칼에 붉은 기운·올려벰 → 5~9 검붉은 초승달이 흩어짐 → 10~12 칼을 뒤로 낮게 모음
    // → 13 크게 내리침 → 14 거대한 초승달·땅 충격(1580) → 15~20 검기 파도 → 21~24 흩어짐
    special3:[[2,1285],[3,1315],[4,1345],[5,1385],[6,1415],[7,1440],[8,1465],[9,1490],[10,1510],[11,1530],[12,1550],
              [13,1580],[14,1630],[15,1690],[16,1750],[17,1800],[18,1850],[19,1900],[20,1950],[21,1990],[22,2030],
              [23,2065],[24,2100]],
  };
  const IDLE_FRAME_MS=130;   // 대기 10장 × 130ms = 1300ms 반복 (이전 바렐 대기와 같은 호흡)
  const SPECIAL_DEFAULT={slashFromMs:620,slashMs:640/3,slashHitMs:[80,80,160],finMs:1580};
  // 이펙트가 그림 안에 그려진 새 AutoSprite 시트: barel-runtime.js 가 예전 이펙트(moon·slash·impact)를 덧그리지 않는다
  const BAKED_FX=new Set(['whirl','thrust','dashThrust','special1','special2','special3']);
  const ready=c=>c&&c.image.complete&&c.image.naturalWidth;
  function frame(name,index){
    const c=clips[name];
    if(!ready(c))return null;
    return c.frames[Math.max(0,Math.min(c.frames.length-1,index|0))];
  }
  function onTimeline(name,timeline,ms){
    for(const [index,end] of timeline)if(ms<end)return frame(name,index);
    return frame(name,timeline[timeline.length-1][0]);
  }
  function specialFrame(ms){
    const S=root.SPECIAL_TIMING||SPECIAL_DEFAULT,end=S.slashFromMs+S.slashMs*S.slashHitMs.length;
    if(ms<S.slashFromMs)return onTimeline('special1',TIMELINES.special1,ms);
    if(ms<end)return onTimeline('special2',TIMELINES.special2,ms);
    return onTimeline('special3',TIMELINES.special3,ms);
  }
  // BarelJump 의 1~10장 선택(도약 준비·상승·정점·낙하·착지)을 새 점프 시트로 옮긴다
  const JUMP_FROM_LEGACY=[3,3,4,5,5,6,6,7,7,8,9];
  function jumpFrame(actor,allowLanding){
    const legacy=root.BarelJump?.sourceFrame?.(actor,allowLanding);
    if(legacy)return frame('jump',JUMP_FROM_LEGACY[legacy]);
    if(actor.z>0)return frame('jump',actor.vz>0?5:7);
    return null;
  }
  function downFrame(actor){
    if(actor.z>0)return frame('down',actor.t<3?1:actor.t<6?2:actor.vz>0?3:4);
    // 착지 → 누움 → 기상 직전에 상체를 일으킨다 (getupAfterTicks 55)
    const t=actor.t;
    return frame('down',t<22?5:t<36?6:t<44?7:t<50?8:9);
  }
  root.BarelRika={
    clips,TIMELINES,
    bakedFx(frame){return !!frame&&BAKED_FX.has(frame.clip);},
    ready(){return Object.values(clips).every(ready);},
    setMode(value){if(!['rika','off'].includes(value))throw Error('Unknown Barel Rika mode');mode=value;},
    status(){return {mode,loaded:Object.values(clips).every(ready)};},
    frameFor(actor,tickMs,elapsedMs,allowLanding=true){
      if(mode!=='rika'||!actor||actor.characterId&&actor.characterId!=='barel'||!Number.isFinite(tickMs))return null;
      const t=actor.t*tickMs;
      switch(actor.st){
        case 'atk':
          if(actor.atk==='air')return onTimeline('air',TIMELINES.air,t);
          {const id={c1:'combo0',c2:'combo1',c3:'combo2'}[actor.atk]||'combo'+(actor.combo|0);
           return TIMELINES[id]?onTimeline(id,TIMELINES[id],t):null;}
        case 'dash_attack':return onTimeline('dashThrust',TIMELINES.dashThrust,actor.t*1000/60);
        case 'skill':return TIMELINES.skill[actor.skill]?onTimeline(actor.skill,TIMELINES.skill[actor.skill],t):null;
        case 'special':return specialFrame(t);
        case 'cast':return onTimeline('cast',TIMELINES.cast,t);
        case 'dash':return onTimeline('dash',TIMELINES.dash,t);
        case 'hurt':{
          const u=Math.min(.999,Math.max(0,actor.t/(actor.hurtDuration||17)));
          return frame('hurt',1+Math.floor(u*11));
        }
        case 'grabbed':return frame('hurt',[4,5,6,5][Math.floor(t/120)%4]);
        case 'down':return downFrame(actor);
        case 'dead':return frame('down',1+Math.min(6,Math.floor(t/1000*7)));
        default:{
          const jump=jumpFrame(actor,allowLanding);
          if(jump)return jump;
          // 달리기: 숙인 5번째 장으로 출발한 뒤 1~4장을 75ms씩 반복
          if(actor.walk&&actor.running&&ready(clips.run)){const ms=actor.walkTime||0;return frame('run',ms<80?4:Math.floor((ms-80)/75)%4);}
          if(actor.walk)return frame('walk',1+Math.floor(((actor.walkTime||0)%900)/900*11));
          return frame('idle',Math.floor(Math.max(0,elapsedMs||0)/IDLE_FRAME_MS)%clips.idle.frames.length);
        }
      }
    },
    // 캐릭터 선택 화면: 대기 전체 장을 감싸는 고정 테두리
    preview(elapsedMs){
      const c=clips.idle;
      if(mode!=='rika'||!ready(c)||!Number.isFinite(elapsedMs))return null;
      const fs=c.frames,bounds=[Math.min(...fs.map(f=>-f.anchor[0])),Math.min(...fs.map(f=>-f.anchor[1])),
        Math.max(...fs.map(f=>f.atlas[2]-f.anchor[0])),Math.max(...fs.map(f=>f.atlas[3]-f.anchor[1]))];
      return {image:c.image,frame:fs[Math.floor(elapsedMs/IDLE_FRAME_MS)%fs.length],bounds};
    }
  };
})(globalThis);
