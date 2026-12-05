# 배경 음악 출처

파일 곡은 `src/hub/bgm.gd` 가 틀고(없으면 합성곡), 게임 안 음량 창 아래에 지금 곡의 출처가 나온다(`Bgm.CREDITS`).
앞 150초 안에서 끊김 없는 고리로 자르고(-20 LUFS), `_t1` · `_t2` 는 급할 때 쓰는 빠른 판(음높이 그대로)이다.
만드는 법: `tools/bgm_fetch.py` → `tools/bgm_pool.py` → earshot `tools/bgm_pick.py` → `sh tools/bgm_make.sh <곡> <후보> [배수…]`.
`bgm_hub` 은 우리가 만든 곡(이세계 던전에서 하렘을 `isekai-party/sound/bgm/feyen.ogg`, 12-06 사용자 선택 — 파일 통째로 고리, -1.2dB)이라 출처 표시 없음.
`bgm_sky` 도 우리 곡 — 말포이 시험곡 심포닉 메탈 「검은 지팡이」(`_tools/orch/song_metal.py` → `_source/villainess-malfoy/sound/orch/metal_demo_v2.wav`, 12-06 사용자 선택). 도입 1~4마디는 한 번, 5~20마디(27.4초)를 고리로(끝 D → 5마디 Gm), 끝 잔향은 고리 앞에 겹침, -12.7dB.
떡 하나 주면 안 잡아먹지(`tiger` · `tiger_sky`) · 강호일생(`gangho`, 12-06 사용자 — 받은 곡 Oriente 대신 예전 곡)은 합성곡 그대로.

| 파일 | 곡 | 만든 이 | 라이선스 | 원본 |
|---|---|---|---|---|
| `bgm_jelly` | Carefree | Kevin MacLeod | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | https://incompetech.com |
| `bgm_runner` | Adventures of the Deaf Dreamer (Instrumental) | Josh Woodward | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | https://www.jamendo.com/track/626392 |
| `bgm_arcana` | harpe de rêve | Adragante | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | https://www.jamendo.com/track/1077038 |
| `bgm_bubble` | Dreamy Flashback | Kevin MacLeod | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | https://incompetech.com |
| `bgm_burger` | Swinging Around | Daniel Bautista | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | https://www.jamendo.com/track/2126278 |
