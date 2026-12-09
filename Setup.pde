// V1.0 시작 설정 화면. 프로그램을 켜면 먼저 뜨고, O 키로 언제든 다시 연다.
//   모드, 지휘 종족(관찰/RED/BLUE/GREEN), 종족별 시작 개체 수, 먹이 생성량, 장애물을 고르고 ENTER로 새 전장을 시작한다.
//   설정 화면이 열려 있는 동안 뒤의 전장은 계속 돌아간다 (시작하면 고른 설정으로 처음부터 다시 만든다).
// 조작 : UP/DOWN 항목, LEFT/RIGHT 값, ENTER 시작, O 닫기(설정을 적용하지 않음)

class SetupMenu {
  boolean open = !SELFTEST;                   // 자체 검증 중에는 열지 않는다 (키 입력 검증과 겹치지 않도록)
  int sel = 0;

  int modeIdx = 4;                            // MODE_ORDER 안의 위치 (4 = 샌드박스, 기존 기본값)
  int ctrl = -1;                              // 지휘 종족 (-1 관찰)
  int[] pop = {INITIAL_PER_SPECIES, INITIAL_PER_SPECIES, INITIAL_PER_SPECIES};
  float food = FOOD_RATE;
  boolean obstacles = true;

  final int ROWS = 8;                         // 모드, 지휘, RED, BLUE, GREEN, 먹이, 장애물, 시작
  final int POP_MAX = 1200, POP_STEP = 50;    // 3종족 x 1200 = 3600 < MAX_AGENTS
  final float FOOD_MIN = 15, FOOD_MAX = 120, FOOD_STEP = 15;

  int mode() { return MODE_ORDER[modeIdx]; }

  // 다시 열 때는 지금 진행 중인 설정에서 시작한다 (실행 중에 1/2/3/0, M, 장애물로 바꾼 것이 ENTER로 되돌아가지 않도록)
  void syncFromGame() {
    for (int i = 0; i < N_MODES; i++) if (MODE_ORDER[i] == gm.mode) modeIdx = i;
    ctrl = player;
    for (int s = 0; s < N_SPECIES; s++) pop[s] = world.startPop[s];
    food = world.eco.foodRate;
    obstacles = worldObstacles;
  }

  // 값 바꾸기 (d = -1 또는 +1)
  void change(int d) {
    if (sel == 0) modeIdx = (modeIdx + d + N_MODES) % N_MODES;
    else if (sel == 1) ctrl = (ctrl + 1 + d + N_SPECIES + 1) % (N_SPECIES + 1) - 1;
    else if (sel >= 2 && sel <= 4) pop[sel - 2] = constrain(pop[sel - 2] + d * POP_STEP, 0, POP_MAX);
    else if (sel == 5) food = constrain(food + d * FOOD_STEP, FOOD_MIN, FOOD_MAX);
    else if (sel == 6) obstacles = !obstacles;
  }

  // 키 입력을 처리했으면 true (열려 있으면 모든 키를 가져간다)
  boolean handleKey(int kc, char k) {
    if (!open) {
      if (kc == 'O') {
        syncFromGame();
        open = true;
        return true;
      }
      return false;
    }
    if (kc == UP) sel = (sel + ROWS - 1) % ROWS;
    else if (kc == DOWN) sel = (sel + 1) % ROWS;
    else if (kc == LEFT) change(-1);
    else if (kc == RIGHT) change(1);
    else if (kc == ENTER || kc == RETURN || (k == ' ' && sel == ROWS - 1)) start();
    else if (kc == 'O') open = false;
    return true;
  }

  // 시작하자마자 끝나 버리는 설정이면 그 이유 (괜찮으면 null)
  String problem() {
    int alive = 0;
    for (int s = 0; s < N_SPECIES; s++) if (pop[s] > 0) alive++;
    if (alive == 0) return "개체가 하나도 없습니다";
    if (ctrl >= 0 && pop[ctrl] == 0) return "지휘할 " + world.species[ctrl].name + "의 시작 개체가 0마리입니다";
    int m = mode();
    boolean versus = m == MODE_COMMAND || m == MODE_SURVIVAL || m == MODE_TIMED || m == MODE_CONQUEST;
    if (versus && alive < 2) return modeName(m) + "은 두 종족 이상이 있어야 합니다";
    return null;
  }

  // 고른 설정으로 새 전장 (시드는 그대로라 같은 설정이면 같은 결과). 시작할 수 없는 설정이면 아무것도 바꾸지 않는다.
  void start() {
    if (problem() != null) return;
    open = false;
    worldObstacles = obstacles;
    for (int s = 0; s < N_SPECIES; s++) world.startPop[s] = pop[s];
    world.eco.foodRate = food;
    player = ctrl;
    restart(world.seed);
    gm.setMode(mode(), world);
    isPaused = false;
  }

  String label(int r) {
    if (r == 0) return "모드";
    if (r == 1) return "지휘";
    if (r <= 4) return world.species[r - 2].name + " 시작 개체";
    if (r == 5) return "먹이 생성량";
    if (r == 6) return "장애물";
    return "";
  }

  String value(int r) {
    if (r == 0) return modeName(mode());
    if (r == 1) return ctrl < 0 ? "관찰 (세 종족 모두 AI)" : world.species[ctrl].name + " 지휘";
    if (r <= 4) return pop[r - 2] + " 마리";
    if (r == 5) return int(food) + " 개/초" + (food == FOOD_RATE ? " (기본)" : "");
    if (r == 6) return obstacles ? "있음 (8개)" : "없음";
    return "";
  }

  // 글자를 매 프레임 그리면 무겁다(text 한 번 약 0.5ms, 이 화면은 약 20번). 설정이 바뀔 때만 버퍼에 다시 그리고
  // 매 프레임은 버퍼 이미지만 복사한다 (HUD와 같은 방식)
  PGraphics buf;
  int lastSig;

  int signature() {
    int h = ((sel * 31 + modeIdx) * 31 + ctrl + 1) * 31 + (obstacles ? 1 : 0);
    for (int s = 0; s < N_SPECIES; s++) h = h * 31 + pop[s];
    return h * 31 + (int) food;
  }

  void draw() {
    if (!open) return;
    int sig = signature();
    if (buf == null || buf.width != width || buf.height != height || sig != lastSig) {
      if (buf == null || buf.width != width || buf.height != height) buf = createGraphics(width, height);
      lastSig = sig;
      PGraphics saved = g;                       // 전역 그리기 함수가 버퍼에 그려지도록 g를 잠시 바꾼다
      g = buf;
      buf.beginDraw();
      try {
        buf.clear();
        buf.textFont(uiFont);
        drawContent();
      } finally {
        buf.endDraw();
        g = saved;
      }
    }
    image(buf, 0, 0);
  }

  void drawContent() {
    noStroke();
    fill(0, 170);
    rect(0, 0, width, height);

    float pw = 620, ph = 470, px = (width - pw) / 2, py = (height - ph) / 2;
    fill(12, 16, 26, 245);
    stroke(90, 110, 150);
    rect(px, py, pw, ph, 10);
    noStroke();

    textAlign(LEFT, TOP);
    fill(255);
    textSize(30);
    text("SWARM WAR", px + 28, py + 22);
    fill(170);
    textSize(14);
    text("전장 설정", px + 220, py + 36);

    float ry = py + 84;
    for (int r = 0; r < ROWS - 1; r++) {
      float y = ry + r * 40;
      if (r == sel) {
        fill(255, 255, 255, 26);
        rect(px + 16, y - 6, pw - 32, 34, 6);
      }
      if (r >= 2 && r <= 4) {
        fill(world.species[r - 2].col);
        rect(px + 30, y + 5, 12, 12);
      }
      fill(r == sel ? 255 : 200);
      textSize(17);
      text(label(r), px + 52, y);
      fill(r == sel ? color(255, 225, 140) : color(235));
      text((r == sel ? "<  " : "   ") + value(r) + (r == sel ? "  >" : ""), px + 250, y);
    }

    String why = problem();
    textSize(13);
    if (why == null) {
      fill(160);
      text(modeRule(mode()), px + 30, ry + 7 * 40 - 2);
    } else {
      fill(255, 120, 100);
      text("시작할 수 없음 : " + why, px + 30, ry + 7 * 40 - 2);
    }

    float by = py + ph - 64;
    boolean onStart = sel == ROWS - 1;
    if (why != null) fill(70);
    else fill(onStart ? color(90, 200, 110) : color(50, 110, 65));
    rect(px + pw / 2 - 110, by, 220, 42, 8);
    fill(onStart ? 0 : 230);
    textAlign(CENTER, CENTER);
    textSize(18);
    text("시작 (ENTER)", px + pw / 2, by + 20);

    fill(140);
    textSize(12);
    text("UP/DOWN 항목   LEFT/RIGHT 값 바꾸기   ENTER 시작   O 닫기", width / 2, py + ph + 18);
  }
}
