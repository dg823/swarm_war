// 관찰 도구 검증 (OB1~OB4) + 스크린샷. 실행 : tools\run_selftest.ps1 -Only obs

boolean testObserve() {
  boolean saved = worldObstacles;
  worldObstacles = true;
  boolean pass = true;

  // OB1 결정 로그 : 3분 관찰 동안 전략/전술 결정이 기록되고, 모든 기록을 문장으로 바꿀 수 있다
  try {
    World w = new World(950);
    DecisionLog l = new DecisionLog();
    int[] kinds = new int[3];
    for (int st = 0; st < 3 * 3600; st++) {
      w.step();
      l.observe(w);
    }
    for (int i = 0; i < l.n; i++) {
      int b = l.recent(i);
      kinds[l.kind[b]]++;
      String s = l.describe(w, b);
      if (s == null || s.length() == 0) kinds[0] = -999;
    }
    boolean ok = l.total > 0 && kinds[0] > 0 && kinds[1] > 0 && l.n <= DL_CAP;
    report("OB1 결정 로그", ok, "3분 동안 " + l.total + "건 (버퍼 " + l.n + "건 중 전략 " + kinds[0] + ", 전술 " + kinds[1] + ", 분대 " + kinds[2] + ")"
      + (l.n > 0 ? ", 최근: " + l.describe(w, l.recent(0)) : ""));
    pass &= ok;
  } catch (Exception e) {
    report("OB1 결정 로그", false, "예외 " + e);
    e.printStackTrace();
    pass = false;
  }

  // OB2 읽기 전용 : 결정 로그, 개체 선택, 패널 그리기, 통계 저장을 함께 돌려도 시뮬레이션 결과가 같다
  try {
    World a = new World(951), b = new World(951);
    DecisionLog l = new DecisionLog();
    Inspector ins = new Inspector();
    for (int st = 0; st < 2400; st++) {
      a.step();
      b.step();
      l.observe(a);
      if (st % 60 == 0) {
        if (ins.find(a) == null && a.count > 0) ins.select(a.pool[a.count / 2].id);
        ins.drawContent(a, ins.find(a));                 // 패널 내용 계산 (화면에 그려도 시뮬레이션은 건드리지 않는다)
        ins.pick(a, cam, width / 2, height / 2);
      }
      if (st == 1800) exportStats(a, gm, l, sketchPath("obs_export_check"));
    }
    boolean ok = checksum(a) == checksum(b);
    report("OB2 관찰 도구가 결과에 영향 없음", ok, "40초 동안 로그·선택·패널·저장 실행 vs 실행 안 함 -> 체크섬 " + (ok ? "일치" : "불일치"));
    pass &= ok;
  } catch (Exception e) {
    report("OB2 관찰 도구가 결과에 영향 없음", false, "예외 " + e);
    e.printStackTrace();
    pass = false;
  }

  // OB3 개체 선택 : 화면 좌표에서 가장 가까운 개체를 고르고, 먼 곳은 고르지 않는다
  try {
    World w = new World(952);
    w.clear();
    Agent p1 = put(w, 0, 1000, 700);
    Agent p2 = put(w, 1, 1030, 700);
    Camera c = new Camera();
    c.fit(width, height);
    c.zoomAt(c.toScreenX(1000), c.toScreenY(700), 3);
    Inspector ins = new Inspector();
    int got1 = ins.pick(w, c, c.toScreenX(1002), c.toScreenY(701));
    int got2 = ins.pick(w, c, c.toScreenX(1029), c.toScreenY(699));
    int none = ins.pick(w, c, c.toScreenX(1300), c.toScreenY(1000));
    ins.select(p2.id);
    w.removeAt(1);                                       // p2 사망
    boolean lost = ins.find(w) == null;
    boolean ok = got1 == p1.id && got2 == p2.id && none == -1 && lost;
    report("OB3 개체 선택", ok, "가까운 개체 " + (got1 == p1.id ? "O" : "X") + "/" + (got2 == p2.id ? "O" : "X") + ", 빈 곳 선택 없음 " + (none == -1 ? "O" : "X")
      + ", 사망하면 선택 대상 없음 " + (lost ? "O" : "X"));
    pass &= ok;
  } catch (Exception e) {
    report("OB3 개체 선택", false, "예외 " + e);
    pass = false;
  }

  // OB4 통계 저장 : CSV 3개가 만들어지고 행 수와 열 수가 맞는다
  try {
    World w = new World(953);
    DecisionLog l = new DecisionLog();
    for (int st = 0; st < 3600; st++) {
      w.step();
      l.observe(w);
    }
    String dir = sketchPath("obs_export");
    String base = exportStats(w, gm, l, dir);
    String[] ts = loadStrings(dir + "/" + base + "_timeseries.csv");
    String[] sm = loadStrings(dir + "/" + base + "_summary.csv");
    String[] dc = loadStrings(dir + "/" + base + "_decisions.csv");
    boolean bom = ts[0].charAt(0) == '﻿';
    boolean tsOk = ts.length == w.stats.len + 1 && ts[1].split(",").length == 6;
    boolean smOk = sm.length == 1 + 3 + 6 + 5 + NGENE && sm[4].split(",").length == 4;
    boolean dcOk = dc.length == l.n + 1;
    boolean ok = bom && tsOk && smOk && dcOk;
    report("OB4 통계 저장(CSV)", ok, "추이 " + (ts.length - 1) + "행(기대 " + w.stats.len + "), 요약 " + sm.length + "행, 결정 " + (dc.length - 1) + "행(기대 " + l.n + ")"
      + ", 엑셀용 BOM " + (bom ? "O" : "X"));
    pass &= ok;
  } catch (Exception e) {
    report("OB4 통계 저장(CSV)", false, "예외 " + e);
    e.printStackTrace();
    pass = false;
  }
  worldObstacles = saved;
  return pass;
}

// 스크린샷 : 개체 선택 패널 + 결정 로그 + 저장 안내가 함께 보이는 화면
void observeShots() {
  worldObstacles = true;
  world.reset(world.seed);
  dlog.reset();
  dlog.visible = true;
  for (int st = 0; st < 2 * 3600; st++) {
    world.step();
    dlog.observe(world);
  }
  world.countSpecies();
  // 가장 큰 무리 한가운데의 개체를 고르고 그쪽으로 확대
  int s = 0;
  for (int k = 1; k < N_SPECIES; k++) if (world.pop[k] > world.pop[s]) s = k;
  Agent pickA = null;
  float best = 1e18;
  for (int i = 0; i < world.count; i++) {
    Agent a = world.pool[i];
    if (a.species != s) continue;
    float d = sq(a.x - world.cx[s]) + sq(a.y - world.cy[s]);
    if (d < best) {
      best = d;
      pickA = a;
    }
  }
  cam.fit(width, height);
  if (pickA != null) {
    cam.zoomAt(width / 2, height / 2, 2.2);
    cam.cx = pickA.x;
    cam.cy = pickA.y;
    cam.clampCenter();
    insp.select(pickA.id);
  }
  fx.update(world, 0.016);
  hud.lastRefresh = -100;
  rdr.draw(world, cam, -1, fx, gm);
  insp.drawMarker(world, cam);
  hud.draw(world, metrics, -1, timeScale, isPaused, gm, fx);
  minimap.draw(world, view, cam);
  insp.drawPanel(world);
  logPanel.draw(world, dlog);
  toast("통계 저장 : exports/swarm_예시_*.csv (3개)");
  drawToast();
  save(sketchPath("shot_observe.png"));
  println("observe shot: 선택 #" + insp.selId + ", 로그 " + dlog.total + "건");

  // 전쟁 모드(전멸전) 90초 : 전술 AI가 실제로 분대를 움직이는 모습 + 결정 로그 + 전선 오버레이
  world.reset(world.seed);
  gm.setMode(MODE_SURVIVAL, world);
  dlog.reset();
  insp.select(-1);
  for (int st = 0; st < 90 * 60; st++) {
    world.step();
    dlog.observe(world);
  }
  world.countSpecies();
  gm.update(world, -1);
  view.update(world);
  view.analyze(world);
  view.overlay = true;
  rdr.showSquads = true;
  cam.fit(width, height);
  fx.update(world, 0.016);
  hud.lastRefresh = -100;
  logPanel.lastFrame = -100;
  minimap.lastFrame = -100;
  rdr.draw(world, cam, -1, fx, gm);
  hud.draw(world, metrics, -1, timeScale, isPaused, gm, fx);
  minimap.draw(world, view, cam);
  logPanel.draw(world, dlog);
  save(sketchPath("shot_war.png"));
  println("war shot: 계획 " + planName(world.tactics.plan[0]) + "/" + planName(world.tactics.plan[1]) + "/" + planName(world.tactics.plan[2]) + ", 로그 " + dlog.total + "건");
  view.overlay = false;
  rdr.showSquads = false;
}
