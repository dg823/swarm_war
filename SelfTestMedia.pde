// 미디어·연출 검증 (MD1~MD6) + 스크린샷. 실행 : tools\run_selftest.ps1 -Only media
//   지형/열지도/소리/영상/결과 화면/알림/출력은 모두 화면 전용이라 시뮬레이션 결과를 바꾸면 안 된다 (MD2).

boolean testMedia() {
  boolean saved = worldObstacles;
  worldObstacles = true;
  boolean pass = true;

  // MD1 지형 재현성 : 같은 시드면 같은 지형, 다른 시드면 다른 지형. 채널 <= 64 라 열지도(<= 190)를 더해도 넘치지 않는다
  try {
    World a = new World(960), b = new World(961);
    Terrain t = new Terrain();
    t.build(a);
    long h1 = hashPixels(t.ground);
    int maxCh = maxChannel(t.ground);
    t.build(a);
    long h2 = hashPixels(t.ground);
    t.build(b);
    long h3 = hashPixels(t.ground);
    int maxPal = 0;
    for (int c : t.palette) maxPal = max(maxPal, max((c >> 16) & 255, (c >> 8) & 255, c & 255));
    boolean ok = h1 == h2 && h1 != h3 && maxCh <= 64 && maxPal <= 190 && t.ground.width == GROUND_W && t.mini.width == 240;
    report("MD1 지형 재현성", ok, "같은 시드 " + (h1 == h2 ? "같음" : "다름") + ", 다른 시드 " + (h1 != h3 ? "다름" : "같음")
      + ", 지형 최대 채널 " + maxCh + " (<= 64), 열지도 최대 채널 " + maxPal + " (<= 190), 출처 " + t.source);
    pass &= ok;
  }
  catch (Exception e) {
    report("MD1 지형 재현성", false, "예외 " + e);
    e.printStackTrace();
    pass = false;
  }

  // MD2 읽기 전용 : 지형·열지도·소리·바위·결과 화면·알림을 함께 돌려도 시뮬레이션 결과가 같다
  try {
    World a = new World(962), b = new World(962);
    GameMode g2 = new GameMode();
    g2.reset(a);
    boolean savedHeat = terrain.heat;
    terrain.heat = true;
    for (int st = 0; st < 1800; st++) {
      a.step();
      b.step();
      if (st % 6 == 0) {
        terrain.absorb(a.events);
        terrain.update(DT * 6);
        snd.update(a, cam, view, g2, -1, false);
        rdr.draw(a, cam, -1, fx, g2);
        a.events.clear();
      }
      if (st == 900) {                                  // 결과 화면을 한 번 열었다 닫는다
        g2.finish(1);
        finale.draw(a, g2);
        g2.over = false;
        finale.draw(a, g2);
        announcer.show("전투 개시", "검증", a.species[0].col);
        announcer.draw();
      }
    }
    terrain.heat = savedHeat;
    terrain.reset();
    boolean ok = checksum(a) == checksum(b) && !finale.active;
    report("MD2 읽기 전용", ok, "그리기를 함께 돌린 월드와 아닌 월드의 30초 뒤 체크섬 " + (checksum(a) == checksum(b) ? "같음" : "다름")
      + " (" + Long.toHexString(checksum(a)) + ")");
    pass &= ok;
  }
  catch (Exception e) {
    report("MD2 읽기 전용", false, "예외 " + e);
    e.printStackTrace();
    pass = false;
  }

  // MD3 열지도 : 교전 칸(타격 10 + 사망 20) -> 2 + 20 = 22로 가장 뜨겁다. 교전 없는 칸의 사망(굶주림)은 더하지 않는다.
  //             30초 뒤 약 3%(반감기 6초 x 5번)로 식는다. 텍스처에도 보인다
  try {
    Terrain t = new Terrain();
    EventLog ev = new EventLog();
    for (int i = 0; i < 20; i++) ev.add(EV_DEATH, 1230, 640, 0);
    for (int i = 0; i < 10; i++) ev.add(EV_HIT, 1230, 640, 1, 1220, 640);
    for (int i = 0; i < 5; i++) ev.add(EV_DEATH, 300, 300, 2);
    t.absorb(ev);
    t.update(0);
    int c = t.cellOf(1230, 640);
    float v0 = t.heatV[c];
    float quiet = t.heatV[t.cellOf(300, 300)];
    boolean hottest = abs(t.heatPeak - v0) < 1e-4 && quiet == 0;
    t.heat = true;
    t.buildHeatTex();
    int tx = (int) (1230 / HEAT_CELL * HEAT_SUB), ty = (int) (640 / HEAT_CELL * HEAT_SUB);
    int texel = t.heatTex[ty * t.htw + tx];
    for (int i = 0; i < 30 * 60; i++) t.update(DT);
    float ratio = t.heatV[c] / v0;
    boolean ok = hottest && abs(v0 - 22) < 1e-3 && texel != 0 && ratio > 0.025 && ratio < 0.038;
    report("MD3 열지도", ok, "교전 칸 값 " + nf(v0, 1, 2) + " (기대 22)" + (hottest ? ", 가장 뜨거움" : ", 최대 아님") + ", 교전 없는 칸 " + nf(quiet, 1, 2)
      + ", 텍스처 색 #" + hex(texel, 6) + ", 30초 뒤 " + nf(ratio * 100, 1, 1) + "% (기대 3.1%)");
    pass &= ok;
  }
  catch (Exception e) {
    report("MD3 열지도", false, "예외 " + e);
    e.printStackTrace();
    pass = false;
  }

  // MD4 미디어 파일이 없어도 : 없는 파일은 null, 소리·영상·카메라 함수가 예외 없이 지나간다
  try {
    SoundSystem s = new SoundSystem();
    Cinema c = new Cinema();
    WebcamPort wc = makeWebcam();               // extras/Webcam.pde 가 없으므로 NoWebcam
    GameMode g2 = new GameMode();
    g2.reset(world);
    boolean nulls = s.findData("no_such_sound_file") == null && c.openSeq("no_such_movie_file") == null;
    s.command();
    s.update(world, cam, view, g2, -1, false);
    s.drawScope(10, 10, 190, 50);
    c.updateIntro(true);
    boolean bg = c.drawMenuBackground();
    c.startVictory();
    loadPixels();
    c.addVictory(color(255, 0, 0));
    c.stopVictory();
    wc.update(world, cam, view, -1);
    wc.draw(cam, 10, 10);
    boolean noCam = wc instanceof NoWebcam;
    wc.toggle(this);
    boolean ok = nulls && !bg && s.level() == 0 && noCam;
    report("MD4 미디어 없음", ok, "없는 파일 -> null " + nulls + ", 인트로 배경 " + bg + ", 음량 " + s.level() + ", 웹캠 " + (noCam ? "선택 파일 없음(안내만)" : "있음"));
    pass &= ok;
  }
  catch (Throwable e) {
    report("MD4 미디어 없음", false, "예외 " + e);
    e.printStackTrace();
    pass = false;
  }

  // MD5 출력 : 스크린샷(saveFrame)과 전장 PDF(beginRecord/endRecord)가 파일로 남는다
  try {
    File dir = new File(sketchPath("captures"));
    int before = dir.exists() ? dir.list().length : 0;
    rdr.draw(world, cam, -1, fx, gm);
    rec.requestShot();
    rec.afterFrame();
    rec.requestPdf();
    rec.beginPdf();
    rdr.draw(world, cam, -1, fx, gm);
    rec.endPdf();
    File pdf = new File(sketchPath(rec.pdfPath));
    int after = dir.exists() ? dir.list().length : 0;
    boolean ok = after - before == 2 && pdf.exists() && pdf.length() > 2000;
    report("MD5 출력", ok, "captures 폴더 파일 " + before + " -> " + after + ", PDF " + (pdf.exists() ? pdf.length() / 1024 + "KB" : "없음"));
    pass &= ok;
  }
  catch (Throwable e) {
    report("MD5 출력", false, "예외 " + e);
    e.printStackTrace();
    pass = false;
  }

  // MD7 프레임 그림 영상 : 그림 12장을 초당 20장으로 차례대로 보여 주고(뒤로 가지 않음), 한 번 재생이면 끝나며,
  //                       반복 재생에서 들고 있는 그림 수가 미리 읽기 범위를 넘지 않는다 (메모리)
  try {
    File d = new File(dataPath("md_seq"));
    d.mkdirs();
    for (int i = 0; i < 40; i++) {
      PImage im = createImage(64, 36, RGB);
      im.loadPixels();
      java.util.Arrays.fill(im.pixels, color(i * 6, 50, 200));   // 빨강 값에 그림 번호를 넣는다
      im.updatePixels();
      im.save(dataPath("md_seq/" + nf(i + 1, 4) + ".png"));
    }
    FrameVideo v = new FrameVideo();
    boolean opened = v.open("md_seq");
    v.preload(v.KEEP_FIRST);
    v.restart(false);
    int lastIdx = -1, distinct = 0;
    boolean backwards = false;
    int t0 = millis();
    while (!v.ended && millis() - t0 < 5000) {
      PImage f = v.update();
      if (v.usable(f)) {
        int idx = round(red(f.pixels[0]) / 6);
        if (idx < lastIdx) backwards = true;
        if (idx != lastIdx) distinct++;
        lastIdx = idx;
      }
      delay(10);
    }
    float took = (millis() - t0) / 1000.0;
    v.restart(true);                                    // 반복 재생 3초 : 들고 있는 그림 수 확인
    int maxHeld = 0;
    t0 = millis();
    while (millis() - t0 < 3000) {
      v.update();
      int held = 0;
      for (int j = 0; j < v.slot.length(); j++) if (v.slot.get(j) != null) held++;
      maxHeld = max(maxHeld, held);
      delay(10);
    }
    boolean ok = opened && v.frames() == 40 && !backwards && distinct >= 20 && lastIdx >= 36 && v.ended == false && took > 1.8 && took < 2.6
      && maxHeld <= v.AHEAD + v.KEEP_FIRST + 2;
    report("MD7 프레임 영상", ok, "40장 한 번 재생 " + nf(took, 1, 2) + "초 (기대 2.0), 보여 준 그림 " + distinct + "장, 마지막 " + lastIdx
      + (backwards ? ", 뒤로 감!" : ", 순서 맞음") + ", 반복 중 들고 있는 그림 최대 " + maxHeld + "장 (<= " + (v.AHEAD + v.KEEP_FIRST + 2) + ")");
    pass &= ok;
  }
  catch (Exception e) {
    report("MD7 프레임 영상", false, "예외 " + e);
    e.printStackTrace();
    pass = false;
  }

  // MD8 사운드 (라이브러리 없이) : WAV를 Java 기본 기능으로 읽어 파형용 값으로 바꾼다 (왼 1000, 오른 3000 -> 평균 2000).
  //                             MP3만 있으면 읽지 않고 WAV로 바꾸라는 안내를 남긴다
  try {
    int n = 4410;
    byte[] b = new byte[n * 4];
    for (int i = 0; i < n; i++) {
      b[i * 4] = (byte) (1000 & 255);
      b[i * 4 + 1] = (byte) (1000 >> 8);
      b[i * 4 + 2] = (byte) (3000 & 255);
      b[i * 4 + 3] = (byte) (3000 >> 8);
    }
    AudioFormat fmt = new AudioFormat(44100, 16, 2, true, false);
    File wav = new File(dataPath("md_tone.wav"));
    AudioSystem.write(new AudioInputStream(new java.io.ByteArrayInputStream(b), fmt, n), AudioFileFormat.Type.WAVE, wav);
    AudioInputStream in = AudioSystem.getAudioInputStream(wav);
    short[] mono = pcmToMono(in.getFormat(), in.readAllBytes());
    in.close();
    saveBytes(dataPath("md_only.mp3"), new byte[16]);
    SoundSystem s = new SoundSystem();
    boolean mp3Skipped = s.findData("md_only") == null && s.lastError.indexOf("WAV") >= 0;
    boolean wavFound = "md_tone.wav".equals(s.findData("md_tone"));
    boolean ok = mono.length == n && mono[0] == 2000 && mono[n - 1] == 2000 && mp3Skipped && wavFound;
    report("MD8 사운드 읽기", ok, "소리 값 " + mono.length + "개, 첫 값 " + (mono.length > 0 ? mono[0] : -1) + " (기대 2000), MP3 안내 " + mp3Skipped + ", WAV 찾기 " + wavFound);
    pass &= ok;
  }
  catch (Exception e) {
    report("MD8 사운드 읽기", false, "예외 " + e);
    e.printStackTrace();
    pass = false;
  }

  // MD6 (참고) 지형 복사 시간 : 화면 크기 pixels[]에 지형(+열지도)을 쓰는 데 걸리는 시간
  try {
    terrain.ensure(world);
    cam.fit(width, height);
    float[] ms = new float[2];
    for (int mode = 0; mode < 2; mode++) {
      terrain.heat = mode == 1;
      terrain.heatPeak = mode == 1 ? 5 : 0;
      float sum = 0;
      for (int i = 0; i < 40; i++) {
        terrain.drawScreen(cam);
        if (i >= 10) sum += terrain.lastBlitMs;
      }
      ms[mode] = sum / 30;
    }
    terrain.heat = false;
    terrain.reset();
    println("[INFO] MD6 지형 복사 " + width + "x" + height + " : 지형만 " + nf(ms[0], 1, 2) + "ms, 지형+열지도 " + nf(ms[1], 1, 2) + "ms (background() 대신)");
  }
  catch (Exception e) {
    println("[INFO] MD6 측정 실패 " + e);
  }

  worldObstacles = saved;
  println(pass ? "=== MEDIA PASS ===" : "=== MEDIA FAILED ===");
  return pass;
}

long hashPixels(PImage img) {
  img.loadPixels();
  long h = 1469598103934665603L;
  for (int p : img.pixels) {
    h ^= p;
    h *= 1099511628211L;
  }
  return h;
}

int maxChannel(PImage img) {
  img.loadPixels();
  int m = 0;
  for (int p : img.pixels) m = max(m, max((p >> 16) & 255, (p >> 8) & 255, p & 255));
  return m;
}

// draw()에서 : 지형+열지도, 결과 화면, 전투 개시 알림, 설정 화면 스크린샷
void mediaShots() {
  worldObstacles = true;
  world.reset(world.seed);
  for (int i = 0; i < 1500; i++) {
    world.step();
    terrain.absorb(world.events);
    terrain.update(DT);
    world.events.clear();
  }
  world.countSpecies();
  cam.fit(width, height);
  fitToFreeArea();
  terrain.heat = true;
  terrain.heatTexFrame = -100;
  terrain.update(0);
  view.update(world);
  fx.update(world, 0.016);
  rdr.draw(world, cam, -1, fx, gm);
  hud.lastRefresh = -100;
  hud.draw(world, metrics, -1, timeScale, isPaused, gm, fx);
  minimap.lastFrame = -100;
  minimap.draw(world, view, cam);
  terrain.drawLegend(16, hud.BAR_H + 36);
  snd.drawScope(width - 206, 6, 194, 52);
  save(sketchPath("shot_media_heat.png"));
  terrain.heat = false;

  rdr.draw(world, cam, -1, fx, gm);                     // 결과 화면 : 글자가 다 떨어지고 통계가 다 찍힌 뒤
  gm.finish(0);
  for (int i = 0; i < 160; i++) {
    finale.startMs -= 50;
    finale.lastMs = millis() - 50;
    hud.draw(world, metrics, -1, timeScale, isPaused, gm, fx);
  }
  save(sketchPath("shot_media_finale.png"));
  gm.over = false;
  finale.draw(world, gm);

  rdr.draw(world, cam, -1, fx, gm);                     // 전투 개시 알림 (1.1초 지점)
  hud.lastRefresh = -100;
  hud.draw(world, metrics, -1, timeScale, isPaused, gm, fx);
  announcer.show("전투 개시", "정복전 모드  ·  RED 지휘", world.species[0].col);
  announcer.start = millis() - 1100;
  announcer.draw();
  save(sketchPath("shot_media_announce.png"));

  menu.open = true;                                     // 설정 화면 : 제목 애니메이션과 종족 문장
  menu.sel = 3;
  rdr.draw(world, cam, -1, fx, gm);
  menu.draw();
  save(sketchPath("shot_media_menu.png"));
  menu.open = false;
  println("media shots saved");
}
