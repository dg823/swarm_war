// SWARM WAR : 군집 전쟁 시뮬레이션
//   Boids + 균일 격자 공간 분할 + 전투 AI + 생태계 + 유전 알고리즘 + 플레이어 지휘 + 시각 효과 + 게임 모드
//
// V0.1 군집(Boids, 균일 격자, 고정 타임스텝, 시드 재현)   V0.2 전투(상태 AI, 두 단계 피해 처리)
// V0.3 생태계(일정한 먹이 생성, 에너지, 번식)               V0.4 진화(유전자 7개, 교차, 돌연변이, 적응도)
// V0.5 지휘(이동/방어/공격/후퇴 명령, 카메라, 통계 그래프)  FINAL 시각 효과, 게임 모드, 안정성
//
// 조작 : 좌클릭 이동 명령, 우클릭 방어 명령, Q 공격 명령, E 후퇴 명령, 마우스 휠 확대/축소, WASD 화면 이동,
//        SPACE 일시정지, 1/2/3 지휘할 종족 선택, 0 관찰 모드(전 종족 AI), M 게임 모드, F 효과 수준, TAB 그래프, G 공간 격자, T 잔상,
//        H HUD, R 재시작, N 새 시드, , . 배속, UP/DOWN 지휘 종족 개체 +-50 (디버그),
//        Z 진형 순환(지휘 중이면 그 종족, 관찰 모드면 전 종족), B 분대 디버그 (V0.6)
//        O 전장 설정 화면 (V1.0 : 모드, 지휘 종족, 시작 개체 수, 먹이, 장애물)
//        관찰 도구 : 클릭(지휘 중이면 Shift+클릭) 개체 정보, L 결정 로그, X 통계 CSV 저장, ESC 선택 해제
//        Home : HUD를 피해 맵 전체 보기 (휠로 맵이 창보다 작아질 때까지 축소 가능)
//
// 켜면 전장 설정 화면이 먼저 뜬다(뒤에서는 기본 전장이 관찰 모드로 돌아간다). 지휘는 관찰자가 개입하는 보조 기능이며,
// 명령은 지휘 중인 종족이 있을 때만 받는다.

PFont uiFont;
World world;
Renderer rdr;
Camera cam;
Hud hud;
Metrics metrics;
Effects fx;
GameMode gm;
WarView view = new WarView();       // V0.9 전장 분석, 추적 카메라, 오버레이
Minimap minimap = new Minimap();
SetupMenu menu = new SetupMenu();   // V1.0 전장 설정 화면
DecisionLog dlog = new DecisionLog();   // 관찰 도구 : 전략/전술/분대 결정 로그 (L)
Inspector insp = new Inspector();       // 관찰 도구 : 개체 선택 정보 (클릭)
LogPanel logPanel = new LogPanel();
boolean shiftDown;

int player = -1;                    // 플레이어가 지휘하는 종족 (-1 = 관찰 모드, 모두 AI)
boolean worldObstacles = true;      // 새 월드에 장애물을 놓는가 (자체 검증은 기존 결과와 비교하려고 끈다)
float timeScale = 1;
boolean isPaused;
int lastMs;
boolean kw, ka, ks, kd;             // 화면 이동 키

// 실행하면 전체 화면. 자체 검증은 결과와 스크린샷을 비교할 수 있도록 기존 1200x800 창 그대로.
void settings() {
  if (SELFTEST) size(1200, 800);
  else fullScreen();
}

void setup() {
  frameRate(60);
  surface.setTitle("SWARM WAR");
  uiFont = createFont("Malgun Gothic", 16);
  textFont(uiFont);

  world = new World(DEFAULT_SEED);
  world.setPlayer(player);
  rdr = new Renderer();
  cam = new Camera();
  cam.fit(width, height);
  hud = new Hud();
  if (!SELFTEST) fitToFreeArea();                        // 처음에는 HUD가 가리지 않는 영역에 맵 전체가 보이게
  metrics = new Metrics();
  fx = new Effects();
  gm = new GameMode();
  gm.reset(world);
  lastMs = millis();

  if (SELFTEST) runSelfTest();
}

void draw() {
  if (SELFTEST) {
    selfTestFrame();
    return;
  }

  int now = millis();
  float frameDt = (now - lastMs) / 1000.0;
  lastMs = now;

  if (!focused) kw = ka = ks = kd = false;               // 창을 벗어나면 keyReleased가 오지 않아 화면이 계속 흘러가는 것을 막는다
  float pan = 700 * min(frameDt, 0.1);
  if (kw || ks || ka || kd) view.camMode = CAM_FREE;     // 직접 움직이면 추적을 끈다
  if (kw) cam.pan(0, -pan);
  if (ks) cam.pan(0, pan);
  if (ka) cam.pan(-pan, 0);
  if (kd) cam.pan(pan, 0);

  if (!isPaused) world.update(frameDt, timeScale);
  dlog.observe(world);                                   // 바뀐 결정만 기록 (읽기 전용)
  gm.update(world, player);
  fx.update(world, min(frameDt, 0.1));
  view.update(world);                                    // V0.9 전장 분석 (5Hz)
  view.updateCamera(cam, world, min(frameDt, 0.1));
  if (frameCount % 15 == 1) world.countSpecies();
  // 군집 지표(Metrics)는 화면에 쓰이지 않아 실행 중에는 계산하지 않는다 (격자를 다시 만드는 무거운 계산이라
  // 15프레임마다 끊김을 만들었다). 자체 검증(T3 등)에서만 쓴다.

  rdr.draw(world, cam, player, fx, gm);
  insp.drawMarker(world, cam);                           // 고른 개체의 고리와 분대 목표선
  hud.draw(world, metrics, player, timeScale, isPaused, gm, fx);
  if (hud.visible) {
    minimap.draw(world, view, cam);
    drawBattleBanner(world, view);
  }
  insp.drawPanel(world);
  logPanel.draw(world, dlog);
  drawToast();
  menu.draw();
}

// HUD(위 상태 바와 모드 줄, 오른쪽 그래프, 아래 도움말)가 가리지 않는 영역에 맵 전체를 맞춘다
void fitToFreeArea() {
  float top = hud.visible ? hud.TOP_H : 0;
  float bottom = height - (hud.visible ? hud.HELP_H : 0);
  float right = width - (hud.visible && hud.graphs ? hud.PANEL_W + 14 : 0);
  cam.fitInto(0, top, right, bottom);
  view.camMode = CAM_FREE;
}

void restart(long seed) {
  world.reset(seed);
  world.setPlayer(player);
  gm.reset(world);
  fx.reset();                                            // 이전 전장의 파티클/그을음/예광 지우기 (V0.8)
  view.reset();                                          // 이전 전장의 처치 기록/주요 교전 지우기 (V0.9)
  dlog.reset();                                          // 관찰 도구 : 결정 로그와 선택 지우기
  insp.select(-1);
}

void keyPressed() {
  if (menu.handleKey(keyCode, key)) {                    // 설정 화면이 열려 있으면 모든 키를 가져간다 (O로 열기/닫기)
    if (key == ESC) key = 0;                             // ESC로 프로그램이 꺼지지 않게
    return;
  }
  if (keyCode == SHIFT) shiftDown = true;
  if (key == ESC && insp.selId >= 0) {                   // 선택이 있으면 ESC는 선택 해제 (프로그램을 끄지 않는다)
    insp.select(-1);
    key = 0;
    return;
  }
  if (keyCode == java.awt.event.KeyEvent.VK_HOME) fitToFreeArea();   // Home : HUD를 피해 맵 전체 보기
  if (keyCode == 'L') dlog.visible = !dlog.visible;      // 관찰 도구 : 결정 로그
  if (keyCode == 'X') {                                  // 관찰 도구 : 통계 CSV 저장
    try {
      String base = exportStats(world, gm, dlog, sketchPath("exports"));
      toast("통계 저장 : exports/" + base + "_*.csv (3개)");
    } catch (Exception e) {
      toast("통계 저장 실패 : " + e.getMessage());
    }
  }
  if (keyCode == 'W') kw = true;
  if (keyCode == 'A') ka = true;
  if (keyCode == 'S') ks = true;
  if (keyCode == 'D') kd = true;

  if (keyCode >= '1' && keyCode <= '3') {
    player = keyCode - '1';
    world.setPlayer(player);
  }
  if (keyCode == '0') {                                  // 관찰 모드로 돌아가기 (모두 AI)
    player = -1;
    world.setPlayer(player);
  }
  if (player >= 0) {                                     // 명령은 지휘 중인 종족이 있을 때만
    if (keyCode == 'Q') world.cmd[player].attack(world);
    if (keyCode == 'E') world.cmd[player].retreat();
    if (keyCode == UP) world.setPopulation(player, world.pop[player] + 50);
    if (keyCode == DOWN) world.setPopulation(player, world.pop[player] - 50);
  }
  if (keyCode == 'Z') {                                  // 진형 순환 : 지휘 중이면 그 종족, 관찰 모드면 전 종족
    if (player >= 0) {
      world.cmd[player].formSet = nextFormSetting(world.cmd[player].formSet);
    } else {
      int f = nextFormSetting(world.cmd[0].formSet);
      for (int s = 0; s < N_SPECIES; s++) world.cmd[s].formSet = f;
    }
  }
  if (keyCode == 'B') rdr.showSquads = !rdr.showSquads;
  if (keyCode == 'C') view.cycleCamera();                // V0.9 카메라 : 자유 -> 주요 교전 -> 종족 추적
  if (keyCode == 'V') view.overlay = !view.overlay;      // V0.9 전선/우세 지역/점령 오버레이
  if (key == ' ') isPaused = !isPaused;
  if (keyCode == 'R') restart(world.seed);
  if (keyCode == 'N') restart(millis() * 7919L + 13);
  if (keyCode == 'M') gm.cycle(world);
  if (keyCode == 'F') fx.cycleLevel();
  if (keyCode == 'G') rdr.showGrid = !rdr.showGrid;
  if (keyCode == 'T') rdr.trails = !rdr.trails;
  if (keyCode == 'H') hud.visible = !hud.visible;
  if (keyCode == TAB) hud.graphs = !hud.graphs;
  if (key == '.') timeScale = min(4, timeScale * 2);
  if (key == ',') timeScale = max(0.25, timeScale / 2);
}

void keyReleased() {
  if (keyCode == SHIFT) shiftDown = false;
  if (keyCode == 'W') kw = false;
  if (keyCode == 'A') ka = false;
  if (keyCode == 'S') ks = false;
  if (keyCode == 'D') kd = false;
}

// 좌클릭 = 이동 명령, 우클릭 = 방어 명령 (HUD 위는 제외)
void mousePressed() {
  if (menu.open) return;                                 // 설정 화면에서는 클릭 명령 없음
  if (hud.visible && minimap.hits(mouseX, mouseY)) {     // 미니맵 : 그 위치로 이동 (V0.9)
    if (minimap.hitsMap(mouseX, mouseY)) minimap.click(mouseX, mouseY, cam, view);
    return;
  }
  if (hud.hits(mouseX, mouseY)) return;
  // 개체 선택 (관찰 도구) : 관찰 모드에서는 좌클릭, 지휘 중에는 Shift+좌클릭. 관찰 모드의 빈 곳/우클릭은 선택 해제.
  if (insp.hitsPanel(mouseX, mouseY)) return;            // 정보 패널 위 클릭은 뒤의 개체를 고르지 않는다
  if (player < 0 || (shiftDown && mouseButton == LEFT)) {
    insp.select(mouseButton == LEFT ? insp.pick(world, cam, mouseX, mouseY) : -1);
    return;
  }
  float wx = cam.toWorldX(mouseX), wy = cam.toWorldY(mouseY);
  if (mouseButton == LEFT) world.cmd[player].moveTo(wx, wy);
  else if (mouseButton == RIGHT) world.cmd[player].defendAt(wx, wy);
}

void mouseWheel(processing.event.MouseEvent event) {
  if (menu.open) return;                                 // 설정 화면 뒤의 전장이 확대되지 않게
  cam.zoomAt(mouseX, mouseY, pow(1.1, -event.getCount()));
  view.autoZoom = false;                                 // 직접 확대하면 추적 카메라의 자동 확대를 멈춘다
}
