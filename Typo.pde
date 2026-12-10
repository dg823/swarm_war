// 타이포그래피와 연출 (화면 전용)
//
//   종족 문장(emblem) : 함수와 반복, 회전 변환으로 그린 흰색 문장을 PImage로 만들어 두고 tint()로 종족 색을 입힌다.
//                       RED 포식자 = 가시 8개, BLUE 수호자 = 육각 방패와 호, GREEN 생존자 = 잎 6장.
//   제목 애니메이션   : 설정 화면의 SWARM WAR 글자가 물결치며 색이 돈다 (HSB).
//   전투 개시 알림    : 전장을 시작하면 글자가 하나씩 커졌다가 제자리에 앉는다 (트위닝, 이징).
//   결과 화면         : 마지막 전장을 흑백으로 바꿔 흐리게 하고 승리 종족 색으로 물들인 뒤(픽셀 처리),
//                       승리 영상을 더하고, 제목 글자가 중력으로 떨어져 튕기며, 통계가 타자기처럼 찍힌다.
//
// 수업 연결 : CH10 PFont·createFont·textFont·textAlign·textLeading·textWidth·String 배열·글자 모션
//             CH8 translate/rotate/scale/pushMatrix/popMatrix  CH7 트위닝·중력과 튕김·sin()
//             CH2 triangle/ellipse/arc/beginShape  CH3 HSB·lerpColor  CH13 tint·filter(GRAY/BLUR)·pixels[]
//             CH9 사용자 함수

PImage[] emblems = new PImage[N_SPECIES];

void buildEmblems() {
  for (int s = 0; s < N_SPECIES; s++) {
    PGraphics pg = createGraphics(128, 128);
    PGraphics saved = g;                       // 전역 그리기 함수가 버퍼에 그려지도록 g를 잠시 바꾼다 (Hud와 같은 방식)
    g = pg;
    pg.beginDraw();
    try {
      pg.clear();
      translate(64, 64);
      drawEmblem(s);
    }
    finally {
      pg.endDraw();
      g = saved;
    }
    emblems[s] = pg;
  }
}

// 흰색으로 그린다 (쓸 때 tint로 색을 입힌다)
void drawEmblem(int s) {
  stroke(255);
  fill(255);
  if (s == 0) {                                // RED 포식자 : 가시 8개
    noStroke();
    for (int i = 0; i < 8; i++) {
      pushMatrix();
      rotate(TWO_PI * i / 8);
      triangle(0, -58, -10, -20, 10, -20);
      popMatrix();
    }
    noFill();
    stroke(255);
    strokeWeight(5);
    ellipse(0, 0, 52, 52);
    noStroke();
    fill(255);
    ellipse(0, 0, 18, 18);
  } else if (s == 1) {                         // BLUE 수호자 : 육각 방패 + 둘러싼 호 3개
    noFill();
    strokeWeight(7);
    beginShape();
    for (int i = 0; i < 6; i++) vertex(cos(TWO_PI * i / 6 - HALF_PI) * 40, sin(TWO_PI * i / 6 - HALF_PI) * 40);
    endShape(CLOSE);
    strokeWeight(4);
    for (int i = 0; i < 3; i++) arc(0, 0, 112, 112, TWO_PI * i / 3 + 0.25, TWO_PI * i / 3 + 1.85);
    noStroke();
    fill(255);
    beginShape();
    for (int i = 0; i < 6; i++) vertex(cos(TWO_PI * i / 6 - HALF_PI) * 18, sin(TWO_PI * i / 6 - HALF_PI) * 18);
    endShape(CLOSE);
  } else {                                     // GREEN 생존자 : 잎 6장 (CH8 회전 반복 예제처럼)
    noStroke();
    for (int i = 0; i < 6; i++) {
      pushMatrix();
      rotate(TWO_PI * i / 6);
      ellipse(0, -32, 22, 50);
      popMatrix();
    }
    noFill();
    stroke(255);
    strokeWeight(4);
    ellipse(0, 0, 26, 26);
  }
  strokeWeight(1);
}

// 종족 문장을 종족 색으로 (작은 그림이라 확대/축소해도 가볍다)
void drawEmblemAt(int s, float x, float y, float size, int alpha) {
  if (s < 0 || s >= N_SPECIES || emblems[s] == null) return;
  color c = world.species[s].col;
  tint(red(c), green(c), blue(c), alpha);
  image(emblems[s], x, y, size, size);
  noTint();
}

String clockText(float sec) {
  int t = max(0, (int) sec);
  return nf(t / 60, 2) + ":" + nf(t % 60, 2);
}

// 0~1 -> 0~1, 끝에서 살짝 넘쳤다 돌아온다 (트위닝용 이징)
float easeOutBack(float t) {
  float c1 = 1.70158, c3 = c1 + 1;
  return 1 + c3 * pow(t - 1, 3) + c1 * pow(t - 1, 2);
}

// 설정 화면 제목 : 글자마다 sin으로 물결, HSB로 색이 돈다
void drawMenuTitle(float x, float y) {
  String t = "SWARM WAR";
  textFont(titleFont);
  textSize(32);
  textAlign(LEFT, TOP);
  colorMode(HSB, 360, 100, 100);
  float cx = x;
  for (int i = 0; i < t.length(); i++) {
    char ch = t.charAt(i);
    float off = sin(frameCount * 0.07 + i * 0.7) * 3;
    fill((i * 32 + frameCount * 1.2) % 360, 45, 100);
    text(ch, cx, y + off);
    cx += textWidth(ch);
  }
  colorMode(RGB, 255);
  textFont(uiFont);
}

// ---------- 전투 개시 알림 ----------

class Announcer {
  String title = "", sub = "";
  int start = -100000;
  final float DUR = 2.6;
  int col = 0xFFFFFFFF;

  void show(String t, String s, int c) {
    title = t;
    sub = s;
    col = c;
    start = millis();
  }

  boolean active() {
    return (millis() - start) / 1000.0 < DUR;
  }

  void draw() {
    float t = (millis() - start) / 1000.0;
    if (t >= DUR) return;
    float fade = t > DUR - 0.5 ? map(t, DUR - 0.5, DUR, 1, 0) : 1;
    float cy = height * 0.36;

    noStroke();                                          // 띠 : 가운데서 양옆으로 펼쳐진다
    float band = easeOutBack(constrain(t / 0.4, 0, 1));
    fill(0, 150 * fade);
    rect(width / 2 - width * 0.5 * band, cy - 70, width * band, 150);

    textFont(titleFont);
    textSize(76);
    textAlign(LEFT, CENTER);
    float total = textWidth(title);
    float x = width / 2 - total / 2;
    for (int i = 0; i < title.length(); i++) {          // 글자마다 0.06초씩 늦게, 크게 -> 제자리 (회전하며)
      char ch = title.charAt(i);
      float cw = textWidth(ch);
      float local = constrain((t - i * 0.06) / 0.45, 0, 1);
      if (local > 0) {
        float e = easeOutBack(local);
        pushMatrix();
        translate(x + cw / 2, cy);
        rotate((1 - e) * -0.5);
        scale(lerp(2.4, 1, e));
        fill(red(col), green(col), blue(col), 255 * local * fade);
        text(ch, -cw / 2, 0);
        popMatrix();
      }
      x += cw;
    }
    textFont(uiFont);
    float st = constrain((t - 0.5) / 0.5, 0, 1);         // 부제 : 아래에서 올라오며 나타난다
    fill(230, 230 * st * fade);
    textSize(20);
    textAlign(CENTER, CENTER);
    text(sub, width / 2, cy + 50 + (1 - st) * 20);
  }
}

// ---------- 결과 화면 ----------

class Finale {
  boolean active;
  PImage snap;
  int startMs, lastMs;
  int winner;
  int col;
  String title = "";
  String[] lines = new String[0];
  float[] ly, lvy;                                 // 제목 글자마다 높이와 속도 (중력으로 떨어져 튕긴다)

  void reset() {
    if (active) cinema.stopVictory();
    active = false;
  }

  void begin(World w, GameMode gm) {
    active = true;
    startMs = lastMs = millis();
    winner = gm.winner;
    col = winner >= 0 ? w.species[winner].col : color(235);
    title = gm.resultText(w);
    ly = new float[title.length()];
    lvy = new float[title.length()];
    for (int i = 0; i < ly.length; i++) ly[i] = -height * 0.45 - i * 40;
    lines = statLines(w);
    snap = makeSnapshot();
    cinema.startVictory();
  }

  String[] statLines(World w) {
    String[] out = new String[N_SPECIES + 1];
    for (int s = 0; s < N_SPECIES; s++) {
      out[s] = w.species[s].name + "    남은 개체 " + w.pop[s] + "    처치 " + w.kills[s] + "    사망 " + w.deaths[s] + "    최대 세대 " + w.maxGen[s];
    }
    out[N_SPECIES] = "전체 사망 " + w.totalDeaths + "    총 번식 " + w.eco.totalBirths;
    return out;
  }

  // 지금 화면을 절반 크기로 줄여 흑백 -> 승리 종족 색으로 물들이기 -> 흐리게 (CH13 pixels[], filter)
  PImage makeSnapshot() {
    loadPixels();
    int sw = max(1, width / 2), sh = max(1, height / 2);
    PImage img = createImage(sw, sh, RGB);
    img.loadPixels();
    boolean ok = pixels != null && pixels.length >= width * height;
    for (int y = 0; y < sh; y++) {
      for (int x = 0; x < sw; x++) {
        if (!ok) {
          img.pixels[y * sw + x] = color(6, 8, 14);
          continue;
        }
        int i = (y * 2) * width + x * 2;          // 2x2 픽셀 평균
        int a = pixels[i], b = pixels[i + 1], c = pixels[i + width], d = pixels[i + width + 1];
        int r = (((a >> 16) & 255) + ((b >> 16) & 255) + ((c >> 16) & 255) + ((d >> 16) & 255)) >> 2;
        int gg = (((a >> 8) & 255) + ((b >> 8) & 255) + ((c >> 8) & 255) + ((d >> 8) & 255)) >> 2;
        int bb = ((a & 255) + (b & 255) + (c & 255) + (d & 255)) >> 2;
        img.pixels[y * sw + x] = color(r, gg, bb);
      }
    }
    img.updatePixels();
    img.filter(GRAY);
    color dark = color(4, 5, 9), hi = lerpColor(color(40), col, 0.6);
    img.loadPixels();
    for (int i = 0; i < img.pixels.length; i++) img.pixels[i] = lerpColor(dark, hi, min(1, brightness(img.pixels[i]) / 255.0 * 1.6));
    img.updatePixels();
    img.filter(BLUR, 2);
    return img;
  }

  void draw(World w, GameMode gm) {
    if (!gm.over) {
      if (active) reset();
      return;
    }
    if (!active) begin(w, gm);
    int now = millis();
    float t = (now - startMs) / 1000.0;
    float dt = constrain((now - lastMs) / 1000.0, 0, 0.05);
    lastMs = now;

    loadPixels();                                  // 배경 : 멈춘 전장 + 승리 영상 (밝은 부분만 더해진다)
    if (pixels != null && pixels.length == width * height && snap != null) {
      cinema.coverBlit(snap.pixels, snap.width, snap.height, 0xFFFFFFFF, false);
      cinema.addVictory(col);
      updatePixels();
    } else {                                       // 화면 픽셀 배열을 쓸 수 없는 환경 : image()로
      if (snap != null) cinema.drawCover(snap);
      else background(0);
      cinema.drawVictorySlow(col);
    }

    float cy = height * 0.4;
    if (winner >= 0 && emblems[winner] != null) {  // 승리 종족 문장 : 천천히 돌며 숨쉬듯
      pushMatrix();
      translate(width / 2, cy);
      rotate(t * 0.25);
      scale(1 + 0.05 * sin(t * 2.5));
      imageMode(CENTER);
      tint(red(col), green(col), blue(col), 80 * min(1, t));
      image(emblems[winner], 0, 0, 320, 320);
      noTint();
      imageMode(CORNER);
      popMatrix();
    }

    textFont(titleFont);                           // 제목 : 글자마다 차례로 떨어져 바닥에서 튕긴다 (CH7 중력과 튕김)
    textSize(78);
    textAlign(LEFT, BASELINE);
    float total = textWidth(title);
    float x = width / 2 - total / 2, base = cy + 28;
    for (int i = 0; i < title.length(); i++) {
      char ch = title.charAt(i);
      float cw = textWidth(ch);
      if (t > i * 0.08) {
        lvy[i] += 2600 * dt;
        ly[i] += lvy[i] * dt;
        if (ly[i] > 0) {
          ly[i] = 0;
          lvy[i] *= -0.45;
          if (abs(lvy[i]) < 60) lvy[i] = 0;
        }
        fill(0, 170);
        text(ch, x + 3, base + ly[i] + 3);
        fill(col);
        text(ch, x, base + ly[i]);
      }
      x += cw;
    }
    textFont(uiFont);

    fill(255);
    textSize(20);
    textAlign(CENTER, TOP);
    text(gm.name() + " 모드   ·   경과 " + clockText(gm.elapsed), width / 2, cy + 60);

    String block = join(lines, "\n");              // 통계 : 타자기처럼 한 글자씩 (CH10 textLeading)
    int n = constrain((int) ((t - 0.9) * 60), 0, block.length());
    textSize(16);
    textLeading(27);
    textAlign(LEFT, TOP);
    float bw = 0;
    for (String l : lines) bw = max(bw, textWidth(l));
    fill(225);
    text(block.substring(0, n), width / 2 - bw / 2, cy + 100);

    if (n == block.length()) {
      fill(200, 160 + 95 * sin(t * 3));
      textSize(15);
      textAlign(CENTER, TOP);
      text("R 재시작     M 모드 변경     O 전장 설정     P 스크린샷", width / 2, cy + 100 + 27 * lines.length + 22);
    }
  }
}
