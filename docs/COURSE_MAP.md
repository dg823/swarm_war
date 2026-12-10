# 수업 내용 ↔ SWARM WAR 코드 대응표

인터랙티브미디어(프로세싱) 수업 CH1~CH17의 내용이 프로젝트 어디에 쓰였는지 정리했습니다.
예제를 그대로 옮기지 않고 **전쟁 시뮬레이션에 필요한 기능**으로 바꿔 넣었습니다.
"기존"은 V1.0까지 이미 있던 부분, "추가"는 이번에 수업 내용을 반영해 넣은 부분입니다.

| 장 | 수업 내용 | 프로젝트에서 | 파일 |
|---|---|---|---|
| CH1 | 프로세싱 구조, 주석, `println()` 디버그 | 기존: 모든 파일 머리 주석, 자체 검증(SelfTest)이 `println`으로 PASS/FAIL 보고 | `SelfTest*.pde` |
| CH2 | `ellipse` `rect` `triangle` `line` `quad` `arc` `beginShape` `stroke`/`fill` | 기존: 개체는 `beginShape(TRIANGLES)`로 종족별 한 번에, 먹이는 `POINTS`. **추가**: 종족 문장(가시 `triangle`, 방패 `arc`·육각형 `beginShape`, 잎 `ellipse`), 바위는 `beginShape`/`vertex` 다각형 | `Renderer`, `Typo` `drawEmblem()`, `Terrain` `drawRock()` |
| CH3 | RGB, 투명도, `color` 자료형, `colorMode(HSB)`, 색상 함수 | 기존: 종족 색, 반투명 효과. **추가**: 전투 열지도 팔레트를 `colorMode(HSB, 360, 100, 100)`로 만듦, 지형을 `lerpColor()`로 칠함, 설정 화면 제목이 HSB로 색이 돎, 결과 화면을 승리 색 듀오톤으로 | `Terrain` `buildPalette()`, `noiseGround()`, `Typo` `drawMenuTitle()` |
| CH4 | `for` / 중첩 `for` / `while`, 변수와 자료형 | 기존: 개체 풀 순회, 격자 탐색, 먹이 생성의 `while (acc >= 1)`. **추가**: 지형 텍스처·열지도 보간·화면 픽셀 복사의 중첩 `for` | `World`, `Ecosystem`, `Terrain` |
| CH5 | `if`/`else if`/`else`, 비교·논리 연산자 | 기존: 개체 상태 AI(공격/도주/지원), 게임 모드 승리 조건. **추가**: 소리 재생 조건(화면 안의 교전만, 최소 간격), 손전등 판정(밝기 문턱값) | `CombatSystem`, `GameMode`, `Sound`, `Cinema` |
| CH6 | `random()`, 캐스팅 `int()`, `noise()` | 기존: 시각 효과는 `random()`(시뮬레이션은 시드가 있는 자체 난수만 써서 재현 가능). **추가**: `noise()`/`noiseSeed()`로 시드마다 다른 등고선 지형, 원을 따라 도는 `noise`로 울퉁불퉁한 바위 | `Effects`, `BattleFx`, `Terrain` |
| CH7 | `setup()`/`draw()`, 변수 증감, 트위닝, 속도·가속도·중력·튕김, `sin`/`cos` 순환 운동 | 기존: 고정 타임스텝 물리(Boids 조향력 = 가속도), 파티클 감속, 명령 표시의 `sin` 맥동. **추가**: 결과 화면 제목 글자가 **중력으로 떨어져 튕김**, 전투 개시 글자의 트위닝(`easeOutBack`), 제목 물결 `sin` | `World`, `BoidsSystem`, `Renderer` `drawOrders()`, `Typo` |
| CH8 | `translate` `rotate` `scale` `pushMatrix`/`popMatrix`, 스택 | 기존: 카메라 `apply()`(이동·확대), 후퇴 화살표 회전. **추가**: 문장 그리기(회전 반복), 글자마다 `translate+rotate+scale` 알림, 결과 화면 문장 회전, 바위 윗면 `translate` | `Camera`, `Renderer`, `Typo` |
| CH9 | 사용자 정의 함수(void, 매개변수, 반환값) | 기존: 시스템별 클래스와 함수. **추가**: `drawEmblem(s)`, `drawEmblemAt()`, `elevation()`(반환값), `clockText()`, `easeOutBack()` | 전체, `Typo`, `Terrain` |
| CH10 | `PFont` `createFont` `textFont` `textSize` `textAlign` `textLeading` `textWidth`, `String` 배열, 텍스트 모션 | 기존: 한글 UI 글꼴, HUD. **추가**: 제목용 굵은 글꼴 `titleFont`, 글자 단위 모션(전투 개시·결과 제목), 통계를 `String[]` + `join` + `textLeading(27)`으로 타자기처럼 | `swarm_war`, `Typo` |
| CH11 | `mouseX/Y`, `pmouseX/Y`, `dist()`, 이징, 롤오버, `mousePressed`/`mouseButton`, `key`/`keyCode`, 이벤트 함수 | 기존: 클릭 명령, 휠 확대, 키 조작, 개체 선택. **추가**: 가운데 버튼 **드래그 이동**(`mouseDragged` + `pmouseX`), 설정 화면 **롤오버**(`mouseMoved`)와 클릭·휠 조작, 음악 음량·손전등 위치의 **이징** | `swarm_war`, `Setup`, `Sound`, `Cinema` |
| CH13 | `PImage` `loadImage` `image` `tint` `filter(GRAY/INVERT/BLUR)` `blend` 합성, `pixels[]` `loadPixels`/`updatePixels`, `get()`, 시간 함수 | 기존: HUD를 `PGraphics`에 그려 이미지로 복사. **추가**: 지형을 `pixels[]`로 만들고 `resize`+`filter(BLUR)`, 화면 `pixels[]`에 지형·열지도를 직접 씀, `data/ground.png`를 `loadImage`→`filter(GRAY)`→재채색, 문장을 `tint()`로 종족 색, 결과 화면 스냅샷 `filter(GRAY)`→듀오톤→`filter(BLUR)`, 승리 영상 **ADD 합성**(픽셀 단위), 파일 이름에 `year()`~`second()` | `Terrain`, `Typo` `Finale`, `Cinema` `coverBlit()`, `Output` |
| CH14 | `Movie`(loop, play, read, available), `Capture`(list, start, read), 밝은 픽셀 추적, 실루엣(문턱값) | **추가**: 영상 재생을 라이브러리 없이 **프레임 그림 시퀀스**로 구현(CH13 이미지 시퀀스 애니메이션을 영상 크기로 : 읽기 스레드 2개로 앞 그림을 미리 읽기(처음엔 `requestImage`였으나 재생이 멈춰 바꿈), 시간으로 프레임 번호, 반복/한 번 재생). 켜면 **시작 인트로**(전체 화면 + 제목 글자 모션), 설정 화면 뒤 반복, 결과 화면 **승리 영상** 합성. 웹캠 **손전등 지휘**(`Capture`, 밝은 점 추적, 실루엣)는 Video 라이브러리가 필요해 선택 파일 `extras/Webcam.pde`로 | `Cinema`, `extras/Webcam` |
| CH15 | 사운드 재생(loop, pause, 음량), 버퍼 값으로 파형 시각화 (수업은 Minim) | **추가**: 설치 없이 돌도록 Minim 대신 Java 기본 `javax.sound`(Clip)로 같은 기능 : 메뉴/전투 **배경 음악**(전투 강도에 따라 음량, 이징 전환), **효과음**(교전·사망은 화면 위치에 따라 좌우, 겹쳐 나도록 재생기 여러 개), 경보·승리·패배, 음악 파일의 소리 값(PCM)을 읽어 그리는 **음향 스코프**, 주요 교전 고리가 음량에 맞춰 커짐 | `Sound`, `WarView` `drawHotspot()` |
| CH17 | `saveFrame("####")`, 무비 메이커, `beginRecord(PDF)`, 애플리케이션 내보내기 | 기존: 통계 CSV(`createWriter`), 실행 파일 내보내기(README). **추가**: `P` 스크린샷, `I` 연속 프레임 녹화(무비 메이커 재료), `J` 전장 **벡터 PDF** | `Output`, `Observe` |

## 새로 추가한 기능 한눈에

| 키 | 기능 | 수업 |
|---|---|---|
| `Y` | 지형 켜기/끄기 (noise 등고선, 또는 `data/ground.png`) | CH6, CH13 |
| `K` | 전투 열지도 (최근 교전·전사 밀도, HSB 팔레트) | CH3, CH13 |
| `U` | 소리 켜기/끄기 (음악, 효과음, 음향 스코프) | CH15 |
| `]` | 손전등 지휘 (웹캠의 가장 밝은 점, 선택 : Video 라이브러리 + `extras/Webcam.pde`) | CH14 |
| `P` / `I` / `J` | 스크린샷 / 프레임 녹화 / 전장 PDF | CH17 |
| 가운데 드래그 | 화면 이동 (관찰 모드는 오른쪽 드래그도) | CH11 |
| 설정 화면 마우스 | 롤오버 선택, 좌·우클릭과 휠로 값, 시작 버튼 | CH11 |
| 자동 | 종족 문장, 제목 애니메이션, 전투 개시 알림, 결과 화면(흑백 전장 + 승리 영상 + 글자 모션) | CH2, CH7, CH8, CH10, CH13 |

## 지킨 원칙

- **시뮬레이션은 바꾸지 않았습니다.** 새 기능은 사건 기록과 상태를 읽기만 합니다 (손전등 지휘만 마우스 클릭과 같은 지휘 명령을 냅니다).
  결과 체크섬(`-Only gold`) 6개가 수정 전과 같고, `-Only media`의 MD2가 그리기를 함께 돌려도 결과가 같은지 확인합니다.
- **파일이 없어도, 라이브러리를 설치하지 않아도 실행됩니다.** 음악·효과음·영상·지형 그림은 `data` 폴더에 있을 때만 씁니다 (MD4). 영상은 프레임 그림, 소리는 Java 기본 기능이라 어느 PC에서나 재생됩니다 (MD7, MD8).
- **성능** : Java2D에서 큰 이미지를 늘려 그리면 수십 ms가 걸려서, 지형·영상·결과 화면은 화면 `pixels[]`에 직접 복사합니다.
  1200x800 기준 지형 약 1.2ms, 지형+열지도 약 1.5ms로 기존 `background()` 자리를 대신하고(MD6), 전체 그리기 시간은 약 1ms 이내로 늘었습니다 (`Y`로 끄면 기존과 같음).
