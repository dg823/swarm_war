// 영상 (라이브러리 없이) : 프레임 그림을 차례로 보여 주는 이미지 시퀀스 재생 (화면 전용)
//
//   영상은 data/intro/, data/victory/ 폴더의 0001.jpg, 0002.jpg ... 를 초당 20장씩 보여 준다.
//   Video 라이브러리 없이 Processing 기본 기능(PImage)만 쓰므로 어느 컴퓨터에서나 설치 없이 재생된다.
//   (CH13 "이미지 시퀀스 애니메이션" : 그림 여러 장을 frame 번호로 돌려 보여 주는 방법을 영상 크기로 키운 것)
//
//   시작 인트로 : 켜면 intro를 전체 화면으로 한 번 보여 주며 제목이 나타난다 (Opening, 아무 키/클릭이면 넘김).
//                 그 뒤에도 설정 화면 뒤에서 어둡게 반복 재생된다.
//   승리 영상   : 승패가 정해지면 victory를 한 번 재생한다. 검은 배경 영상을 '더하기'로 합성하고
//                 승리 종족의 색으로 물들인다 (검은 부분은 투명하게 보인다).
//   영상이 재생되지 않으면 이유(폴더 없음, 그림을 못 읽음)를 콘솔 [미디어]와 설정 화면 아래 상태 줄에 표시한다.
//
// 성능 : 그림은 다른 스레드 2개가 Java 기본 ImageIO로 미리 읽어 두고(앞으로 쓸 8장), 지난 그림은 놓아준다(메모리 절약).
//        다른 스레드가 0.4초 넘게 늦으면 지금 그림을 바로 읽어서라도 멈추지 않게 한다.
//        그림을 화면 크기로 늘려 그리면(image(img, x, y, w, h)) Java2D에서 매우 느려서,
//        화면 pixels[]에 최근접 표본으로 직접 복사/합성한다 (coverBlit). 화면 픽셀 배열을 쓸 수 없는 환경이면
//        느리더라도 image()로 그린다. 설정 화면 아래 상태 줄과 콘솔 [미디어]에 '보여 줌 / 읽음' 수가 나온다.
//
// 수업 연결 : CH13 PImage·이미지 읽기(다른 스레드에서 미리 읽기)·pixels[]·합성(ADD)·tint·이미지 시퀀스  CH14 영상 재생(반복/한 번)·프레임
//             CH7 시간에 따른 프레임 번호(millis)  CH4 반복  CH5 조건문
//
// 손전등 지휘(웹캠)는 카메라를 읽으려면 Video 라이브러리가 꼭 필요해서 선택 파일 extras/Webcam.pde 로 뺐다.
// Video 라이브러리를 설치하고 그 파일을 스케치 폴더(swarm_war.pde 옆)로 옮기면 ] 키로 켜진다.

final float SEQ_FPS = 20;            // 프레임 그림을 초당 몇 장 보여 주는가

// ---------- 프레임 그림 영상 ----------

class FrameVideo {
  String dir = "";
  String[] files = new String[0];
  // 그림 칸 : 다른 스레드가 채우므로 스레드 사이에서 안전한 배열을 쓴다.  state : 0 없음, 1 읽는 중, 2 다 읽음, 3 실패
  java.util.concurrent.atomic.AtomicReferenceArray<PImage> slot = new java.util.concurrent.atomic.AtomicReferenceArray<PImage>(0);
  java.util.concurrent.atomic.AtomicIntegerArray state = new java.util.concurrent.atomic.AtomicIntegerArray(0);
  java.util.concurrent.ExecutorService loader;
  PImage last;                        // 마지막으로 보여 준 그림 (다음 그림을 아직 못 읽었으면 이것을 다시 쓴다)
  boolean playing, loop, ended;
  int startMs, pausedMs;              // 재생 시작 시각, 멈췄을 때까지 재생한 시간
  int lastNewMs;                      // 마지막으로 새 그림을 보여 준 시각
  int shownCount, syncCount;          // 보여 준 그림 수, 다른 스레드가 늦어 바로 읽은 횟수
  java.util.concurrent.atomic.AtomicInteger loadedCount = new java.util.concurrent.atomic.AtomicInteger();
  java.util.concurrent.atomic.AtomicInteger failCount = new java.util.concurrent.atomic.AtomicInteger();
  volatile String loadError = "";     // 처음 난 읽기 오류 (원인 찾기용)
  final int AHEAD = 8, KEEP_FIRST = 6;   // 앞으로 쓸 8장을 미리 읽고, 처음 6장은 늘 들고 있는다 (반복/시작이 바로 되게)

  // data/이름/ 폴더의 jpg, png 를 이름 순서로. 그림이 하나도 없으면 false
  boolean open(String name) {
    File d = new File(dataPath(name));
    String[] list = d.isDirectory() ? d.list() : null;
    if (list == null) return false;
    ArrayList<String> ok = new ArrayList<String>();
    for (String f : list) {
      String l = f.toLowerCase();
      if (l.endsWith(".jpg") || l.endsWith(".jpeg") || l.endsWith(".png")) ok.add(f);
    }
    if (ok.size() == 0) return false;
    java.util.Collections.sort(ok);
    dir = name;
    files = ok.toArray(new String[0]);
    slot = new java.util.concurrent.atomic.AtomicReferenceArray<PImage>(files.length);
    state = new java.util.concurrent.atomic.AtomicIntegerArray(files.length);
    loader = java.util.concurrent.Executors.newFixedThreadPool(2, r -> {
      Thread t = new Thread(r, "frame-loader-" + name);
      t.setDaemon(true);                // 프로그램을 끌 때 붙잡지 않게
      return t;
    });
    return true;
  }

  int frames() {
    return files.length;
  }

  float duration() {
    return files.length / SEQ_FPS;
  }

  // 그림 한 장을 읽는다 : Java 기본 ImageIO로 파일을 직접 읽어 PImage로 (어느 스레드에서 불러도 된다)
  PImage readFrame(int i) {
    try {
      java.awt.image.BufferedImage bi = javax.imageio.ImageIO.read(new File(dataPath(dir + "/" + files[i])));
      if (bi == null) throw new IOException("그림 형식을 읽을 수 없음");
      int w = bi.getWidth(), h = bi.getHeight();
      PImage img = new PImage(w, h, RGB);
      bi.getRGB(0, 0, w, h, img.pixels, 0, w);
      loadedCount.incrementAndGet();
      return img;
    }
    catch (Throwable t) {
      failCount.incrementAndGet();
      if (loadError.length() == 0) {
        loadError = files[i] + " : " + t.getClass().getSimpleName() + (t.getMessage() != null ? " " + t.getMessage() : "");
        println("[미디어] 그림 읽기 오류 " + dir + "/" + loadError);
      }
      return null;
    }
  }

  // 다른 스레드에 읽기를 맡긴다 (이미 맡겼거나 읽었으면 그대로)
  void request(int i) {
    if (!state.compareAndSet(i, 0, 1)) return;
    try {
      loader.execute(() -> {
        PImage img = readFrame(i);
        if (img != null) {
          slot.set(i, img);
          state.set(i, 2);
        } else {
          state.set(i, 3);
        }
      });
    }
    catch (Throwable t) {                // 스레드를 못 쓰면 바로 읽는다
      PImage img = readFrame(i);
      slot.set(i, img);
      state.set(i, img != null ? 2 : 3);
    }
  }

  void preload(int n) {
    for (int i = 0; i < min(n, files.length); i++) request(i);
  }

  boolean usable(PImage f) {
    return f != null && f.width > 0 && f.height > 0 && f.pixels != null && f.pixels.length >= f.width * f.height;
  }

  // 멈춘 곳부터 이어서 재생
  void play(boolean lp) {
    loop = lp;
    ended = false;
    startMs = millis() - pausedMs;
    lastNewMs = millis();
    playing = true;
  }

  // 처음부터 재생
  void restart(boolean lp) {
    pausedMs = 0;
    play(lp);
  }

  void pause() {
    if (playing) pausedMs = millis() - startMs;
    playing = false;
  }

  // 매 프레임 : 지금 시각의 그림을 고르고, 앞으로 쓸 그림을 미리 맡기고, 지난 그림은 놓아준다.
  //   보여 줄 그림을 돌려준다 (아직 하나도 못 읽었으면 null). 한 번 재생이 끝났으면 ended = true
  PImage update() {
    int n = files.length;
    if (!playing || n == 0) return last;
    int i = (int) ((millis() - startMs) * SEQ_FPS / 1000);
    if (loop) i %= n;
    else if (i >= n) {
      playing = false;
      ended = true;
      pausedMs = 0;
      return null;
    }
    for (int k = 0; k <= AHEAD; k++) {
      int j = i + k;
      if (j >= n) {
        if (!loop) break;
        j -= n;
      }
      request(j);
    }
    for (int j = KEEP_FIRST; j < n; j++) {                // 지난 그림 놓아주기 (지금 그림 바로 앞 1장은 남긴다)
      int ahead = (j - i + n) % n;
      if (ahead > AHEAD && ahead < n - 1 && state.get(j) == 2) {
        slot.set(j, null);
        state.set(j, 0);
      }
    }
    PImage f = slot.get(i);
    if (!usable(f) && state.get(i) != 3 && millis() - lastNewMs > 400) {   // 다른 스레드가 너무 늦으면 지금 바로 읽는다
      f = readFrame(i);
      if (f != null) {
        slot.set(i, f);
        state.set(i, 2);
        syncCount++;
      } else {
        state.set(i, 3);
      }
    }
    if (usable(f)) {
      if (f != last) {
        shownCount++;
        lastNewMs = millis();
      }
      last = f;
    }
    return last;
  }

  String report() {
    return dir + " 보여 줌 " + shownCount + " · 읽음 " + loadedCount.get() + (failCount.get() > 0 ? " · 실패 " + failCount.get() : "")
      + (syncCount > 0 ? " · 바로 읽음 " + syncCount : "");
  }
}

// ---------- 영상 관리 ----------

class Cinema {
  FrameVideo intro, victory;
  boolean introPlaying;
  boolean victoryPlaying;
  String status = "영상 없음";
  String problem = "";                          // 영상이 안 되는 이유 (설정 화면과 콘솔에 표시)
  int introFrames;                              // 인트로에서 실제로 보여 준 그림 수 (0이면 재생이 안 되는 것)
  int[] cxMap = new int[0];

  void init(PApplet app) {
    intro = openSeq("intro");
    victory = openSeq("victory");
    int n = (intro != null ? 1 : 0) + (victory != null ? 1 : 0);
    status = "영상 " + n + "/2";
    println("[미디어] " + status + (intro != null ? "  intro " + intro.frames() + "장" : "") + (victory != null ? "  victory " + victory.frames() + "장" : "")
      + (problem.length() > 0 ? " - " + problem : "") + "  (data 폴더 : " + dataPath("") + ")");
  }

  void fail(String why) {
    if (problem.length() == 0) problem = why;
    println("[미디어] 영상 문제 : " + why);
  }

  FrameVideo openSeq(String base) {
    FrameVideo v = new FrameVideo();
    if (v.open(base)) {
      v.preload(v.KEEP_FIRST);                    // 처음 몇 장은 미리 읽어 두어 바로 시작되게
      return v;
    }
    fail("data/" + base + "/ 폴더에 그림이 없음 (0001.jpg, 0002.jpg ... 를 넣어야 함)");
    return null;
  }

  // 설정 화면(또는 시작 인트로)이 열려 있는 동안만 인트로를 돌린다 (닫히면 멈춰 CPU와 메모리를 아낀다)
  int lastLogMs = -100000;

  void updateIntro(boolean menuOpen) {
    if (intro == null) return;
    if (introPlaying && millis() - lastLogMs > 5000) {   // 5초마다 콘솔에 재생 상태 (원인 찾기용)
      lastLogMs = millis();
      println("[미디어] " + intro.report());
    }
    if (menuOpen && !introPlaying) {
      intro.play(true);
      introPlaying = true;
    } else if (!menuOpen && introPlaying) {
      intro.pause();
      introPlaying = false;
    }
    if (!introPlaying) return;
    int before = intro.shownCount;
    intro.update();
    introFrames += intro.shownCount - before;
    if (intro.failCount.get() > 0 && introFrames == 0) fail("data/intro 그림을 읽지 못함 : " + intro.loadError);
  }

  // 인트로를 전체 화면에 그린다. mul = 밝기 (0xFFFFFFFF 그대로, 0xFFB0B0B0 약 70%). 그림을 하나라도 보여 줬으면 true
  boolean drawIntro(int mul) {
    if (intro == null || !introPlaying || introFrames == 0 || !intro.usable(intro.last)) return false;
    PImage f = intro.last;
    if (pixels == null || pixels.length != width * height) loadPixels();
    if (pixels != null && pixels.length == width * height) {
      coverBlit(f.pixels, f.width, f.height, mul, false);
      updatePixels();
    } else {                                     // 화면 픽셀 배열을 쓸 수 없는 환경 : 느리지만 image()로 그린다
      noteSlowPath();
      f.updatePixels();
      tint((mul >> 16) & 255);
      drawCover(f);
      noTint();
    }
    return true;
  }

  // 그림을 화면에 꽉 차게 (비율 유지, 넘치는 부분은 잘라냄)
  void drawCover(PImage f) {
    float s = max(width / (float) f.width, height / (float) f.height);
    image(f, (width - f.width * s) / 2, (height - f.height * s) / 2, f.width * s, f.height * s);
  }

  boolean slowNoted;
  void noteSlowPath() {
    if (slowNoted) return;
    slowNoted = true;
    println("[미디어] 화면 픽셀 배열 크기가 달라(" + (pixels == null ? 0 : pixels.length) + " != " + width + "x" + height + ") image()로 그립니다 (조금 느림)");
  }

  // 지금 재생 상태 한 줄 (설정 화면 상태 줄과 콘솔용)
  String live() {
    String s = status;
    if (intro != null) s += "  (" + intro.report() + ")";
    return s;
  }

  // 그림 읽기 오류가 있으면 그 내용
  String loadError() {
    if (intro != null && intro.loadError.length() > 0) return intro.loadError;
    if (victory != null && victory.loadError.length() > 0) return victory.loadError;
    return "";
  }

  float introLength() {
    return intro != null ? min(intro.duration(), 20) : 12.8;
  }

  // 설정 화면 배경 : 인트로 영상을 화면에 꽉 차게, 70% 밝기로. 그렸으면 true
  boolean drawMenuBackground() {
    return drawIntro(0xFFB0B0B0);
  }

  void startVictory() {
    if (victory == null) return;
    victory.restart(false);
    victoryPlaying = true;
  }

  void stopVictory() {
    if (victory != null) victory.pause();
    victoryPlaying = false;
  }

  // 승리 영상의 지금 그림을 화면에 더한다 (loadPixels 뒤, updatePixels 전에 부른다)
  void addVictory(int tintCol) {
    if (!victoryPlaying || victory == null) return;
    PImage f = victory.update();
    if (victory.ended) {                         // 한 번 다 재생했으면 끝 (마지막은 검은 화면이다)
      victoryPlaying = false;
      return;
    }
    if (victory.usable(f)) coverBlit(f.pixels, f.width, f.height, tintCol, true);
  }

  // 화면 픽셀 배열을 쓸 수 없을 때의 승리 영상 : 더하기 섞기 + 색 입히기로 image()
  void drawVictorySlow(int tintCol) {
    if (!victoryPlaying || victory == null) return;
    PImage f = victory.update();
    if (victory.ended) {
      victoryPlaying = false;
      return;
    }
    if (!victory.usable(f)) return;
    f.updatePixels();
    blendMode(ADD);
    tint(tintCol);
    drawCover(f);
    noTint();
    blendMode(BLEND);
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
//   5초 동안 프레임을 하나도 못 읽으면 재생이 안 되는 것으로 보고 이유를 남기고 설정 화면으로 간다.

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
        String err = cinema.loadError();
        cinema.fail(err.length() > 0 ? "intro 그림 읽기 오류 : " + err
          : "intro 그림을 5초 동안 보여 주지 못함 (" + (cinema.intro != null ? cinema.intro.report() : "") + ")");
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

// ---------- 손전등 지휘 (선택 : extras/Webcam.pde) ----------
//   카메라는 Video 라이브러리 없이는 읽을 수 없다. Processing은 import한 라이브러리만 연결하므로,
//   웹캠 코드를 이 스케치에 두면 라이브러리가 없는 컴퓨터에서는 실행 자체가 안 된다.
//   그래서 웹캠 코드는 extras/Webcam.pde 에 두고, 그 파일이 스케치 폴더에 있을 때만 이름으로 찾아 쓴다.

interface WebcamPort {
  void toggle(PApplet app);
  void update(World w, Camera c, WarView v, int player);
  void draw(Camera c, float x, float y);
}

// extras/Webcam.pde 가 없을 때 : ] 키를 누르면 켜는 방법만 알려 준다
class NoWebcam implements WebcamPort {
  public void toggle(PApplet app) {
    toast("손전등 지휘 : Video 라이브러리를 설치하고 extras/Webcam.pde 를 swarm_war.pde 옆으로 옮기면 켜집니다");
  }
  public void update(World w, Camera c, WarView v, int player) {
  }
  public void draw(Camera c, float x, float y) {
  }
}

// 스케치 안에 Webcam 클래스(extras/Webcam.pde)가 있으면 그것을, 없으면 NoWebcam
WebcamPort makeWebcam() {
  try {
    Class<?> c = Class.forName(getClass().getName() + "$Webcam");
    java.lang.reflect.Constructor<?> k = c.getDeclaredConstructor(getClass());
    k.setAccessible(true);
    return (WebcamPort) k.newInstance(this);
  }
  catch (Throwable t) {
    return new NoWebcam();
  }
}
