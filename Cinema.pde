// 영상과 카메라 입력 (화면 전용. 손전등 지휘만 마우스 명령과 똑같은 지휘 명령을 낸다)
//
//   시작 인트로 : 프로그램을 켜면 data/intro.mp4 를 전체 화면으로 한 번 보여 주며 제목이 나타난다 (Opening).
//                 끝나거나 아무 키/클릭이면 설정 화면으로. 그 뒤에도 설정 화면 뒤에서 어둡게 반복 재생된다.
//                 영상이 재생되지 않으면 이유(파일 없음, 열기 실패, 5초 동안 화면 없음)를 콘솔과 설정 화면에 표시한다.
//   승리 영상   : 승패가 정해지면 data/victory.mp4 를 한 번 재생한다. 검은 배경 영상을 '더하기'로 합성하고
//                 승리 종족의 색으로 물들인다 (검은 부분은 투명하게 보인다).
//   손전등 지휘 [ ] ] : 웹캠에서 가장 밝은 점(휴대폰 손전등 등)을 찾는다.
//                 지휘 중이면 그 위치로 이동 명령(1.2초마다), 관찰 중이면 카메라가 그곳을 따라간다.
//                 화면 오른쪽 아래에 실루엣(밝기 문턱값으로 흑백 처리)과 밝은 점을 보여 준다.
//
// 성능 : Java2D에서 영상 프레임을 화면 크기로 늘려 그리면 매우 느리다. 그래서 영상 픽셀을 화면 pixels[]에
//        최근접 표본으로 직접 복사/합성한다 (coverBlit). 영상 파일이 없으면 아무것도 하지 않는다.
//
// 수업 연결 : CH14 Movie(loop, play, jump, read, available, volume), Capture(list, start, read, available),
//             밝은 픽셀 추적, 실루엣 검출(문턱값)  CH13 pixels[], brightness(), red()/green()/blue(), 합성(ADD)
//             CH11 이징  CH5 조건문

import processing.video.*;

class Cinema {
  Movie intro, victory;
  boolean introPlaying;
  boolean victoryPlaying, victoryUsed;
  int victoryStart;
  String status = "영상 없음";
  String problem = "";                          // 영상이 안 되는 이유 (설정 화면과 콘솔에 표시)
  int introFrames;                              // 인트로에서 실제로 받은 화면 수 (0이면 재생이 안 되는 것)
  int[] cxMap = new int[0];

  void init(PApplet app) {
    intro = open(app, "intro");
    victory = open(app, "victory");
    int n = (intro != null ? 1 : 0) + (victory != null ? 1 : 0);
    status = "영상 " + n + "/2";
    println("[미디어] " + status + (problem.length() > 0 ? " - " + problem : "") + "  (data 폴더 : " + dataPath("") + ")");
  }

  void fail(String why) {
    if (problem.length() == 0) problem = why;
    println("[미디어] 영상 문제 : " + why);
  }

  Movie open(PApplet app, String base) {
    String[] ext = {".mp4", ".mov"};
    for (String e : ext) {
      String f = base + e;
      if (!new File(dataPath(f)).exists()) continue;
      try {
        Movie m = new Movie(app, f);
        return m;
      }
      catch (Throwable t) {
        fail(f + " 열기 실패 (" + t.getClass().getSimpleName() + ") : Video 라이브러리 설치와 경로의 한글 여부를 확인");
        println("영상을 열지 못함 : " + f + " (" + t + ")");
        return null;
      }
    }
    fail(base + ".mp4 없음 : 스케치 폴더 안 data 폴더에 있는지 확인");
    return null;
  }

  // 설정 화면이 열려 있는 동안만 인트로를 돌린다 (닫히면 멈춰 CPU를 아낀다)
  void updateIntro(boolean menuOpen) {
    if (intro == null) return;
    try {
      if (menuOpen && !introPlaying) {
        intro.loop();
        intro.volume(0);
        introPlaying = true;
      } else if (!menuOpen && introPlaying) {
        intro.pause();
        introPlaying = false;
      }
      if (introPlaying && intro.available()) {
        intro.read();
        introFrames++;
      }
    }
    catch (Throwable t) {
      fail("인트로 재생 오류 (" + t.getClass().getSimpleName() + ")");
      println("인트로 재생 오류 : " + t);
      intro = null;
    }
  }

  // 인트로를 전체 화면에 그린다. mul = 밝기 (0xFFFFFFFF 그대로, 0xFFB0B0B0 약 70%). 화면을 하나라도 받았으면 true
  boolean drawIntro(int mul) {
    if (intro == null || !introPlaying || introFrames == 0 || !ready(intro)) return false;
    loadPixels();
    if (pixels.length != width * height) return false;
    coverBlit(intro.pixels, intro.width, intro.height, mul, false);
    updatePixels();
    return true;
  }

  float introLength() {
    float d = 0;
    try {
      d = intro != null ? intro.duration() : 0;
    }
    catch (Throwable t) {
    }
    return d > 1 ? min(d, 20) : 12.8;
  }

  // 설정 화면 배경 : 인트로 영상을 화면에 꽉 차게, 70% 밝기로. 그렸으면 true
  boolean drawMenuBackground() {
    return drawIntro(0xFFB0B0B0);
  }

  boolean ready(Movie m) {
    return m != null && m.width > 0 && m.height > 0 && m.pixels != null && m.pixels.length >= m.width * m.height;
  }

  void startVictory() {
    if (victory == null) return;
    try {
      victory.volume(0);
      victory.play();                                    // 처음이면 0초부터 재생된다
      if (victoryUsed) victory.jump(0);                  // 두 번째부터는 처음으로 되감는다 (재생 중에 감아야 성공한다)
      victoryUsed = true;
      victoryPlaying = true;
      victoryStart = millis();
    }
    catch (Throwable t) {
      println("승리 영상 재생 오류 : " + t);
      victory = null;
    }
  }

  void stopVictory() {
    if (victory != null && victoryPlaying) {
      try {
        victory.stop();
      }
      catch (Throwable t) {
      }
    }
    victoryPlaying = false;
  }

  // 승리 영상의 지금 프레임을 화면에 더한다 (loadPixels 뒤, updatePixels 전에 부른다)
  void addVictory(int tintCol) {
    if (!victoryPlaying || victory == null) return;
    try {
      if (victory.available()) victory.read();
      float d = victory.duration();
      if (d > 0 && victory.time() >= d - 0.05 && millis() - victoryStart > 500) {   // 끝까지 재생했으면 멈춘다
        victoryPlaying = false;
        return;
      }
    }
    catch (Throwable t) {
      victoryPlaying = false;
      return;
    }
    if (ready(victory)) coverBlit(victory.pixels, victory.width, victory.height, tintCol, true);
  }

  // 화면 전체를 덮도록(비율 유지, 넘치는 부분은 잘라냄) src를 화면 pixels[]에 최근접 표본으로 복사한다.
  //   mul : 채널별 곱 (0xFFRRGGBB, FF = 그대로)  add : true면 화면 색에 더한다 (밝은 부분만 보이는 합성)
  void coverBlit(int[] src, int sw, int sh, int mul, boolean add) {
    int W = width, H = height;
    int[] p = pixels;
    float s = max(W / (float) sw, H / (float) sh);
    float ox = (sw - W / s) / 2, oy = (sh - H / s) / 2;
    if (cxMap.length != W) cxMap = new int[W];
    for (int x = 0; x < W; x++) cxMap[x] = constrain((int) (ox + (x + 0.5) / s), 0, sw - 1);
    int mr = ((mul >> 16) & 255) + 1, mg = ((mul >> 8) & 255) + 1, mb = (mul & 255) + 1;
    int k = 0;
    for (int y = 0; y < H; y++) {
      int row = constrain((int) (oy + (y + 0.5) / s), 0, sh - 1) * sw;
      for (int x = 0; x < W; x++, k++) {
        int v = src[row + cxMap[x]];
        int r = (((v >> 16) & 255) * mr) >> 8, gr = (((v >> 8) & 255) * mg) >> 8, b = ((v & 255) * mb) >> 8;
        if (add) {
          int d = p[k];
          r = min(255, r + ((d >> 16) & 255));
          gr = min(255, gr + ((d >> 8) & 255));
          b = min(255, b + (d & 255));
        }
        p[k] = 0xFF000000 | (r << 16) | (gr << 8) | b;
      }
    }
  }
}

// ---------- 시작 인트로 ----------
//   켜자마자 인트로 영상을 전체 화면으로 (어둠에서 밝아지며), 1초 뒤 SWARM WAR 글자가 하나씩 떨어져 자리 잡는다.
//   영상이 한 번 끝나거나 아무 키/클릭이면 설정 화면으로 넘어간다 (설정 화면과 같은 어둡기로 서서히 바뀐다).
//   5초 동안 영상 화면을 하나도 못 받으면 재생이 안 되는 것으로 보고 이유를 남기고 설정 화면으로 간다.

class Opening {
  boolean active;
  int openMs, firstMs = -1;
  float len = 12.8;
  final int WAIT_MS = 5000;
  final String TITLE = "SWARM WAR";

  void begin() {
    active = true;
    openMs = millis();
    firstMs = -1;
    len = cinema.introLength();
  }

  void finish() {
    active = false;
  }

  void draw() {
    boolean frame = cinema.drawIntro(0xFFFFFFFF);
    if (!frame) {
      background(0);
      fill(120);
      textSize(14);
      textAlign(CENTER, CENTER);
      text("인트로 영상을 불러오는 중...", width / 2, height / 2);
      if (millis() - openMs > WAIT_MS) {
        cinema.fail("intro.mp4를 5초 동안 재생하지 못함 : 스케치 폴더와 Processing 스케치북 경로에 한글이 있으면 영문 경로로 옮겨 보세요");
        finish();
        return;
      }
    } else if (firstMs < 0) {
      firstMs = millis();
      len = cinema.introLength();
    }
    float t = firstMs < 0 ? 0 : (millis() - firstMs) / 1000.0;

    noStroke();
    if (t < 1) {                                          // 어둠에서 밝아진다
      fill(0, 255 * (1 - t));
      rect(0, 0, width, height);
    }
    float out = constrain(map(t, len - 0.8, len, 0, 1), 0, 1);   // 끝 : 설정 화면과 같은 어둡기로
    if (out > 0) {
      fill(0, 150 * out);
      rect(0, 0, width, height);
    }

    float a = 1 - out;
    textFont(titleFont);
    textSize(min(120, width / 9.0));
    textAlign(LEFT, CENTER);
    float x = width / 2 - textWidth(TITLE) / 2, cy = height * 0.42;
    for (int i = 0; i < TITLE.length(); i++) {           // 글자마다 0.09초씩 늦게, 위에서 떨어지며 자리 잡는다
      char ch = TITLE.charAt(i);
      float cw = textWidth(ch);
      float local = constrain((t - 1.0 - i * 0.09) / 0.6, 0, 1);
      if (local > 0 && ch != ' ') {
        float e = easeOutBack(local);
        color c = world.species[i % N_SPECIES].col;       // RED, BLUE, GREEN 순서로 돌아가며
        pushMatrix();
        translate(x + cw / 2, cy - (1 - e) * 90);
        scale(lerp(1.8, 1, e));
        fill(0, 180 * local * a);
        text(ch, -cw / 2 + 4, 4);
        fill(red(c), green(c), blue(c), 255 * local * a);
        text(ch, -cw / 2, 0);
        popMatrix();
      }
      x += cw;
    }
    textFont(uiFont);
    float st = constrain((t - 2.2) / 0.8, 0, 1);
    fill(235, 235 * st * a);
    textSize(22);
    textAlign(CENTER, CENTER);
    text("수천 개체가 진형을 짜고 싸우는 군집 전쟁 시뮬레이션", width / 2, cy + 90);
    if (t > 2.5) {
      fill(200, (150 + 100 * sin(t * 3)) * a);
      textSize(15);
      text("아무 키나 누르거나 클릭하면 전장 설정으로", width / 2, height - 60);
    }
    if (t >= len) finish();
  }
}

// ---------- 손전등 지휘 (웹캠) ----------

class Webcam {
  Capture capture;
  boolean on;
  PImage view;                       // 160x120 실루엣
  final int VW = 160, VH = 120;
  final float POINT_MIN = 235;       // 이보다 밝은 점이 있어야 '가리키는 중'
  float bright;                      // 가장 밝은 점의 밝기
  int bx, by;                        // 가장 밝은 점 (view 좌표, 좌우 반전)
  float px = -1, py = -1;            // 가리키는 위치 (0~1, 이징)
  boolean pointing;
  int lastOrder = -100000;
  float lastOx = -1000, lastOy = -1000;

  void toggle(PApplet app) {
    if (on) {
      try {
        capture.stop();
      }
      catch (Throwable t) {
      }
      on = false;
      pointing = false;
      toast("손전등 지휘 끔");
      return;
    }
    try {
      String[] list = Capture.list();
      if (list == null || list.length == 0) {
        toast("카메라를 찾지 못했습니다");
        return;
      }
      capture = new Capture(app, 320, 240);
      capture.start();
      if (view == null) view = createImage(VW, VH, RGB);
      on = true;
      toast("손전등 지휘 켬 : 카메라에 손전등을 비추세요 (" + list.length + "대 중 기본 카메라)");
    }
    catch (Throwable t) {
      toast("카메라를 열 수 없습니다 : " + t.getClass().getSimpleName());
      println("카메라 오류 : " + t);
    }
  }

  void update(World w, Camera c, WarView v, int player) {
    if (!on || capture == null) return;
    try {
      if (capture.available()) {
        capture.read();
        analyze();
      }
    }
    catch (Throwable t) {
      println("카메라 읽기 오류 : " + t);
      on = false;
      return;
    }
    if (!pointing) return;
    float wx = px * WORLD_W, wy = py * WORLD_H;
    if (player >= 0) {                                   // 지휘 : 1.2초마다, 90px 이상 옮겼을 때만 이동 명령
      if (millis() - lastOrder > 1200 && dist(wx, wy, lastOx, lastOy) > 90) {
        w.cmd[player].moveTo(wx, wy);
        snd.command();
        lastOrder = millis();
        lastOx = wx;
        lastOy = wy;
      }
    } else {                                              // 관찰 : 카메라가 부드럽게 따라간다 (이징)
      c.cx += (wx - c.cx) * 0.05;
      c.cy += (wy - c.cy) * 0.05;
      c.clampCenter();
      v.camMode = CAM_FREE;
    }
  }

  // 밝은 픽셀 추적 + 실루엣 (CH14.4). 320x240을 160x120으로 건너뛰며 본다. 거울처럼 좌우를 뒤집는다.
  void analyze() {
    capture.loadPixels();
    int cw = capture.width, ch = capture.height;
    if (cw <= 0 || ch <= 0 || capture.pixels == null) return;
    float sum = 0;
    for (int i = 0; i < capture.pixels.length; i += 7) sum += brightness(capture.pixels[i]);
    float mean = sum / max(1, capture.pixels.length / 7);    // 문턱값 = 평균 밝기 (조명에 따라 저절로 맞춰진다)
    view.loadPixels();
    float best = -1;
    int bi = 0, bj = 0;
    color dark = color(10, 14, 22), lightC = color(70, 90, 120);
    for (int j = 0; j < VH; j++) {
      int sy = min(ch - 1, (int) ((j + 0.5) * ch / VH));
      for (int i = 0; i < VW; i++) {
        int sx = cw - 1 - min(cw - 1, (int) ((i + 0.5) * cw / VW));
        float b = brightness(capture.pixels[sy * cw + sx]);
        view.pixels[j * VW + i] = b < mean ? dark : lightC;
        if (b > best) {
          best = b;
          bi = i;
          bj = j;
        }
      }
    }
    view.updatePixels();
    bright = best;
    bx = bi;
    by = bj;
    pointing = best >= POINT_MIN;
    if (pointing) {
      float tx = (bi + 0.5) / VW, ty = (bj + 0.5) / VH;
      if (px < 0) {
        px = tx;
        py = ty;
      }
      px += (tx - px) * 0.35;
      py += (ty - py) * 0.35;
    }
  }

  // 화면 표시 : 실루엣 창 + 전장 위의 손전등 표시
  void draw(Camera c, float x, float y) {
    if (!on) return;
    noStroke();
    fill(0, 170);
    rect(x - 6, y - 22, VW + 12, VH + 30, 6);
    if (view != null) image(view, x, y);
    fill(230);
    textSize(12);
    textAlign(LEFT, TOP);
    text("손전등 지휘 []]  밝기 " + int(bright), x, y - 19);
    if (pointing) {
      noFill();
      stroke(255, 225, 120);
      strokeWeight(2);
      ellipse(x + bx, y + by, 14, 14);
      float sx = c.toScreenX(px * WORLD_W), sy = c.toScreenY(py * WORLD_H);
      float r = 34 + 8 * sin(frameCount * 0.2);
      ellipse(sx, sy, r, r);
      line(sx - r * 0.7, sy, sx - r * 0.35, sy);
      line(sx + r * 0.35, sy, sx + r * 0.7, sy);
      strokeWeight(1);
    }
  }
}
