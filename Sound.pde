// 사운드 (화면 전용 - 시뮬레이션의 사건 기록을 읽기만 한다)
//
//   배경 음악 : 설정 화면에서는 bgm_menu, 전투 중에는 bgm_battle. 최근 10초 처치 수(전투 강도)에 따라
//               전투 음악이 커지고, 두 음악은 이징으로 부드럽게 바뀐다.
//   효과음    : 교전(sfx_clash), 사망(sfx_death), 명령(sfx_command), 주요 교전 경보(sfx_alert), 승리/패배.
//               화면에 보이는 교전만 소리를 내고, 화면 왼쪽/오른쪽 위치에 따라 좌우로 나뉜다(pan).
//               같은 소리가 너무 자주 겹치지 않게 최소 간격을 둔다.
//   음향 스코프 : 지금 나오는 음악의 파형(mix 버퍼)을 화면 오른쪽 위에 그리고, 주요 교전 고리가 음량에 맞춰 커진다.
//   [U] 소리 켜기/끄기
//
// 파일은 스케치의 data 폴더에 둔다 (docs/MEDIA_PROMPTS.md 참고). 없는 파일은 건너뛰고, 하나도 없어도 실행된다.
// 수업 연결 : CH15 Minim, AudioPlayer(loop, pause, setGain), AudioSample(trigger), bufferSize(), mix.get(), map()
//             CH11 이징(easing)  CH5 조건문  CH9 사용자 함수

import ddf.minim.*;

class SoundSystem {
  Minim minim;
  AudioPlayer bgmMenu, bgmBattle;
  AudioSample sClash, sDeath, sCommand, sAlert, sVictory, sDefeat;
  boolean on = true;
  boolean ready;                          // Minim을 만들었는가
  int found, loaded;                      // data 폴더에서 찾은 파일 수, 그중 실제로 읽은 수
  String status = "사운드 없음";

  float gMenu = -60, gBattle = -60;       // 지금 음량 (dB). 목표 음량을 이징으로 따라간다
  float lvl;                              // 화면 연출용 음량 (0~1, 이징)
  int lastClash, lastDeath, lastAlert = -100000;
  boolean wasHot, wasOver;

  final float SILENT = -60;

  void init(PApplet app) {
    try {
      minim = new Minim(app);
      ready = true;
    }
    catch (Throwable e) {
      println("Minim을 시작하지 못함 : " + e);
      return;
    }
    bgmMenu = loadPlayer("bgm_menu");
    bgmBattle = loadPlayer("bgm_battle");
    sClash = loadSample("sfx_clash");
    sDeath = loadSample("sfx_death");
    sCommand = loadSample("sfx_command");
    sAlert = loadSample("sfx_alert");
    sVictory = loadSample("sfx_victory");
    sDefeat = loadSample("sfx_defeat");
    if (found == 0) status = "사운드 파일 없음 (data 폴더)";
    else if (loaded == 0) status = "사운드 장치를 열 수 없음";
    else status = "사운드 " + loaded + "/" + found;
    startMusic();
  }

  // data 폴더에서 이름.mp3 또는 이름.wav 를 찾는다 (없으면 null)
  String findData(String base) {
    String[] ext = {".mp3", ".wav", ".aif", ".aiff"};          // Minim이 읽을 수 있는 형식 (ogg는 안 된다)
    for (String e : ext) if (new File(dataPath(base + e)).exists()) return base + e;
    return null;
  }

  AudioPlayer loadPlayer(String base) {
    String f = findData(base);
    if (f == null || minim == null) return null;
    found++;
    try {
      AudioPlayer p = minim.loadFile(f, 1024);
      if (p != null) loaded++;
      return p;
    }
    catch (Throwable e) {
      println("음악을 읽지 못함 : " + f + " (" + e + ")");
      return null;
    }
  }

  AudioSample loadSample(String base) {
    String f = findData(base);
    if (f == null || minim == null) return null;
    found++;
    try {
      AudioSample s = minim.loadSample(f, 512);
      if (s != null) loaded++;
      return s;
    }
    catch (Throwable e) {
      println("효과음을 읽지 못함 : " + f + " (" + e + ")");
      return null;
    }
  }

  void startMusic() {
    if (bgmMenu != null) {
      setVol(bgmMenu, gMenu);
      bgmMenu.loop();
    }
    if (bgmBattle != null) {
      setVol(bgmBattle, gBattle);
      bgmBattle.loop();
    }
  }

  void toggle() {
    on = !on;
    if (!on) {
      if (bgmMenu != null) bgmMenu.pause();
      if (bgmBattle != null) bgmBattle.pause();
    } else {
      startMusic();
    }
  }

  // 음량 조절이 되는 출력 장치에서만 (안 되는 장치에서 setGain을 부르면 경고가 계속 찍힌다)
  void setVol(AudioSource p, float db) {
    if (p == null) return;
    if (p.hasControl(Controller.GAIN)) p.setGain(db);
  }

  void setPan(AudioSample s, float pan) {
    if (s != null && s.hasControl(Controller.PAN)) s.setPan(constrain(pan, -1, 1));
  }

  void play(AudioSample s, float db, float pan) {
    if (!on || s == null) return;
    setVol(s, db);
    setPan(s, pan);
    s.trigger();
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
      setVol(bgmBattle, gBattle);
      setVol(bgmMenu, gMenu);
    }
    AudioPlayer cur = current();
    float raw = (on && cur != null) ? cur.mix.level() : 0;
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

  AudioPlayer current() {
    if (bgmBattle != null && gBattle > gMenu) return bgmBattle;
    return bgmMenu != null ? bgmMenu : bgmBattle;
  }

  // 화면 연출에 쓰는 음량 (0~1). 사운드가 없으면 0
  float level() {
    return lvl;
  }

  // 음향 스코프 : 지금 나오는 음악의 파형 (CH15 사운드 시각화). 화면 오른쪽 위, HUD 상단 바 안.
  void drawScope(float x, float y, float w, float h) {
    AudioPlayer p = current();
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
    int n = p.bufferSize();
    int stepI = max(1, n / 96);                                              // 96개 점만 (선 수천 개는 느리다)
    stroke(120, 220, 255);
    strokeWeight(1.2);
    noFill();
    beginShape();
    for (int i = 0; i < n; i += stepI) {
      float px = map(i, 0, n - 1, x + 4, x + w - 4);
      float py = y + h / 2 + p.mix.get(i) * (h / 2 - 3);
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
    if (minim != null) minim.stop();
  }
}
