// 사운드 (라이브러리 없이) : Java에 기본으로 들어 있는 javax.sound.sampled 로 WAV를 재생한다 (화면 전용)
//
//   배경 음악 : 설정 화면(과 시작 인트로)에서는 bgm_menu, 전투 중에는 bgm_battle. 최근 10초 처치 수(전투 강도)에 따라
//               전투 음악이 커지고, 두 음악은 이징으로 부드럽게 바뀐다.
//   효과음    : 교전(sfx_clash), 사망(sfx_death), 명령(sfx_command), 주요 교전 경보(sfx_alert), 승리/패배.
//               화면에 보이는 교전만 소리를 내고, 화면 왼쪽/오른쪽 위치에 따라 좌우로 나뉜다(pan).
//               같은 소리가 겹쳐 날 수 있게 효과음마다 재생기(Clip)를 여러 개 두고 돌려 쓴다.
//   음향 스코프 : 지금 나오는 음악의 파형을 화면 오른쪽 위에 그리고, 주요 교전 고리가 음량에 맞춰 커진다.
//               음악 파일의 소리 값(PCM)을 미리 읽어 두고, 지금 재생 위치 부근 1024개 값을 그린다.
//   [U] 소리 켜기/끄기
//
// 파일은 data 폴더의 WAV (16bit PCM). Java 기본 기능은 MP3를 읽지 못하므로 WAV로 둔다 (docs/MEDIA_PROMPTS.md).
// Minim 같은 라이브러리를 설치하지 않아도 된다. 없는 파일은 건너뛰고, 하나도 없어도 실행된다.
//
// 수업 연결 : CH15 사운드 재생(반복 loop / 멈춤 / 음량), 버퍼 단위 소리 값으로 파형 시각화, map()
//             CH11 이징  CH5 조건문  CH9 사용자 함수

import javax.sound.sampled.*;

// 음악 한 곡 : 반복 재생 + 파형용 소리 값
class MusicTrack {
  Clip clip;
  short[] mono = new short[0];            // 왼쪽+오른쪽 평균 (16bit일 때만)
  int frames;

  MusicTrack(File f) throws Exception {
    AudioInputStream in = AudioSystem.getAudioInputStream(f);
    AudioFormat fmt = in.getFormat();
    byte[] data = in.readAllBytes();
    in.close();
    mono = pcmToMono(fmt, data);
    clip = AudioSystem.getClip();
    clip.open(fmt, data, 0, data.length);
    frames = max(1, clip.getFrameLength());
  }

  // 지금 재생 위치 (반복하므로 곡 길이로 나눈 나머지)
  int position() {
    return (int) (clip.getLongFramePosition() % frames);
  }

  // 재생 위치 i 번째 뒤의 소리 값 (-1~1)
  float sample(int i) {
    if (mono.length == 0) return 0;
    return mono[(position() + i) % mono.length] / 32768.0;
  }

  // 지금 부근 1024개의 크기 (RMS, 0~1)
  float level() {
    if (mono.length == 0) return 0;
    int p = position();
    double s = 0;
    for (int i = 0; i < 1024; i += 2) {
      float v = mono[(p + i) % mono.length] / 32768.0;
      s += v * v;
    }
    return (float) Math.sqrt(s / 512);
  }
}

// 16bit PCM 바이트 -> 채널 평균 소리 값 배열 (다른 형식이면 빈 배열 : 파형만 안 그려지고 재생은 된다)
short[] pcmToMono(AudioFormat fmt, byte[] data) {
  if (fmt.getSampleSizeInBits() != 16 || fmt.getEncoding() != AudioFormat.Encoding.PCM_SIGNED) return new short[0];
  int ch = fmt.getChannels(), fb = fmt.getFrameSize(), n = data.length / fb;
  boolean big = fmt.isBigEndian();
  short[] mono = new short[n];
  for (int i = 0; i < n; i++) {
    int sum = 0;
    for (int c = 0; c < ch; c++) {
      int o = i * fb + c * 2;
      int lo = data[o + (big ? 1 : 0)] & 255, hi = data[o + (big ? 0 : 1)];
      sum += (hi << 8) | lo;
    }
    mono[i] = (short) (sum / ch);
  }
  return mono;
}

// 효과음 하나 : 재생기 여러 개를 돌려 써서 겹쳐 날 수 있게
class SoundEffect {
  Clip[] pool;
  int next;

  SoundEffect(File f, int voices) throws Exception {
    AudioInputStream in = AudioSystem.getAudioInputStream(f);
    AudioFormat fmt = in.getFormat();
    byte[] data = in.readAllBytes();
    in.close();
    pool = new Clip[voices];
    for (int i = 0; i < voices; i++) {
      pool[i] = AudioSystem.getClip();
      pool[i].open(fmt, data, 0, data.length);
    }
  }

  void play(float db, float pan) {
    Clip c = pool[next];
    next = (next + 1) % pool.length;
    c.stop();
    c.setFramePosition(0);
    setClipGain(c, db);
    setClipPan(c, pan);
    c.start();
  }
}

// 음량(dB)과 좌우(-1~1). 출력 장치가 지원할 때만 (모노 소리만 좌우 조절이 되는 장치가 많다)
void setClipGain(Clip c, float db) {
  if (c == null || !c.isControlSupported(FloatControl.Type.MASTER_GAIN)) return;
  FloatControl g = (FloatControl) c.getControl(FloatControl.Type.MASTER_GAIN);
  g.setValue(constrain(db, g.getMinimum(), g.getMaximum()));
}

void setClipPan(Clip c, float pan) {
  if (c == null || !c.isControlSupported(FloatControl.Type.PAN)) return;
  ((FloatControl) c.getControl(FloatControl.Type.PAN)).setValue(constrain(pan, -1, 1));
}

class SoundSystem {
  MusicTrack bgmMenu, bgmBattle;
  SoundEffect sClash, sDeath, sCommand, sAlert, sVictory, sDefeat;
  boolean on = true;
  boolean ready;                          // 사운드를 초기화했는가
  int found, loaded;                      // data 폴더에서 찾은 파일 수, 그중 실제로 읽은 수
  String status = "사운드 없음";
  String lastError = "";

  float gMenu = -60, gBattle = -60;       // 지금 음량 (dB). 목표 음량을 이징으로 따라간다
  float lvl;                              // 화면 연출용 음량 (0~1, 이징)
  int lastClash, lastDeath, lastAlert = -100000;
  boolean wasHot, wasOver;

  final float SILENT = -60;

  void init(PApplet app) {
    ready = true;
    bgmMenu = loadMusic("bgm_menu");
    bgmBattle = loadMusic("bgm_battle");
    sClash = loadEffect("sfx_clash", 4);
    sDeath = loadEffect("sfx_death", 4);
    sCommand = loadEffect("sfx_command", 2);
    sAlert = loadEffect("sfx_alert", 1);
    sVictory = loadEffect("sfx_victory", 1);
    sDefeat = loadEffect("sfx_defeat", 1);
    if (found == 0) status = "사운드 파일 없음 (data 폴더)";
    else if (loaded == 0) status = "사운드 장치를 열 수 없음";
    else status = "사운드 " + loaded + "/" + found;
    println("[미디어] " + status + (lastError.length() > 0 ? " - " + lastError : ""));
    startMusic();
  }

  // data 폴더에서 이름.wav 등을 찾는다 (없으면 null). MP3는 Java 기본 기능으로 못 읽는다.
  String findData(String base) {
    String[] ext = {".wav", ".aif", ".aiff", ".au"};
    for (String e : ext) if (new File(dataPath(base + e)).exists()) return base + e;
    if (new File(dataPath(base + ".mp3")).exists()) lastError = base + ".mp3 는 읽을 수 없음 (WAV로 바꿔 주세요)";
    return null;
  }

  MusicTrack loadMusic(String base) {
    String f = findData(base);
    if (f == null) return null;
    found++;
    try {
      MusicTrack t = new MusicTrack(new File(dataPath(f)));
      loaded++;
      return t;
    }
    catch (Throwable e) {
      lastError = f + " : " + e.getClass().getSimpleName();
      println("음악을 읽지 못함 : " + f + " (" + e + ")");
      return null;
    }
  }

  SoundEffect loadEffect(String base, int voices) {
    String f = findData(base);
    if (f == null) return null;
    found++;
    try {
      SoundEffect s = new SoundEffect(new File(dataPath(f)), voices);
      loaded++;
      return s;
    }
    catch (Throwable e) {
      lastError = f + " : " + e.getClass().getSimpleName();
      println("효과음을 읽지 못함 : " + f + " (" + e + ")");
      return null;
    }
  }

  void startMusic() {
    for (MusicTrack t : new MusicTrack[] {bgmMenu, bgmBattle}) {
      if (t == null) continue;
      setClipGain(t.clip, t == bgmMenu ? gMenu : gBattle);
      t.clip.loop(Clip.LOOP_CONTINUOUSLY);              // 멈춘 곳부터 이어서 반복
    }
  }

  void toggle() {
    on = !on;
    if (!on) {
      if (bgmMenu != null) bgmMenu.clip.stop();
      if (bgmBattle != null) bgmBattle.clip.stop();
    } else {
      startMusic();
    }
  }

  void play(SoundEffect s, float db, float pan) {
    if (!on || s == null) return;
    try {
      s.play(db, pan);
    }
    catch (Throwable e) {
      println("효과음 재생 오류 : " + e);
    }
  }

  // 지휘 명령을 내렸을 때 (입력 처리에서 부른다)
  void command() {
    play(sCommand, -8, 0);
  }

  // 매 프레임 : 사건 기록을 읽어 효과음을 내고, 음악 음량을 맞춘다. Effects.update가 사건을 지우기 전에 부른다.
  void update(World w, Camera cam, WarView v, GameMode gm, int player, boolean menuOpen) {
    if (!ready) return;

    // 전투 강도 = 최근 10초 처치 수 (0~80) -> 전투 음악 -18dB ~ -4dB
    int k10 = 0;
    for (int s = 0; s < N_SPECIES; s++) k10 += v.kills10(s);
    float targetBattle = menuOpen ? SILENT : map(constrain(k10, 0, 80), 0, 80, -18, -4);
    float targetMenu = menuOpen ? -6 : SILENT;
    if (bgmBattle == null && !menuOpen && bgmMenu != null) targetMenu = -14;   // 전투 음악이 없으면 메뉴 음악을 작게 깐다
    gBattle += (targetBattle - gBattle) * 0.03;                              // 이징 : 목표에 다가갈수록 천천히
    gMenu += (targetMenu - gMenu) * 0.03;
    if (on) {
      if (bgmBattle != null) setClipGain(bgmBattle.clip, gBattle);
      if (bgmMenu != null) setClipGain(bgmMenu.clip, gMenu);
    }
    MusicTrack cur = current();
    float raw = (on && cur != null) ? cur.level() : 0;
    lvl += (constrain(raw * 3, 0, 1) - lvl) * 0.2;

    if (!on || menuOpen) {
      wasOver = gm.over;
      return;
    }

    // 화면에 보이는 교전/사망만 센다. 좌우 위치는 평균 화면 x로.
    EventLog ev = w.events;
    int hits = 0, deaths = 0;
    float hx = 0, dx = 0;
    for (int i = 0; i < ev.n; i++) {
      float sx = cam.toScreenX(ev.x[i]), sy = cam.toScreenY(ev.y[i]);
      if (sx < 0 || sx > width || sy < 0 || sy > height) continue;
      if (ev.type[i] == EV_HIT) {
        hits++;
        hx += sx;
      } else if (ev.type[i] == EV_DEATH) {
        deaths++;
        dx += sx;
      }
    }
    int now = millis();
    if (hits > 0 && now - lastClash > 90) {
      lastClash = now;
      play(sClash, map(min(hits, 30), 1, 30, -20, -9), map(hx / hits, 0, width, -0.8, 0.8));
    }
    if (deaths > 0 && now - lastDeath > 140) {
      lastDeath = now;
      play(sDeath, map(min(deaths, 10), 1, 10, -16, -6), map(dx / deaths, 0, width, -0.8, 0.8));
    }

    boolean hot = v.hotN >= BIG_BATTLE;                                      // 주요 교전이 새로 시작되면 경보 (8초에 한 번까지)
    if (hot && !wasHot && now - lastAlert > 8000) {
      lastAlert = now;
      play(sAlert, -8, map(cam.toScreenX(v.hotX), 0, width, -0.6, 0.6));
    }
    wasHot = hot;

    if (gm.over && !wasOver) {                                               // 승패가 정해진 순간
      boolean lost = gm.winner == WIN_PLAYER_LOST || (player >= 0 && gm.winner != player);
      play(lost ? sDefeat : sVictory, -4, 0);
    }
    wasOver = gm.over;
  }

  // 지금 더 크게 나오는 음악
  MusicTrack current() {
    if (bgmBattle != null && gBattle > gMenu) return bgmBattle;
    return bgmMenu != null ? bgmMenu : bgmBattle;
  }

  // 화면 연출에 쓰는 음량 (0~1). 사운드가 없으면 0
  float level() {
    return lvl;
  }

  // 음향 스코프 : 지금 나오는 음악의 파형 (CH15 사운드 시각화). 화면 오른쪽 위, HUD 상단 바 안.
  void drawScope(float x, float y, float w, float h) {
    MusicTrack p = current();
    noStroke();
    fill(0, 120);
    rect(x, y, w, h, 4);
    if (!ready || p == null || !on) {
      fill(140);
      textSize(11);
      textAlign(CENTER, CENTER);
      text(!on ? "소리 꺼짐 [U]" : status, x + w / 2, y + h / 2);
      return;
    }
    stroke(120, 220, 255);
    strokeWeight(1.2);
    noFill();
    beginShape();
    for (int i = 0; i < 1024; i += 11) {                                     // 약 93개 점만 (선 수천 개는 느리다)
      float px = map(i, 0, 1023, x + 4, x + w - 4);
      float py = y + h / 2 + p.sample(i) * (h / 2 - 3);
      vertex(px, py);
    }
    endShape();
    noStroke();
    fill(255, 225, 140);
    rect(x + w - 6, y + h - 2 - lvl * (h - 4), 3, lvl * (h - 4));           // 음량 막대
    fill(170);
    textSize(10);
    textAlign(LEFT, TOP);
    text(p == bgmBattle ? "BGM 전투" : "BGM 메뉴", x + 5, y + 2);
  }

  void stop() {
    for (MusicTrack t : new MusicTrack[] {bgmMenu, bgmBattle}) if (t != null) t.clip.close();
  }
}
