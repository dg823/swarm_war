// 최종 검증 (V1.0) : 장시간 실행과 극단 상황
//   LR  30분 장시간 실행 : 불변식, 메모리 증가, 스텝 시간 추이 (장애물·전술·진형·화면 분석까지 함께 돌린다)
//   ST  극단 상황 : 개체 급증/급감, 한 종족 멸종, 지휘 명령 연타, 설정 화면으로 연속 재시작, 배속/정지
// 실행 : tools\run_selftest.ps1 -Only long  /  -Only stress

// GOLD : 최적화 전후 결과가 같은지 비교하기 위한 체크섬 (장애물 on/off x 3시드 x 1분). 값만 출력한다.
void printGoldenChecksums() {
  boolean saved = worldObstacles;
  String out = "";
  for (int ob = 0; ob < 2; ob++) {
    worldObstacles = ob == 1;
    for (int sd = 0; sd < 3; sd++) {
      World w = new World(700 + sd);
      for (int i = 0; i < 3600; i++) w.step();
      out += " " + (ob == 1 ? "O" : "X") + (700 + sd) + "=" + Long.toHexString(checksum(w));
    }
  }
  worldObstacles = saved;
  println("GOLD" + out);
}

// BAL : 밸런스 측정 (실제 게임과 같은 장애물 월드, 관찰 모드, 8시드 x 10분). 판정 없이 수치만 출력한다.
//   종족별 10분 뒤 개체 수, 최저 개체 수, 멸종 여부, 처치/사망, 출생, 굶어 죽은 수, 전투 승률
void balanceReport() {
  boolean saved = worldObstacles;
  worldObstacles = true;
  int seeds = 8, minutes = 10;
  float[][] endPop = new float[N_SPECIES][seeds];
  int[][] minPop = new int[N_SPECIES][seeds];
  int[] extinctCount = new int[N_SPECIES];
  long[] kills = new long[N_SPECIES], deaths = new long[N_SPECIES], births = new long[N_SPECIES], starved = new long[N_SPECIES];
  int[] firstPlace = new int[N_SPECIES];
  long[] orderSteps = new long[N_SPECIES], planSteps = new long[N_SPECIES], hungrySteps = new long[N_SPECIES];
  long totalSteps = 0;
  for (int k = 0; k < seeds; k++) {
    World w = new World(1001 + k);
    for (int s = 0; s < N_SPECIES; s++) minPop[s][k] = INITIAL_PER_SPECIES;
    for (int st = 1; st <= minutes * 3600; st++) {
      w.step();
      totalSteps++;
      for (int s = 0; s < N_SPECIES; s++) {              // 전략 AI가 명령을 내리고 있는 시간, 전술 계획이 있는 시간, 배고파 명령을 멈춘 시간
        if (w.cmd[s].order != ORD_NONE) orderSteps[s]++;
        if (w.tactics.plan[s] != PLAN_NONE) planSteps[s]++;
        if (w.meanEnergy[s] < 0.5) hungrySteps[s]++;
      }
      if (st % 600 == 0) {
        w.countSpecies();
        for (int s = 0; s < N_SPECIES; s++) minPop[s][k] = min(minPop[s][k], w.pop[s]);
      }
    }
    w.countSpecies();
    int best = 0;
    String line = "  BAL 시드 " + (1001 + k) + " :";
    for (int s = 0; s < N_SPECIES; s++) {
      endPop[s][k] = w.pop[s];
      if (w.pop[s] == 0) extinctCount[s]++;
      if (w.pop[s] > w.pop[best]) best = s;
      kills[s] += w.kills[s];
      deaths[s] += w.deaths[s];
      births[s] += w.eco.births[s];
      starved[s] += w.eco.starved[s];
      line += "  " + w.species[s].name + " " + w.pop[s] + "(최저 " + minPop[s][k] + ")";
    }
    firstPlace[best]++;
    println(line);
  }
  String[] nm = {"RED", "BLUE", "GREEN"};
  for (int s = 0; s < N_SPECIES; s++) {
    float mean = 0, var = 0;
    int lo = 99999, hi = 0;
    for (int k = 0; k < seeds; k++) {
      mean += endPop[s][k];
      lo = min(lo, (int) endPop[s][k]);
      hi = max(hi, (int) endPop[s][k]);
    }
    mean /= seeds;
    for (int k = 0; k < seeds; k++) var += sq(endPop[s][k] - mean);
    float sd = sqrt(var / seeds);
    float wr = kills[s] + deaths[s] > 0 ? kills[s] / (float) (kills[s] + deaths[s]) : 0;
    float starveShare = deaths[s] > 0 ? starved[s] / (float) deaths[s] : 0;          // deaths는 굶어 죽은 것까지 포함한다
    println("[INFO] BAL " + nm[s] + " : 명령 있는 시간 " + round(100.0 * orderSteps[s] / totalSteps) + "%, 전술 계획 있는 시간 " + round(100.0 * planSteps[s] / totalSteps)
      + "%, 평균 에너지 50% 미만(배고파 명령 중지) " + round(100.0 * hungrySteps[s] / totalSteps) + "%");
    println("[INFO] BAL " + nm[s] + " : 10분 뒤 평균 " + round(mean) + " (표준편차 " + round(sd) + ", 범위 " + lo + "~" + hi + ")"
      + "  멸종 " + extinctCount[s] + "/" + seeds + "  1위 " + firstPlace[s] + "회"
      + "  처치 " + kills[s] / seeds + " / 사망 " + deaths[s] / seeds + " (HUD 승률 " + round(wr * 100) + "%)"
      + "  출생 " + births[s] / seeds + "  그중 굶어 죽음 " + starved[s] / seeds + " (사망의 " + round(starveShare * 100) + "%)");
  }
  worldObstacles = saved;
}

// TACEXP : 전략 AI 배고픔 기준 실험 (판정 없음, 수치만). 변형마다 4시드 x 10분, 실제 게임과 같은 장애물 월드.
//   gate = 종족 평균 에너지가 이보다 낮으면 명령 중지, obey = 개체 에너지가 이보다 낮으면 명령 무시
void tacticsExperiment() {
  boolean saved = worldObstacles;
  worldObstacles = true;
  float[][] variants = {{0.45, 0}, {0.4, 0}, {0.4, 0.25}, {0.35, 0.3}, {0.3, 0.3}};
  int seeds = 4, minutes = 10;
  for (float[] v : variants) {
    long steps = 0;
    long[] ord = new long[N_SPECIES], pln = new long[N_SPECIES];
    float[] eSum = new float[N_SPECIES], endPop = new float[N_SPECIES];
    int[] minPop = {99999, 99999, 99999};
    int extinct = 0;
    int[] extinctBy = new int[N_SPECIES];
    String firstExt = "";
    long kills = 0;
    long[] roles = new long[8];
    for (int k = 0; k < seeds; k++) {
      World w = new World(1001 + k);
      boolean[] gone = new boolean[N_SPECIES];
      for (int s = 0; s < N_SPECIES; s++) {
        w.cmd[s].hungerGate = v[0];
        w.cmd[s].obeyMinEnergy = v[1];
      }
      for (int st = 1; st <= minutes * 3600; st++) {
        w.step();
        steps++;
        for (int s = 0; s < N_SPECIES; s++) {
          if (w.cmd[s].order != ORD_NONE) ord[s]++;
          if (w.tactics.plan[s] != PLAN_NONE) pln[s]++;
          eSum[s] += w.meanEnergy[s];
        }
        if (st % 600 == 0) {
          w.countSpecies();
          for (int s = 0; s < N_SPECIES; s++) {
            if (!gone[s] && w.pop[s] == 0) {
              gone[s] = true;
              firstExt += " " + new String[]{"R", "B", "G"}[s] + "@" + (st / 3600) + "분";
            }
            minPop[s] = min(minPop[s], w.pop[s]);
          }
        }
      }
      w.countSpecies();
      for (int s = 0; s < N_SPECIES; s++) {
        endPop[s] += w.pop[s] / (float) seeds;
        if (w.pop[s] == 0) {
          extinct++;
          extinctBy[s]++;
        }
        kills += w.kills[s];
      }
      for (int r = 0; r < 8; r++) roles[r] += w.tactics.roleSteps[r];
    }
    long rsum = 0;
    for (int r = 1; r < 8; r++) rsum += roles[r];
    String line = "[INFO] TACEXP gate " + v[0] + " obey " + v[1] + " :";
    for (int s = 0; s < N_SPECIES; s++) {
      line += "  " + new String[]{"R", "B", "G"}[s] + " 명령 " + round(100.0 * ord[s] / steps) + "% 계획 " + round(100.0 * pln[s] / steps)
        + "% 에너지 " + round(100 * eSum[s] / steps) + "% 10분 " + round(endPop[s]) + " 최저 " + minPop[s];
    }
    line += "  | 멸종 " + extinct + "/" + (seeds * N_SPECIES) + " (R" + extinctBy[0] + " B" + extinctBy[1] + " G" + extinctBy[2] + ";" + firstExt + ") 처치 " + kills / seeds;
    line += "  | 역할 분대x초 주력 " + roles[ROLE_MAIN] / 60 / seeds + " 돌파 " + roles[ROLE_BREACH] / 60 / seeds + " 측면 " + roles[ROLE_FLANK] / 60 / seeds
      + " 포위 " + roles[ROLE_ENCIRCLE] / 60 / seeds + " 후퇴 " + roles[ROLE_RETREAT] / 60 / seeds + " 재집결 " + roles[ROLE_REGROUP] / 60 / seeds
      + " 방어 " + roles[ROLE_DEFEND] / 60 / seeds;
    println(line);
  }
  worldObstacles = saved;
}

// WAR : 전쟁 모드 결과 측정 (판정 없음). 모드마다 6시드, 관찰 모드(모두 AI), 장애물 월드, 최대 15분.
//   누가 이겼는지, 몇 분 걸렸는지, 전략 AI가 명령을 내린 시간과 전술 역할(측면·포위·돌파·후퇴·재집결)이 실제로 쓰였는지
void warReport() {
  boolean saved = worldObstacles;
  worldObstacles = true;
  int[] modes = {MODE_COMMAND, MODE_SURVIVAL, MODE_TIMED, MODE_CONQUEST};
  int seeds = 6, maxMin = 15;
  String[] nm = {"RED", "BLUE", "GREEN"};
  for (int md : modes) {
    int[] wins = new int[N_SPECIES];
    int undecided = 0, draws = 0;
    float timeSum = 0;
    long steps = 0;
    long[] ord = new long[N_SPECIES];
    long[] roles = new long[8];
    for (int k = 0; k < seeds; k++) {
      World w = new World(2001 + k);
      GameMode g = new GameMode();
      g.setMode(md, w);
      int st = 0;
      while (!g.over && st < maxMin * 3600) {
        w.step();
        st++;
        steps++;
        for (int s = 0; s < N_SPECIES; s++) if (w.cmd[s].order != ORD_NONE) ord[s]++;
        if (st % 60 == 0) g.update(w, -1);
      }
      w.countSpecies();
      for (int r = 0; r < 8; r++) roles[r] += w.tactics.roleSteps[r];
      String res;
      if (!g.over) {
        undecided++;
        res = "15분 미결";
      } else if (g.winner >= 0) {
        wins[g.winner]++;
        timeSum += st / 3600.0;
        res = nm[g.winner] + " 승 (" + nf(st / 3600.0, 1, 1) + "분)";
      } else {
        draws++;
        timeSum += st / 3600.0;
        res = "무승부 (" + nf(st / 3600.0, 1, 1) + "분)";
      }
      println("  WAR " + modeName(md) + " 시드 " + (2001 + k) + " : " + res + "  끝 개체 " + w.pop[0] + "/" + w.pop[1] + "/" + w.pop[2]);
    }
    int decided = seeds - undecided;
    println("[INFO] WAR " + modeName(md) + " : 승리 RED " + wins[0] + " / BLUE " + wins[1] + " / GREEN " + wins[2] + ", 무승부 " + draws + ", 15분 미결 " + undecided
      + (decided > 0 ? ", 평균 " + nf(timeSum / decided, 1, 1) + "분" : "")
      + "  | 명령 시간 R " + round(100.0 * ord[0] / steps) + "% B " + round(100.0 * ord[1] / steps) + "% G " + round(100.0 * ord[2] / steps) + "%"
      + "  | 역할 분대x초 돌파 " + roles[ROLE_BREACH] / 60 + " 측면 " + roles[ROLE_FLANK] / 60 + " 포위 " + roles[ROLE_ENCIRCLE] / 60
      + " 후퇴 " + roles[ROLE_RETREAT] / 60 + " 재집결 " + roles[ROLE_REGROUP] / 60 + " 방어 " + roles[ROLE_DEFEND] / 60);
  }
  worldObstacles = saved;
}

// 한 시점의 불변식 위반 수 (T22e와 같은 기준 + 분대 소속 범위)
int invariantViolations(World w) {
  int bad = 0;
  for (int i = 0; i < w.count; i++) {
    Agent a = w.pool[i];
    boolean good = !Float.isNaN(a.x) && !Float.isNaN(a.y) && !Float.isNaN(a.vx) && !Float.isNaN(a.vy)
      && a.x >= 0 && a.x < WORLD_W && a.y >= 0 && a.y < WORLD_H
      && a.energy >= 0 && a.energy <= a.maxEnergy + 0.001 && a.hp > 0 && a.hp <= a.maxHp + 0.001 && a.alive
      && a.species >= 0 && a.species < N_SPECIES;
    for (int g2 = 0; g2 < NGENE && good; g2++) if (a.gene[g2] < 0 || a.gene[g2] > 1) good = false;
    if (!good) bad++;
  }
  for (int i = w.count; i < MAX_AGENTS; i++) if (w.pool[i].alive) bad++;
  if (w.count < 0 || w.count > MAX_AGENTS || w.eco.food.count > MAX_FOOD) bad++;
  if (w.eco.generated + w.eco.corpses != w.eco.consumed + w.eco.food.count) bad++;
  return bad;
}

long usedHeapMB() {
  Runtime rt = Runtime.getRuntime();
  for (int i = 0; i < 3; i++) System.gc();
  return (rt.totalMemory() - rt.freeMemory()) / (1024 * 1024);
}

// LR : 30분(시뮬레이션 시간) 장시간 실행. 화면 효과와 전장 분석도 1초마다 돌려 풀/버퍼가 새지 않는지 본다.
boolean testLongRun() {
  boolean saved = worldObstacles;
  worldObstacles = true;                              // 실제 실행과 같은 장애물 월드
  boolean pass = true;
  try {
    World w = new World(910);
    Effects f = new Effects();
    WarView v = new WarView();
    GameMode g = new GameMode();
    g.setMode(MODE_FREE, w);
    int bad = 0, extinct = -1;
    long mem0 = -1, memEnd = 0;
    float ms0 = 0, msEnd = 0;
    String trace = "";
    int minutes = 30;
    for (int m = 1; m <= minutes; m++) {
      long t0 = System.nanoTime();
      for (int st = 0; st < 3600; st++) {
        w.step();
        if (st % 60 == 0) {
          f.update(w, 1 / 60.0);
          v.update(w);
          g.update(w, -1);
        }
        if (st % 600 == 0) bad += invariantViolations(w);
      }
      float msPerStep = (System.nanoTime() - t0) / 1e6 / 3600;
      w.countSpecies();
      if (m == 2) {                                   // JIT가 자리 잡은 뒤를 기준으로
        mem0 = usedHeapMB();
        ms0 = msPerStep;
      }
      if (m == minutes) {
        memEnd = usedHeapMB();
        msEnd = msPerStep;
      }
      if (extinct < 0) for (int s = 0; s < N_SPECIES; s++) if (w.pop[s] == 0) extinct = m;
      if (m % 5 == 0) {
        trace += " [" + m + "분 " + w.pop[0] + "/" + w.pop[1] + "/" + w.pop[2] + " " + nf(msPerStep, 1, 2) + "ms]";
        println("  LR " + m + "분 : 개체 " + w.pop[0] + "/" + w.pop[1] + "/" + w.pop[2] + "  스텝 " + nf(msPerStep, 1, 2) + "ms  먹이 " + w.eco.food.count);
      }
    }
    long growth = memEnd - mem0;
    boolean ok = bad == 0 && growth < 64;
    report("LR1 30분 장시간 실행", ok, "불변식 위반 " + bad + ", 힙 " + mem0 + "MB -> " + memEnd + "MB (증가 " + growth + "MB, 기준 64MB 미만)"
      + ", 스텝 " + nf(ms0, 1, 2) + "ms -> " + nf(msEnd, 1, 2) + "ms" + (extinct > 0 ? ", 첫 멸종 " + extinct + "분" : ", 멸종 없음") + trace);
    pass &= ok;
  } catch (Exception e) {
    report("LR1 30분 장시간 실행", false, "예외 " + e);
    e.printStackTrace();
    pass = false;
  }
  worldObstacles = saved;
  return pass;
}

// ST : 극단 상황
boolean testStress() {
  boolean saved = worldObstacles;
  worldObstacles = true;
  boolean pass = true;

  // ST1 급증 -> 급감 -> 한 종족 멸종 -> 회복
  try {
    World w = new World(920);
    Effects f = new Effects();
    int bad = 0;
    for (int s = 0; s < N_SPECIES; s++) w.setPopulation(s, 1300);       // 3900마리
    w.countSpecies();
    int peak = w.count;
    for (int st = 0; st < 1800; st++) {
      w.step();
      if (st % 30 == 0) f.update(w, 0.5);
      if (st % 300 == 0) bad += invariantViolations(w);
    }
    for (int s = 0; s < N_SPECIES; s++) w.setPopulation(s, 5);          // 15마리
    for (int st = 0; st < 1800; st++) {
      w.step();
      if (st % 300 == 0) bad += invariantViolations(w);
    }
    w.setPopulation(1, 0);                                              // BLUE 멸종
    for (int st = 0; st < 1800; st++) {
      w.step();
      if (st % 300 == 0) bad += invariantViolations(w);
    }
    w.setPopulation(1, 200);                                            // 다시 투입
    for (int st = 0; st < 1800; st++) w.step();
    bad += invariantViolations(w);
    boolean ok = bad == 0 && peak <= MAX_AGENTS && f.np <= f.MAXP;
    report("ST1 급증/급감/멸종/재투입", ok, "최대 " + peak + "마리, 불변식 위반 " + bad + ", 파티클 " + f.np + "/" + f.MAXP);
    pass &= ok;
  } catch (Exception e) {
    report("ST1 급증/급감/멸종/재투입", false, "예외 " + e);
    e.printStackTrace();
    pass = false;
  }

  // ST2 지휘 명령 연타와 지휘 종족 전환 (매 초 명령을 바꾼다)
  try {
    World w = new World(921);
    int bad = 0;
    for (int sec = 0; sec < 120; sec++) {
      int p = sec % 4 - 1;                                              // -1(관찰), 0, 1, 2
      w.setPlayer(p);
      if (p >= 0) {
        Commander c = w.cmd[p];
        int k = sec % 5;
        if (k == 0) c.moveTo(w.rng.nextFloat() * WORLD_W, w.rng.nextFloat() * WORLD_H);
        else if (k == 1) c.defendAt(-500, 99999);                       // 화면 밖 좌표
        else if (k == 2) c.attack(w);
        else if (k == 3) c.retreat();
        c.formSet = nextFormSetting(c.formSet);
      }
      for (int st = 0; st < 60; st++) w.step();
      bad += invariantViolations(w);
    }
    w.setPlayer(-1);
    report("ST2 명령 연타/지휘 전환", bad == 0, "2분 동안 매초 명령·진형·지휘 종족 변경, 불변식 위반 " + bad);
    pass &= bad == 0;
  } catch (Exception e) {
    report("ST2 명령 연타/지휘 전환", false, "예외 " + e);
    e.printStackTrace();
    pass = false;
  }

  // ST3 설정 화면으로 연속 재시작 (극단 개체 수, 먹이, 장애물, 모든 모드)
  try {
    int[][] pops = {{0, 0, 0}, {1200, 1200, 1200}, {0, 600, 0}, {50, 50, 50}, {1200, 0, 1}, {400, 400, 400}};
    boolean ok = true;
    String why = "";
    int refused = 0;
    for (int i = 0; i < 24; i++) {
      int[] pp = pops[i % pops.length];
      for (int s = 0; s < N_SPECIES; s++) menu.pop[s] = pp[s];
      menu.modeIdx = i % N_MODES;
      menu.ctrl = i % 4 - 1;
      menu.food = i % 2 == 0 ? menu.FOOD_MIN : menu.FOOD_MAX;
      menu.obstacles = i % 3 != 0;
      menu.open = true;
      if (menu.problem() != null) {                     // 시작하자마자 끝날 설정은 거부되어야 한다 (설정 화면이 그대로 열려 있음)
        long before = world.stepCount;
        menu.start();
        if (!menu.open || world.stepCount != before) {
          ok = false;
          why += " [#" + i + " 거부되지 않음: " + menu.problem() + "]";
        }
        refused++;
        menu.open = false;
        continue;
      }
      menu.start();
      world.countSpecies();
      boolean popOk = world.pop[0] == pp[0] && world.pop[1] == pp[1] && world.pop[2] == pp[2];
      boolean setOk = gm.mode == menu.mode() && player == menu.ctrl && world.eco.foodRate == menu.food
        && (world.nObs > 0) == menu.obstacles && !menu.open;
      for (int st = 0; st < 300; st++) world.step();
      gm.update(world, player);
      int bad = invariantViolations(world);
      if (!popOk || !setOk || bad > 0) {
        ok = false;
        why += " [#" + i + " 개체 " + popOk + " 설정 " + setOk + " 위반 " + bad + "]";
      }
    }
    report("ST3 설정 화면 연속 재시작", ok, "24회 (0마리/최대 3600마리/모든 모드/지휘 종족/먹이 최소·최대/장애물 on·off), 시작 불가 설정 거부 " + refused + "회" + why);
    pass &= ok;
  } catch (Exception e) {
    report("ST3 설정 화면 연속 재시작", false, "예외 " + e);
    e.printStackTrace();
    pass = false;
  }
  // 전역 상태를 기본으로 되돌린다
  menu = new SetupMenu();
  player = -1;
  worldObstacles = saved;
  world.eco.foodRate = FOOD_RATE;
  for (int s = 0; s < N_SPECIES; s++) world.startPop[s] = INITIAL_PER_SPECIES;
  restart(world.seed);
  gm.setMode(MODE_FREE, world);

  // ST4 배속과 정지 : 같은 시뮬레이션 시간이면 배속과 상관없이 같은 결과
  try {
    World a = new World(930), b = new World(930);
    float[] scales = {0.25, 0.5, 1, 2, 4};
    for (int k = 0; k < 600; k++) a.update(1 / 60.0, 1);
    int guard = 0;
    while (b.stepCount < a.stepCount && guard < 100000) {
      float sc = scales[guard % scales.length];
      long left = a.stepCount - b.stepCount;
      float dt = min(1 / 60.0, left / (60.0 * sc) - 1e-6);
      if (dt <= 0) dt = 1e-4;
      b.update(dt, sc);
      if (guard % 7 == 0) b.update(0, sc);                              // 정지와 같은 0 간격
      guard++;
    }
    while (b.stepCount < a.stepCount) b.step();
    while (a.stepCount < b.stepCount) a.step();                         // 남은 누적 시간으로 b가 한 스텝 앞설 수 있다
    boolean ok = b.stepCount == a.stepCount && checksum(a) == checksum(b);
    report("ST4 배속/정지 재현성", ok, "배속 0.25~4 섞어 " + a.stepCount + "스텝 -> 체크섬 " + (checksum(a) == checksum(b) ? "일치" : "불일치"));
    pass &= ok;
  } catch (Exception e) {
    report("ST4 배속/정지 재현성", false, "예외 " + e);
    pass = false;
  }

  // ST5 재시작 재현성 : 한참 싸운 월드를 같은 시드로 재시작하면 처음 켠 것과 똑같이 진행해야 한다 (R 키, 설정 화면)
  try {
    // (원본 코드는 이 20쌍 중 3쌍이 불일치했다 : 재시작해도 이전 전장의 병력 지도가 남아 있었다)
    worldObstacles = true;
    int bad = 0;
    String which = "";
    for (int k = 0; k < 20; k++) {
      long seed = 940 + k;
      World fresh = new World(seed);
      for (int i = 0; i < 1800; i++) fresh.step();
      World used = new World(2000 + k);
      used.setPlayer(k % 3);
      used.cmd[k % 3].attack(used);                                     // 플레이어 명령 흔적도 남긴다
      for (int i = 0; i < 3600; i++) used.step();
      used.setPlayer(-1);
      used.reset(seed);
      for (int i = 0; i < 1800; i++) used.step();
      if (checksum(fresh) != checksum(used)) {
        bad++;
        which += " " + seed;
      }
    }
    boolean ok = bad == 0;
    report("ST5 재시작 재현성", ok, "1분 전투 후 같은 시드로 재시작 20쌍 -> 30초 뒤 체크섬 불일치 " + bad + "/20" + which);
    pass &= ok;
  } catch (Exception e) {
    report("ST5 재시작 재현성", false, "예외 " + e);
    pass = false;
  }
  worldObstacles = saved;
  return pass;
}
