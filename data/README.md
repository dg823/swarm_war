# data 폴더

음악, 효과음, 영상, 지형 그림을 여기에 넣습니다. 없는 파일은 건너뛰므로 비어 있어도 실행됩니다.
이름과 만드는 법(GPT 프롬프트)은 `docs/MEDIA_PROMPTS.md`를 보세요.

| 파일 | 쓰는 곳 |
|---|---|
| `bgm_menu.mp3` | 설정 화면 배경 음악 (반복) |
| `bgm_battle.mp3` | 전투 배경 음악 (반복, 교전이 많을수록 커짐) |
| `sfx_clash.wav` `sfx_death.wav` | 교전 타격, 개체 사망 (화면 위치에 따라 좌우) |
| `sfx_command.wav` | 지휘 명령, 전투 시작 |
| `sfx_alert.wav` | 주요 교전 경보 |
| `sfx_victory.wav` `sfx_defeat.wav` | 승리, 패배 |
| `intro.mp4` | 설정 화면 뒤 영상 (반복, 소리 없이) |
| `victory.mp4` | 결과 화면 영상 (검은 배경, 종족 색으로 물들여 더하기 합성) |
| `ground.png` 또는 `ground.jpg` | (선택) 지형 그림. 없으면 noise 지형 |

사운드는 `.mp3`/`.wav` 둘 다 됩니다. 폴더와 파일 이름은 영문으로 씁니다.
