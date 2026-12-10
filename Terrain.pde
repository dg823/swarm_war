// 전장 지형, 전투 열지도, 바위 모양 (화면 전용 - 시뮬레이션을 읽기만 한다. 켜고 꺼도 시드 결과가 같다)
//
//   지형 [Y]     : noise()로 만든 등고선 지형. 시드마다 다르고 같은 시드면 같다. 오아시스 주변은 푸르게.
//                  data/ground.png(또는 .jpg)가 있으면 그 이미지를 어둡게 바꿔 지형으로 쓴다.
//   전투 열지도 [K] : 최근 타격/전사 위치를 칸마다 모아 HSB 팔레트로 칠한다 (6초마다 절반으로 식는다).
//                  사망 기록에는 원인이 없어서, 교전이 있었던 칸(타격 열 0.3 이상)의 사망만 전사로 센다
//                  (교전 없는 곳의 굶어 죽음이 지도를 덮지 않도록).
//   바위          : 장애물을 noise로 울퉁불퉁한 다각형으로 그린다 (충돌 판정은 기존 원 그대로).
//
// 수업 연결 : CH6 noise()/noiseSeed()  CH3 colorMode(HSB)·lerpColor()·color()  CH4 중첩 for
//             CH13 PImage·createImage·loadImage·pixels[]·loadPixels()/updatePixels()·filter(BLUR)·resize()
//             CH9 사용자 함수(반환값이 있는 함수 포함)
//
// 성능 : Java2D에서 큰 이미지를 확대/축소해 그리면(image(img, x, y, w, h)) 수십 ms가 걸린다.
//        그래서 화면 픽셀마다 '어느 텍셀을 쓸지'를 열/행 표로 미리 계산하고, 화면의 pixels[]에 직접 복사한다
//        (최근접 표본, 약 1~2ms). 이 복사가 background()를 대신한다.

final int TEX_W = 600, TEX_H = 375;          // noise로 계산하는 해상도 (월드 4px = 1텍셀)
final int GROUND_W = 1200, GROUND_H = 750;   // 부드럽게 2배로 키운 최종 지형 (월드 2px = 1텍셀)
final float HEAT_CELL = 50;                  // 열지도 칸 크기 (월드 px)
final int HEAT_SUB = 4;                      // 열지도 칸 하나를 4x4로 보간해 부드럽게 보이게
final float HEAT_HALF_LIFE = 6;              // 열지도가 절반으로 식는 시간 (초)
final int BG_COL = 0xFF06080E;               // 월드 밖 배경 (기존 background(6, 8, 14)와 같은 색)

class Terrain {
  boolean show = true;                       // Y : 지형 표시
  boolean heat = false;                      // K : 전투 열지도
  PImage ground, mini;                       // 지형 (1200x750), 미니맵용 축소본 (240x150)
  long builtSeed = Long.MIN_VALUE;
  String source = "noise";                   // 지형을 무엇으로 만들었는가 (noise 또는 파일 이름)

  // 열지도
  final int hcols = ceil(WORLD_W / HEAT_CELL), hrows = ceil(WORLD_H / HEAT_CELL);
  final int htw = hcols * HEAT_SUB, hth = hrows * HEAT_SUB;
  float[] heatV = new float[hcols * hrows];
  int[] heatTex = new int[htw * hth];        // 지형 색에 더할 RGB (알파 0). 채널 합이 255를 넘지 않게 지형 <= 64, 열 <= 190
  int[] palette = new int[256];
  float heatPeak;                            // 최근 가장 뜨거운 칸 (팔레트 눈금을 맞춘다)
  int heatTexFrame = -100;
  PImage legend;

  // 화면 열/행 -> 텍셀 표
  int[] colIdx, rowIdx, hColIdx, hRowIdx;
  float lastBlitMs;

  // 바위
  final int ROCK_V = 36;
  float[][] rockX, rockY;
  int rockKey = 0;

  Terrain() {
    buildPalette();
  }

  // ---------- 지형 만들기 ----------

  // 시드가 바뀌면 다시 만든다 (같은 시드로 재시작하면 그대로 쓴다)
  void ensure(World w) {
    if (w.seed != builtSeed) build(w);
  }

  void build(World w) {
    builtSeed = w.seed;
    PImage img = loadGroundFile();
    if (img == null) img = noiseGround(w);
    ground = img;
    mini = ground.copy();
    mini.resize(240, 150);                    // 미니맵 크기로 한 번만 줄여 둔다 (매번 줄이면 느리다)
    ground.loadPixels();
  }

  // data 폴더의 그림이 있으면 그것을 어둡고 푸르게 바꿔 쓴다 (CH13 loadImage, pixels[])
  PImage loadGroundFile() {
    String[] names = {"ground.png", "ground.jpg"};
    for (String f : names) {
      if (!new File(dataPath(f)).exists()) continue;
      try {
        PImage src = loadImage(f);
        if (src == null || src.width <= 0) continue;
        src.resize(GROUND_W, GROUND_H);
        src.filter(GRAY);                     // 색을 빼고 (CH13 filter)
        src.loadPixels();
        color dark = color(5, 7, 12), light = color(30, 36, 48);
        for (int i = 0; i < src.pixels.length; i++) {
          src.pixels[i] = lerpColor(dark, light, brightness(src.pixels[i]) / 255.0);   // 어두운 전장 색으로 다시 칠한다
        }
        src.updatePixels();
        source = f;
        return src;
      }
      catch (Exception e) {
        println("지형 그림을 읽지 못함 : " + f + " (" + e + ")");
      }
    }
    return null;
  }

  // noise 등고선 지형 (CH6 noise, CH3 lerpColor, CH13 pixels[])
  PImage noiseGround(World w) {
    noiseSeed(w.seed);                        // Processing noise의 시드만 바꾼다 (시뮬레이션은 World.rng만 쓰므로 영향 없음)
    noiseDetail(4, 0.5);
    color low = color(6, 8, 13), high = color(22, 26, 34), line = color(34, 40, 52), oasis = color(10, 30, 22);
    PImage img = createImage(TEX_W, TEX_H, RGB);
    img.loadPixels();
    for (int ty = 0; ty < TEX_H; ty++) {
      for (int tx = 0; tx < TEX_W; tx++) {
        float wx = (tx + 0.5) * WORLD_W / TEX_W, wy = (ty + 0.5) * WORLD_H / TEX_H;
        float e = elevation(wx, wy);
        color c = lerpColor(low, high, e);
        float band = (e * 12) % 1.0;          // 높이가 1/12씩 바뀔 때마다 등고선
        if (band < 0.07) c = lerpColor(c, line, 0.7);
        float o = oasisGlow(w, wx, wy);
        if (o > 0) c = lerpColor(c, oasis, o);
        float edge = min(min(wx, WORLD_W - wx), min(wy, WORLD_H - wy));   // 가장자리는 조금 어둡게
        if (edge < 120) c = lerpColor(c, low, 0.6 * (1 - edge / 120));
        img.pixels[ty * TEX_W + tx] = c;
      }
    }
    img.updatePixels();
    img.resize(GROUND_W, GROUND_H);           // 2배로 부드럽게 키운다
    img.filter(BLUR, 1);                      // 계단 무늬를 줄인다 (CH13 filter)
    source = "noise";
    return img;
  }

  // 0~1 높이 : 큰 언덕 + 잔물결 (반환값이 있는 함수, CH9)
  float elevation(float wx, float wy) {
    float big = noise(wx * 0.0021, wy * 0.0021);
    float small = noise(wx * 0.011 + 40, wy * 0.011 + 40);
    return constrain(big * 0.85 + small * 0.25 - 0.1, 0, 1);
  }

  // 오아시스(먹이가 많이 나는 곳) 주변의 녹색 정도 0~0.6
  float oasisGlow(World w, float wx, float wy) {
    float best = 0;
    for (int i = 0; i < w.eco.hotX.length; i++) {
      float d = dist(wx, wy, w.eco.hotX[i], w.eco.hotY[i]);
      if (d < 260) best = max(best, sq(1 - d / 260) * 0.6);
    }
    return best;
  }

  // ---------- 열지도 ----------

  // 파랑 -> 보라 -> 빨강 -> 노랑 (CH3 colorMode(HSB)). 지형 색에 더해지므로 채널을 190 이하로 줄인다.
  void buildPalette() {
    colorMode(HSB, 360, 100, 100);
    for (int i = 0; i < 256; i++) {
      float t = i / 255.0;
      float hue = t < 0.6 ? lerp(240, 360, t / 0.6) : lerp(0, 52, (t - 0.6) / 0.4);
      color c = color(hue % 360, lerp(90, 70, t), 100 * min(1, t * 1.5));
      // red()/green()/blue()는 지금 색 모드(HSB 360/100/100)의 범위로 돌려주므로, 비트 연산으로 0~255 값을 꺼낸다
      int r = (c >> 16) & 255, gr = (c >> 8) & 255, b = c & 255;
      palette[i] = (int(r * 0.74) << 16) | (int(gr * 0.74) << 8) | int(b * 0.74);
    }
    colorMode(RGB, 255);
    legend = createImage(160, 8, RGB);
    legend.loadPixels();
    for (int x = 0; x < 160; x++) for (int y = 0; y < 8; y++) legend.pixels[y * 160 + x] = 0xFF000000 | palette[x * 255 / 159];
    legend.updatePixels();
  }

  void reset() {
    java.util.Arrays.fill(heatV, 0);
    java.util.Arrays.fill(heatTex, 0);
    heatPeak = 0;
  }

  // 이번 프레임의 사건을 모은다. Effects.update가 사건 기록을 지우기 전에 불러야 한다.
  //   타격을 먼저 더하고, 그다음 교전 칸(열 0.3 이상)의 사망을 전사로 더한다.
  void absorb(EventLog ev) {
    for (int i = 0; i < ev.n; i++) {
      if (ev.type[i] != EV_HIT) continue;
      int c = cellOf(ev.x[i], ev.y[i]);
      if (c >= 0) heatV[c] += 0.2;
    }
    for (int i = 0; i < ev.n; i++) {
      if (ev.type[i] != EV_DEATH) continue;
      int c = cellOf(ev.x[i], ev.y[i]);
      if (c >= 0 && heatV[c] >= 0.3) heatV[c] += 1;
    }
  }

  int cellOf(float x, float y) {
    int cx = (int) (x / HEAT_CELL), cy = (int) (y / HEAT_CELL);
    if (cx < 0 || cy < 0 || cx >= hcols || cy >= hrows) return -1;
    return cy * hcols + cx;
  }

  // 식히기 (매 프레임) + 열지도 텍스처 다시 만들기 (켜져 있을 때 10Hz)
  void update(float dt) {
    float k = pow(0.5, dt / HEAT_HALF_LIFE);
    float peak = 0;
    for (int i = 0; i < heatV.length; i++) {
      heatV[i] *= k;
      if (heatV[i] > peak) peak = heatV[i];
    }
    heatPeak = peak;
    if (heat && frameCount - heatTexFrame >= 6) {
      heatTexFrame = frameCount;
      buildHeatTex();
    }
  }

  // 칸 값을 쌍선형 보간해 4배 촘촘한 텍스처로 (CH4 중첩 for)
  void buildHeatTex() {
    float scale = max(heatPeak, 3);           // 눈금 : 가장 뜨거운 칸이 노랑 (작은 교전도 보이게 최소 3)
    for (int y = 0; y < hth; y++) {
      float fy = (y + 0.5) / HEAT_SUB - 0.5;
      int y0 = constrain(floor(fy), 0, hrows - 1), y1 = min(y0 + 1, hrows - 1);
      float ty = constrain(fy - y0, 0, 1);
      for (int x = 0; x < htw; x++) {
        float fx = (x + 0.5) / HEAT_SUB - 0.5;
        int x0 = constrain(floor(fx), 0, hcols - 1), x1 = min(x0 + 1, hcols - 1);
        float tx = constrain(fx - x0, 0, 1);
        float v = lerp(lerp(heatV[y0 * hcols + x0], heatV[y0 * hcols + x1], tx),
          lerp(heatV[y1 * hcols + x0], heatV[y1 * hcols + x1], tx), ty);
        int idx = constrain((int) (sqrt(v / scale) * 255), 0, 255);   // 제곱근 : 작은 값도 보이게
        heatTex[y * htw + x] = idx < 24 ? 0 : palette[idx];
      }
    }
  }

  // ---------- 화면에 그리기 ----------

  // 지형(+열지도)을 화면 pixels[]에 직접 쓴다. 그렸으면 true (background()를 대신한다)
  boolean drawScreen(Camera cam) {
    if (!show && !heat) return false;
    if (ground == null) return false;
    long t0 = System.nanoTime();
    // 화면 픽셀을 모두 덮어쓰므로 지난 화면을 읽어 올 필요가 없다 : 배열이 없을 때만 loadPixels (프레임당 약 0.5ms 절약)
    if (pixels == null || pixels.length != width * height) loadPixels();
    if (pixels == null || pixels.length != width * height) return false;   // 고해상도(pixelDensity 2)면 쓰지 않는다
    int W = width, H = height;
    if (colIdx == null || colIdx.length != W || rowIdx.length != H) {
      colIdx = new int[W];
      hColIdx = new int[W];
      rowIdx = new int[H];
      hRowIdx = new int[H];
    }
    float wl = cam.toWorldX(0), wt = cam.toWorldY(0), z = cam.zoom;
    float gx = GROUND_W / WORLD_W, gy = GROUND_H / WORLD_H;
    for (int x = 0; x < W; x++) {
      float wx = wl + (x + 0.5) / z;
      colIdx[x] = (wx < 0 || wx >= WORLD_W) ? -1 : min((int) (wx * gx), GROUND_W - 1);
      hColIdx[x] = constrain((int) (wx / HEAT_CELL * HEAT_SUB), 0, htw - 1);
    }
    for (int y = 0; y < H; y++) {
      float wy = wt + (y + 0.5) / z;
      rowIdx[y] = (wy < 0 || wy >= WORLD_H) ? -1 : min((int) (wy * gy), GROUND_H - 1) * GROUND_W;
      hRowIdx[y] = constrain((int) (wy / HEAT_CELL * HEAT_SUB), 0, hth - 1) * htw;
    }
    int[] p = pixels, src = ground.pixels;
    boolean useHeat = heat && heatPeak > 0.02;
    boolean useGround = show;
    int k = 0;
    for (int y = 0; y < H; y++) {
      int r = rowIdx[y];
      if (r < 0) {
        java.util.Arrays.fill(p, k, k + W, BG_COL);
        k += W;
        continue;
      }
      int hr = hRowIdx[y];
      for (int x = 0; x < W; x++, k++) {
        int c = colIdx[x];
        if (c < 0) {
          p[k] = BG_COL;
          continue;
        }
        int v = useGround ? src[r + c] : BG_COL;
        if (useHeat) v += heatTex[hr + hColIdx[x]];       // 채널 합이 255를 넘지 않게 맞춰 두어 그냥 더해도 된다
        p[k] = v;
      }
    }
    updatePixels();
    lastBlitMs = (System.nanoTime() - t0) / 1e6;
    return true;
  }

  // 열지도 범례 (화면 왼쪽, 모드 줄 아래)
  void drawLegend(float x, float y) {
    if (!heat) return;
    noStroke();
    fill(0, 150);
    rect(x - 6, y - 4, 172, 38, 5);
    image(legend, x, y + 20);
    fill(230);
    textSize(12);
    textAlign(LEFT, TOP);
    text("전투 열지도 [K]  최근 교전·전사", x, y);
  }

  // ---------- 바위 ----------

  // 장애물마다 noise로 반지름이 조금씩 다른 다각형을 만든다 (장애물이 바뀌었을 때만)
  void ensureRocks(World w) {
    int key = w.nObs;
    for (int o = 0; o < w.nObs; o++) key = key * 31 + (int) (w.obX[o] * 7 + w.obY[o] * 13 + w.obR[o]);
    if (rockX != null && key == rockKey && rockX.length == w.nObs) return;
    rockKey = key;
    rockX = new float[w.nObs][ROCK_V];
    rockY = new float[w.nObs][ROCK_V];
    for (int o = 0; o < w.nObs; o++) {
      for (int i = 0; i < ROCK_V; i++) {
        float a = TWO_PI * i / ROCK_V;
        float n = noise(o * 10 + cos(a) * 1.3 + 5, sin(a) * 1.3 + 5);   // 원을 따라 도는 noise : 처음과 끝이 이어진다
        float r = w.obR[o] * (0.9 + 0.22 * n);
        rockX[o][i] = w.obX[o] + cos(a) * r;
        rockY[o][i] = w.obY[o] + sin(a) * r;
      }
    }
  }

  void drawRock(int o, float shrink) {
    float cx = 0, cy = 0;
    for (int i = 0; i < ROCK_V; i++) {
      cx += rockX[o][i];
      cy += rockY[o][i];
    }
    cx /= ROCK_V;
    cy /= ROCK_V;
    beginShape();
    for (int i = 0; i < ROCK_V; i++) vertex(cx + (rockX[o][i] - cx) * shrink, cy + (rockY[o][i] - cy) * shrink);
    endShape(CLOSE);
  }
}
