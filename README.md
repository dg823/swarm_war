# SWARM WAR

Processing으로 만든 **군집 전쟁 시뮬레이션**입니다. 세 종족 수천 마리가 군집 알고리즘(Boids)으로 움직이며 먹이를 먹고, 번식하고, 진화하고, 싸웁니다. 그 위에 전술 AI가 있어 분대가 진형을 짜고 집중 공격, 돌파, 측면 공격, 포위, 후퇴와 재집결을 스스로 수행합니다. 사용자는 전장을 관찰하거나 한 종족을 골라 명령을 내릴 수 있습니다.

인터랙티브미디어 기말 프로젝트 · 이동건 (202204247)

## 실행 방법

1. [Processing 4.x](https://processing.org/download)를 설치합니다.
2. 이 폴더(`swarm_war`)를 받습니다. **폴더 이름이 `swarm_war`여야 합니다** (Processing은 폴더 이름과 메인 파일 이름이 같아야 합니다).
3. Processing에서 `swarm_war.pde`를 열고 실행(▶)합니다.
4. 처음에 뜨는 **전장 설정 화면**에서 모드와 규모를 고르고 `ENTER`로 시작합니다.

- 한글은 Windows의 `Malgun Gothic` 글꼴을 씁니다. macOS에서는 `swarm_war.pde`의 `createFont("Malgun Gothic", 16)`을 `AppleSDGothicNeo-Regular` 등 한글 글꼴로 바꿉니다.
- 명령줄 실행: `Processing.exe cli --sketch=<폴더 경로> --run`

### 실행 파일 (Processing 없이)

Processing의 **파일 → 애플리케이션 내보내기**, 또는 명령줄로 Java가 포함된 Windows 실행 파일을 만들 수 있습니다.

```
Processing.exe cli --sketch=<swarm_war 폴더> --output=<저장소 밖 폴더> --force --variant=windows-amd64 --export
```

만들어진 폴더의 `swarm_war.exe`를 실행합니다. 폴더 안의 `java`, `lib` 폴더가 함께 있어야 합니다.

## 세 종족

| 종족 | 성격 | 특징 |
|---|---|---|
| RED 포식자 | 빠르고 공격적 | 공격력이 높고 추격이 빠르다. GREEN에게 강하고 BLUE에게 약하다 |
| BLUE 수호자 | 느리고 단단함 | 체력과 방어가 높고 다친 아군을 지원한다. RED에게 강하지만 GREEN을 따라잡지 못한다 |
| GREEN 생존자 | 작고 민첩함 | 약하지만 위험하면 빠르게 도주하고 먹이를 잘 찾는다 |

## 게임 모드 (`M` 또는 설정 화면)

| 모드 | 승리 조건 |
|---|---|
| 정복전 | 다른 종족을 모두 없애거나 전체의 70%를 30초 유지 |
| 전멸전 | 마지막까지 살아남은 종족 |
| 생존전 | 5분 버티기 (지휘 중이면 지휘 종족 생존 시 승리, 관찰 중이면 5분 뒤 개체 수 1위) |
| 지역 점령전 | 오아시스 7곳을 차지해 500점 먼저, 또는 10분 뒤 최고 점수 |
| 샌드박스 | 승패 없음 |
| 진화 | 평균 세대 12(또는 15분)에 이르면 평균 적응도가 가장 높은 종족 |

## 조작

| 키 | 기능 |
|---|---|
| `O` | 전장 설정 화면 (모드, 지휘 종족, 시작 개체 수, 먹이, 장애물) |
| `0` / `1` `2` `3` | 관찰 모드(모두 AI) / 지휘할 종족 선택 |
| 좌클릭 / 우클릭 | 이동 명령 / 방어 명령 (지휘 중일 때) |
| `Q` / `E` | 공격 / 후퇴 명령 |
| `Z` | 진형 바꾸기 (자동, 없음, 횡대, 쐐기, 원형, 종대, 산개) |
| `C` | 카메라: 자유 → 주요 교전 추적 → 종족 본대 추적 |
| `V` | 전선·우세 지역·점령 오버레이 |
| `B` | 분대 표시 |
| `WASD`, 마우스 휠 | 화면 이동, 확대·축소 |
| 미니맵 클릭 | 그 위치로 이동 |
| `SPACE` | 일시정지 |
| `,` `.` | 느리게 / 빠르게 (x0.25 ~ x4) |
| `M` | 게임 모드 변경 |
| `R` / `N` | 같은 시드로 재시작 / 새 시드로 재시작 |
| `TAB` `G` `T` `F` `H` | 그래프 / 격자 / 잔상 / 효과 수준 / HUD 숨김 |

## 구조

```
Strategic AI (1Hz)  종족 전체 목표: 공격할 종족, 방어, 후퇴
  Tactical AI (5Hz) 분대 역할: 집중 공격, 돌파, 측면, 포위, 후퇴·재집결
    Squad (5Hz)     분대 진형과 슬롯
      Agent (매 스텝) Boids 이동, 전투 판단, 먹이 찾기
```

- 고정 타임스텝 1/60초, 같은 시드면 같은 결과
- 균일 격자 공간 분할로 이웃 탐색, 개체 풀 4,000개 재사용
- 유전자 7개(속도, 공격, 방어, 감지, 공격성, 군집성, 회피성)가 교차와 돌연변이로 진화
- 시뮬레이션과 화면 효과는 분리 (효과를 꺼도 결과가 같다)

| 파일 | 역할 |
|---|---|
| `swarm_war.pde` | 메인 (setup, draw, 입력) |
| `Config`, `Species`, `Agent` | 상수, 종족 파라미터, 개체 데이터 |
| `World`, `SpatialGrid` | 시뮬레이션 본체, 공간 분할 |
| `BoidsSystem`, `CombatSystem`, `Ecosystem`, `Evolution` | 이동, 전투, 먹이·번식, 진화 |
| `Commander`, `Tactics`, `Squad`, `Formation`, `FlowField` | 지휘·전략, 전술, 분대, 진형, 경로 |
| `Renderer`, `Effects`, `BattleFx`, `WarView`, `Camera`, `Hud` | 그리기, 효과, 전장 연출, 카메라, 화면 정보 |
| `GameMode`, `Setup` | 게임 모드, 전장 설정 화면 |
| `SelfTest*.pde` | 자체 검증 |

## 자체 검증

저장소 파일은 건드리지 않고 임시 복사본에서 실행합니다 (Windows PowerShell).

```
.\tools\run_selftest.ps1 -Only part1    # 격자, 재현성, 군집, 전투, 생태계, 진화
.\tools\run_selftest.ps1 -Only part2    # 카메라, 명령, AI, 모드, 효과, 안정성
.\tools\run_selftest.ps1 -Only long     # 30분 장시간 실행
.\tools\run_selftest.ps1 -Only stress   # 급증·급감, 명령 연타, 연속 재시작, 배속
```

그 밖의 항목(`form`, `tac`, `flow`, `fx`, `view`, `menu`, `perf`, `evo` 등)은 `tools/run_selftest.ps1` 머리말에 있습니다. 테스트는 한 번에 하나씩 실행합니다.

개발 기록과 설계는 [HANDOFF.md](HANDOFF.md)에 있습니다.
