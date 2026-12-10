// 관찰·분석 도구 (화면 전용 - 시뮬레이션을 읽기만 하고 바꾸지 않는다. 시드 결과에 영향 없음)
//
//   개체 선택 (클릭)  : 관찰 모드에서 좌클릭(지휘 중이면 Shift+좌클릭)으로 개체를 고르면 왼쪽에 정보 패널.
//                       상태, 체력, 에너지, 나이, 세대, 처치/섭취/자식, 유전자 7개, 소속 분대(역할·진형·교전), 종족 명령.
//                       고른 개체에 고리와 분대 목표선을 그린다. 빈 곳 클릭(관찰 모드) 또는 ESC로 해제.
//   결정 로그 (L)     : 전략(종족 명령), 전술(계획), 분대 역할이 바뀐 순간을 화면 아래에 최근 순으로 보여준다.
//                       시뮬레이션 코드에 기록 장치를 넣지 않고, 매 프레임 이전 값과 비교해 바뀐 것을 찾는다.
//   통계 내보내기 (X) : exports 폴더에 CSV 3개 (초별 추이, 종족별 요약, 결정 로그). 엑셀에서 바로 열린다 (UTF-8 BOM).

final int DL_ORDER = 0, DL_PLAN = 1, DL_ROLE = 2;
final int DL_CAP = 200;

class DecisionLog {
  boolean visible = false;
  // 원형 버퍼 (할당 없음)
  float[] t = new float[DL_CAP];
  int[] kind = new int[DL_CAP], sp = new int[DL_CAP], sq = new int[DL_CAP], from = new int[DL_CAP], to = new int[DL_CAP], extra = new int[DL_CAP];
  int head, n;
  long total;                                        // 지금까지 기록한 수 (버퍼에서 밀려난 것 포함)
  // 이전 값
  int[] lastOrder = new int[N_SPECIES], lastPlan = new int[N_SPECIES], lastTarget = new int[N_SPECIES];
  int[] lastRole = new int[MAX_SQUADS];
  boolean primed;

  void reset() {
    head = 0;
    n = 0;
    total = 0;
    primed = false;
  }

  void add(float time, int k, int s, int q, int a, int b, int e) {
    t[head] = time;
    kind[head] = k;
    sp[head] = s;
    sq[head] = q;
    from[head] = a;
    to[head] = b;
    extra[head] = e;
    head = (head + 1) % DL_CAP;
    n = min(n + 1, DL_CAP);
    total++;
  }

  // i번째로 최근 기록의 버퍼 위치 (0 = 가장 최근)
  int recent(int i) {
    return (head - 1 - i + DL_CAP * 2) % DL_CAP;
  }

  // 지난 호출 이후 바뀐 결정을 기록한다. 프레임마다 (또는 원하는 만큼 자주) 호출.
  void observe(World w) {
    float time = w.stepCount * DT;
    if (!primed) {                                   // 처음에는 현재 값을 기준으로만 잡는다
      for (int s = 0; s < N_SPECIES; s++) {
        lastOrder[s] = w.cmd[s].order;
        lastPlan[s] = w.tactics.plan[s];
        lastTarget[s] = w.cmd[s].targetSp;
      }
      for (int i = 0; i < MAX_SQUADS; i++) lastRole[i] = w.squads.sq[i].active ? w.squads.sq[i].role : ROLE_NONE;
      primed = true;
      return;
    }
    for (int s = 0; s < N_SPECIES; s++) {
      Commander c = w.cmd[s];
      if (c.order != lastOrder[s] || (c.order == ORD_ATTACK && c.targetSp != lastTarget[s])) {
        add(time, DL_ORDER, s, -1, lastOrder[s], c.order, c.targetSp);
        lastOrder[s] = c.order;
        lastTarget[s] = c.targetSp;
      }
      int p = w.tactics.plan[s];
      if (p != lastPlan[s]) {
        add(time, DL_PLAN, s, -1, lastPlan[s], p, -1);
        lastPlan[s] = p;
      }
    }
    for (int i = 0; i < MAX_SQUADS; i++) {
      Squad q = w.squads.sq[i];
      int r = q.active ? q.role : ROLE_NONE;
      if (r != lastRole[i]) {
        // 계획이 바뀌며 모든 분대가 함께 바뀌는 것은 계획 기록으로 충분하다. 분대 하나만의 판단(후퇴/재집결)과
        // 측면·포위 분대가 공격으로 넘어가는 것 등 '분대가 스스로 바꾼' 역할만 따로 남긴다.
        // (계획이 끝나 역할이 없어지는 것은 전술 기록에 이미 나온다)
        if (r == ROLE_RETREAT || r == ROLE_REGROUP || (r != ROLE_NONE && (lastRole[i] == ROLE_RETREAT || lastRole[i] == ROLE_REGROUP))) {
          add(time, DL_ROLE, q.species, i - q.species * SQUAD_STRIDE, lastRole[i], r, -1);
        }
        lastRole[i] = r;
      }
    }
  }

  String orderLabel(int o) {
    String[] names = {"자율", "이동", "방어", "공격", "후퇴"};
    return o >= 0 && o < names.length ? names[o] : "-";
  }

  String describe(World w, int b) {
    String who = w.species[sp[b]].name;
    if (kind[b] == DL_ORDER) {
      String s = who + " 전략: " + orderLabel(from[b]) + " → " + orderLabel(to[b]);
      if (to[b] == ORD_ATTACK && extra[b] >= 0) s += " (대상 " + w.species[extra[b]].name + ")";
      return s;
    }
    if (kind[b] == DL_PLAN) return who + " 전술: " + planName(from[b]) + " → " + planName(to[b]);
    return who + " 분대 " + (sq[b] + 1) + ": " + roleName(from[b]) + " → " + roleName(to[b]);
  }

  String kindName(int k) {
    String[] names = {"전략", "전술", "분대"};
    return names[k];
  }
}

// ---------- 개체 선택 ----------

class Inspector {
  int selId = -1;                                    // 고른 개체의 고유 번호 (풀 자리는 바뀌므로 번호로 찾는다)
  int lostAtFrame = -1;                              // 사망을 알아챈 프레임 (잠시 '사망' 표시 후 해제)
  PGraphics buf;
  int lastFrame = -100;
  final int PW = 300, PH = 330;
  final float PX = 8, PY = 140;
  String[] stateKo = {"군집", "공격", "도주", "지원", "후퇴", "재집결"};

  // 화면 좌표 근처(반경 18px)에서 가장 가까운 개체를 고른다. 없으면 -1.
  int pick(World w, Camera cam, float sx, float sy) {
    float wx = cam.toWorldX(sx), wy = cam.toWorldY(sy);
    float r = 18 / cam.zoom, best = r * r;
    int id = -1;
    for (int i = 0; i < w.count; i++) {
      Agent a = w.pool[i];
      float dx = a.x - wx, dy = a.y - wy, d2 = dx * dx + dy * dy;
      if (d2 < best) {
        best = d2;
        id = a.id;
      }
    }
    return id;
  }

  boolean hitsPanel(float mx, float my) {
    return selId >= 0 && mx >= PX && mx <= PX + PW && my >= PY && my <= PY + PH;
  }

  void select(int id) {
    selId = id;
    lostAtFrame = -1;
    lastFrame = -100;
  }

  Agent find(World w) {
    if (selId < 0) return null;
    for (int i = 0; i < w.count; i++) if (w.pool[i].id == selId) return w.pool[i];
    return null;
  }

  // 월드 위 표시 : 고른 개체의 고리, 분대 목표선 (화면 좌표로 그린다)
  void drawMarker(World w, Camera cam) {
    if (selId < 0) return;
    Agent a = find(w);
    if (a == null) return;
    float sx = cam.toScreenX(a.x), sy = cam.toScreenY(a.y);
    float r = max(14, w.species[a.species].size * cam.zoom * 1.6);
    noFill();
    Squad q = a.squad >= 0 ? w.squads.sq[a.squad] : null;
    if (q != null && q.active && q.species == a.species && q.order >= 0) {
      stroke(255, 225, 140);
      strokeWeight(1);
      line(sx, sy, cam.toScreenX(q.tx), cam.toScreenY(q.ty));
      ellipse(cam.toScreenX(q.tx), cam.toScreenY(q.ty), 10, 10);
    }
    stroke(255);
    strokeWeight(2);
    ellipse(sx, sy, r * 2, r * 2);
    stroke(w.species[a.species].col);
    ellipse(sx, sy, r * 2 + 6, r * 2 + 6);
    strokeWeight(1);
  }

  // 정보 패널 (글자가 많아 5Hz로 버퍼에 그리고 매 프레임은 복사만)
  void drawPanel(World w) {
    if (selId < 0) return;
    Agent a = find(w);
    if (a == null) {
      if (lostAtFrame < 0) {
        lostAtFrame = frameCount;
        lastFrame = -100;
      } else if (frameCount - lostAtFrame > 180) {   // 3초 뒤 선택 해제
        selId = -1;
        return;
      }
    }
    if (buf == null) buf = createGraphics(PW, PH);
    if (frameCount - lastFrame >= 12) {
      lastFrame = frameCount;
      PGraphics saved = g;
      g = buf;
      buf.beginDraw();
      try {
        buf.clear();
        buf.textFont(uiFont);
        drawContent(w, a);
      } finally {
        buf.endDraw();
        g = saved;
      }
    }
    image(buf, PX, PY);
  }

  void bar(float x, float y, float w, float f, int col) {
    noStroke();
    fill(40, 44, 52);
    rect(x, y, w, 8, 2);
    fill(col);
    rect(x, y, w * constrain(f, 0, 1), 8, 2);
  }

  void drawContent(World w, Agent a) {
    noStroke();
    fill(6, 8, 14, 235);
    rect(0, 0, PW, PH, 8);
    textAlign(LEFT, TOP);
    if (a == null) {
      fill(255, 140, 120);
      textSize(15);
      text("선택한 개체가 사망했습니다", 14, 14);
      return;
    }
    Species sp = w.species[a.species];
    fill(sp.col);
    rect(14, 16, 12, 12);
    fill(255);
    textSize(15);
    text(sp.name + "  #" + a.id + "   " + a.gen + "세대", 34, 12);
    fill(255, 225, 140);
    textSize(13);
    text("상태 " + stateKo[constrain(a.state, 0, 5)] + (a.hurtTimer > 0 ? "  (피격)" : ""), 14, 36);

    float y = 60;
    fill(200);
    textSize(12);
    text("체력 " + round(a.hp) + " / " + round(a.maxHp), 14, y);
    bar(150, y + 4, 136, a.hp / a.maxHp, color(90, 220, 110));
    y += 18;
    text("에너지 " + round(a.energy) + " / " + round(a.maxEnergy), 14, y);
    bar(150, y + 4, 136, a.energy / a.maxEnergy, color(240, 200, 80));
    y += 20;
    text("나이 " + round(a.age) + "초   처치 " + a.kills + "   먹이 " + a.eaten + "   자식 " + a.offspring, 14, y);
    y += 24;

    fill(255);
    textSize(13);
    text("유전자 (0.5 = 종족 기본)", 14, y);
    y += 20;
    textSize(11);
    for (int g2 = 0; g2 < NGENE; g2++) {
      fill(200);
      text(hud.geneNames[g2], 14, y - 2);
      noStroke();
      fill(40, 44, 52);
      rect(70, y, 180, 8, 2);
      fill(hud.geneCols[g2]);
      rect(70, y, 180 * a.gene[g2], 8, 2);
      fill(120);
      rect(70 + 90, y - 2, 1, 12);                   // 0.5 기준선
      fill(200);
      text(nf(a.gene[g2], 1, 2), 256, y - 2);
      y += 16;
    }
    y += 6;

    fill(255);
    textSize(13);
    Squad q = a.squad >= 0 ? w.squads.sq[a.squad] : null;
    if (q != null && q.active && q.species == a.species) {
      text("분대 " + (a.squad - a.species * SQUAD_STRIDE + 1) + "  (" + q.n + "마리)", 14, y);
      y += 18;
      fill(200);
      textSize(12);
      text("역할 " + roleName(q.order >= 0 ? q.role : ROLE_NONE) + "   진형 " + formName(q.form) + "   교전 " + round(q.engaged * 100) + "%", 14, y);
    } else {
      text("분대 없음", 14, y);
    }
    y += 22;
    Commander c = w.cmd[a.species];
    fill(200);
    textSize(12);
    text("종족 명령 " + hud.orderName(c.order) + "   전술 " + planName(w.tactics.plan[a.species])
      + (c.isPlayer ? "   (지휘 중)" : "   (AI)"), 14, y);
  }
}

// ---------- 결정 로그 패널 ----------

class LogPanel {
  PGraphics buf;
  int lastFrame = -100;
  final int LINES = 9;

  void draw(World w, DecisionLog log) {
    if (!log.visible) return;
    int pw = max(320, (int) (width - graphsRightWidth() - 260 - 16));
    int ph = 26 + LINES * 17;
    float px = 256, py = height - 44 - ph - 4;
    if (buf == null || buf.width != pw) buf = createGraphics(pw, ph);
    if (frameCount - lastFrame >= 12) {
      lastFrame = frameCount;
      PGraphics saved = g;
      g = buf;
      buf.beginDraw();
      try {
        buf.clear();
        buf.textFont(uiFont);
        noStroke();
        fill(6, 8, 14, 235);
        rect(0, 0, pw, ph, 8);
        fill(255);
        textSize(13);
        textAlign(LEFT, TOP);
        text("결정 로그 (L)   최근 " + min(log.n, LINES) + " / 전체 " + log.total, 10, 6);
        textSize(12);
        for (int i = 0; i < min(log.n, LINES); i++) {
          int b = log.recent(i);
          float y = 26 + i * 17;
          fill(150);
          text(nf(log.t[b], 1, 1) + "s", 10, y);
          fill(w.species[log.sp[b]].col);
          text(log.kindName(log.kind[b]), 64, y);
          fill(230);
          text(log.describe(w, b), 104, y);
        }
        if (log.n == 0) {
          fill(150);
          text("아직 바뀐 결정이 없습니다", 10, 28);
        }
      } finally {
        buf.endDraw();
        g = saved;
      }
    }
    image(buf, px, py);
  }
}

// 오른쪽 그래프 패널이 차지하는 폭 (그래프를 숨기면 0)
float graphsRightWidth() {
  return hud.visible && hud.graphs ? hud.PANEL_W + 14 : 0;
}

// ---------- 통계 내보내기 ----------

String toastText = "";
int toastFrame = -1000;

void toast(String s) {
  toastText = s;
  toastFrame = frameCount;
}

void drawToast() {
  if (frameCount - toastFrame > 240 || toastText.length() == 0) return;
  textSize(14);
  textAlign(CENTER, TOP);
  float tw = textWidth(toastText) + 24;
  noStroke();
  fill(0, 180);
  rect(width / 2 - tw / 2, 132, tw, 26, 6);
  fill(160, 255, 170);
  text(toastText, width / 2, 136);
}

// CSV 3개를 dir에 쓰고 파일 이름 접두어를 돌려준다
String exportStats(World w, GameMode gmode, DecisionLog log, String dir) {
  String stamp = nf(year(), 4) + nf(month(), 2) + nf(day(), 2) + "_" + nf(hour(), 2) + nf(minute(), 2) + nf(second(), 2);
  String base = "swarm_" + w.seed + "_" + stamp;
  float now = w.stepCount * DT;

  // 1) 초별 추이 (최근 4분)
  PrintWriter p = createWriter(dir + "/" + base + "_timeseries.csv");
  p.print('﻿');
  p.println("시간(초),RED 개체,BLUE 개체,GREEN 개체,먹이 생성(개/초),먹이 소비(개/초)");
  Stats st = w.stats;
  for (int i = 0; i < st.len; i++) {
    float t = (int) (w.stepCount / 60) - (st.len - 1 - i);
    p.println((int) t + "," + (int) st.pop[0][i] + "," + (int) st.pop[1][i] + "," + (int) st.pop[2][i]
      + "," + (int) st.foodGen[i] + "," + (int) st.foodCon[i]);
  }
  p.flush();
  p.close();

  // 2) 종족별 요약 (세대·에너지·유전자 평균은 마지막 스텝 시작 때 계산된 값. 여기서 다시 계산하지 않는다 = 읽기만)
  p = createWriter(dir + "/" + base + "_summary.csv");
  p.print('﻿');
  p.println("항목,RED,BLUE,GREEN");
  p.println("시드," + w.seed + "," + w.seed + "," + w.seed);
  p.println("모드," + gmode.name() + "," + gmode.name() + "," + gmode.name());
  String nowS = str(round(now * 10) / 10.0);
  p.println("경과 시간(초)," + nowS + "," + nowS + "," + nowS);
  p.println(row("현재 개체", w.pop));
  p.println(row("투입 개체(시작+추가)", w.introduced));
  p.println(row("출생", w.eco.births));
  p.println(row("사망(전체)", w.deaths));
  p.println(row("처치", w.kills));
  p.println(row("굶어 죽음", w.eco.starved));
  String sv = "생존율", wr = "전투 승률", ag = "평균 세대", mg = "최고 세대", me = "평균 에너지";
  for (int s = 0; s < N_SPECIES; s++) {
    sv += "," + nf(w.stats.survival(w, s), 1, 3);
    wr += "," + nf(w.stats.winRate(w, s), 1, 3);
    ag += "," + nf(w.avgGen[s], 1, 2);
    mg += "," + w.maxGen[s];
    me += "," + nf(w.meanEnergy[s], 1, 3);
  }
  p.println(sv);
  p.println(wr);
  p.println(ag);
  p.println(mg);
  p.println(me);
  for (int g2 = 0; g2 < NGENE; g2++) {
    String r = "유전자 평균 " + hud.geneNames[g2];
    for (int s = 0; s < N_SPECIES; s++) r += "," + nf(w.geneMean[s][g2], 1, 3);
    p.println(r);
  }
  p.flush();
  p.close();

  // 3) 결정 로그 (오래된 것부터)
  p = createWriter(dir + "/" + base + "_decisions.csv");
  p.print('﻿');
  p.println("시간(초),종족,종류,분대,이전,이후,내용");
  for (int i = log.n - 1; i >= 0; i--) {
    int b = log.recent(i);
    String fromS, toS;
    if (log.kind[b] == DL_ORDER) {
      fromS = log.orderLabel(log.from[b]);
      toS = log.orderLabel(log.to[b]);
    } else if (log.kind[b] == DL_PLAN) {
      fromS = planName(log.from[b]);
      toS = planName(log.to[b]);
    } else {
      fromS = roleName(log.from[b]);
      toS = roleName(log.to[b]);
    }
    p.println(nf(log.t[b], 1, 1) + "," + w.species[log.sp[b]].name + "," + log.kindName(log.kind[b]) + ","
      + (log.sq[b] >= 0 ? str(log.sq[b] + 1) : "") + "," + fromS + "," + toS + ",\"" + log.describe(w, b) + "\"");
  }
  p.flush();
  p.close();
  return base;
}

String row(String name, int[] v) {
  String r = name;
  for (int s = 0; s < N_SPECIES; s++) r += "," + v[s];
  return r;
}
