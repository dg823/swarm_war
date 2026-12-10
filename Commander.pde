// 지휘관. 종족마다 하나이며, 플레이어가 고른 종족은 입력으로, 나머지는 자체 AI로 명령을 정한다.
//
// 명령은 개체를 직접 움직이지 않고 '조향력의 한 항'으로만 들어간다. 그래서
//   - 개체는 군집(Boids), 전투 판단, 채집을 그대로 유지하면서 명령 위치를 목표로 삼는다.
//   - 복종도 = 군집 성향 x (0.5 + 0.5 x 에너지 비율) : 배고프거나 군집 성향이 낮은 개체는 덜 따른다 (무조건 복종 아님).
//   - 전투 중(공격/도주/후퇴/지원)인 개체는 이동 명령보다 전투 판단을 우선한다.
//
//   MOVE    좌클릭 : 위치로 이동 (도착하면 속도를 줄인다)
//   DEFEND  우클릭 : 위치를 중심으로 방어. 구역 안의 적에게는 더 공격적이고, 이탈 한계(반경 x 1.5) 밖으로는 추격하지 않는다
//   ATTACK  Q      : 공격 명령. 목표(마지막 이동 지점 또는 가장 큰 적 무리)로 전진하며 훨씬 공격적이 된다
//   RETREAT E      : 후퇴 명령. 집결지로 물러나며 교전을 피한다

class Commander {
  int species;
  boolean isPlayer;
  int order = ORD_NONE;
  float tx, ty;                     // 명령 목표
  float radius = 220;               // 방어 반경
  float rallyX, rallyY;             // 집결지 (후퇴 목적지)
  int aiTimer;
  int formSet = FM_AUTO;            // 진형 설정 (V0.6). AUTO면 명령에 따라 정한다 (Z로 순환)
  float lastEff;                    // 전략 판단에 쓴 유효 전력비 (전술 AI가 포위/측면을 고를 때 쓴다)
  int targetSp = -1;                // 공격 대상 종족
  final float[] ATTACK_THR = {0.9, 2.2, 99};   // RED는 공세적, BLUE는 압도적일 때만(수호자), GREEN은 싸우지 않는다
  float hungerGate = AI_HUNGER_GATE;        // 종족 평균 에너지가 이보다 낮으면 전략 AI가 명령을 멈추고 먹이부터 (자율)
  float obeyMinEnergy = AI_OBEY_MIN_ENERGY; // 개체 에너지가 이보다 낮으면 그 개체는 명령 대신 먹이를 찾는다 (0이면 끔)

  // 무리 찾기용 거친 격자 (할당 없이 재사용)
  final int CC = 200;
  int ccols = ceil(WORLD_W / 200.0), crows = ceil(WORLD_H / 200.0);
  int[] ccnt = new int[ccols * crows];
  float[] csx = new float[ccols * crows];
  float[] csy = new float[ccols * crows];

  float fx, fy;                     // force()가 만든 조향력
  float tgtX, tgtY;                 // findCluster() 결과

  Commander(int species) {
    this.species = species;
  }

  void reset(float homeX, float homeY) {
    order = ORD_NONE;
    rallyX = homeX;
    rallyY = homeY;
    tx = homeX;
    ty = homeY;
    aiTimer = 0;
    lastEff = 0;                                      // 이전 전장의 판단이 재시작 뒤 전술에 남지 않도록
    targetSp = -1;
  }

  // 지금 적용되는 진형
  int resolvedForm() {
    return formSet == FM_AUTO ? autoFormation(order) : formSet;
  }

  // ---------- 플레이어 명령 ----------

  void moveTo(float x, float y) {
    order = ORD_MOVE;
    tx = x;
    ty = y;
  }

  void defendAt(float x, float y) {
    order = ORD_DEFEND;
    tx = x;
    ty = y;
    rallyX = x;
    rallyY = y;
  }

  void attack(World w) {
    w.refreshSpeciesStats();                               // 개체 수와 무게중심을 최신으로
    if (order != ORD_MOVE && order != ORD_ATTACK) {        // 이동 목표가 없으면 가장 큰 적 무리로
      if (findEnemyTarget(w)) {
        tx = tgtX;
        ty = tgtY;
      }
    }
    order = ORD_ATTACK;
    // 전술 AI가 쓰는 공격 대상과 전력비를 플레이어 명령 기준으로 갱신한다
    // (지휘를 넘겨받았을 때 AI 시절 값이 남아 엉뚱한 상대를 기준으로 포위/측면을 고르지 않도록)
    targetSp = nearestEnemy(w);
    lastEff = targetSp >= 0 ? w.powerSum[species] / max(1, w.powerSum[targetSp]) * MATCHUP_TABLE[species][targetSp] : 0;
  }

  void retreat() {
    order = ORD_RETREAT;
    tx = rallyX;
    ty = rallyY;
  }

  // ---------- 무리 찾기 ----------

  // 종족 sp의 개체가 가장 많이 모인 200px 칸의 중심을 tgtX, tgtY에 넣는다. 개체가 없으면 false.
  boolean findCluster(World w, int sp) {
    java.util.Arrays.fill(ccnt, 0);
    java.util.Arrays.fill(csx, 0);
    java.util.Arrays.fill(csy, 0);
    for (int i = 0; i < w.count; i++) {
      Agent a = w.pool[i];
      if (a.species != sp) continue;
      int c = constrain((int) (a.y / CC), 0, crows - 1) * ccols + constrain((int) (a.x / CC), 0, ccols - 1);
      ccnt[c]++;
      csx[c] += a.x;
      csy[c] += a.y;
    }
    int best = -1, bn = 0;
    for (int c = 0; c < ccnt.length; c++) {
      if (ccnt[c] > bn) {
        bn = ccnt[c];
        best = c;
      }
    }
    if (best < 0) return false;
    tgtX = csx[best] / bn;
    tgtY = csy[best] / bn;
    return true;
  }

  // 이 종족에게 가장 가까운 적 종족의 가장 큰 무리
  boolean findEnemyTarget(World w) {
    int ne = nearestEnemy(w);
    return ne >= 0 && findCluster(w, ne);
  }

  int nearestEnemy(World w) {
    int ne = -1;
    float best = 1e18;
    for (int s = 0; s < N_SPECIES; s++) {
      if (s == species || w.pop[s] == 0) continue;
      float dx = w.cx[s] - w.cx[species], dy = w.cy[s] - w.cy[species];
      float d2 = dx * dx + dy * dy;
      if (d2 < best) {
        best = d2;
        ne = s;
      }
    }
    return ne;
  }

  // ---------- 자체 AI (3초마다) ----------
  //   이길 수 있으면 공격, 크게 밀리면 적에게서 가장 먼 오아시스로 후퇴, 그 밖에는 명령 없이 자율 행동

  void update(World w) {
    if (isPlayer || w.pop[species] == 0) return;
    if (aiTimer-- > 0) return;
    aiTimer = 60;                                     // Strategic AI 1Hz (V0.7, 이전 3초)
    if (w.eco.enabled && w.meanEnergy[species] < hungerGate) {   // 배가 고프면 명령을 멈추고 먹이부터 구한다
      order = ORD_NONE;
      return;
    }

    // 전투력 합 비율에 종족 상성을 곱해 판단한다 (전투력 합만으로는 BLUE의 방어와 지원, GREEN의 도주를 반영하지 못한다)
    //   행 = 내 종족, 열 = 상대 종족. RED는 GREEN을 잡지만 BLUE에게는 지고, BLUE는 RED를 이기지만 GREEN을 못 따라잡는다.
    float[][] matchup = MATCHUP_TABLE;
    float[] attackThr = ATTACK_THR;

    int ne = nearestEnemy(w);
    int target = -1;                                  // 가장 유리한 적 종족
    float bestEff = 0;
    for (int e = 0; e < N_SPECIES; e++) {
      if (e == species || w.pop[e] == 0) continue;
      float eff = w.powerSum[species] / max(1, w.powerSum[e]) * matchup[species][e];
      if (eff > bestEff) {
        bestEff = eff;
        target = e;
      }
    }
    float nearEff = ne >= 0 ? w.powerSum[species] / max(1, w.powerSum[ne]) * matchup[species][ne] : 99;

    // 목표 주변까지 본다 (V0.7) : 목표 근처에 천적이 있으면 그 지역의 상성 보정 적 전력으로 다시 판단한다
    //   (RED가 GREEN을 노리다 바로 옆의 BLUE에게 무너지던 문제)
    boolean found = target >= 0 && findCluster(w, target);         // 목표 무리 위치 (tgtX, tgtY). 아래에서 다시 찾지 않고 재사용한다
    if (found) {
      w.influence.localForce(species, tgtX, tgtY);
      if (w.influence.enemyP > 0) bestEff = min(bestEff, w.powerSum[species] / w.influence.enemyP);
    }
    lastEff = bestEff;
    targetSp = -1;
    float ned = ne >= 0 ? dist(w.cx[ne], w.cy[ne], w.cx[species], w.cy[species]) : 1e9;
    if (found && bestEff >= attackThr[species]) {
      order = ORD_ATTACK;
      targetSp = target;
      tx = tgtX;
      ty = tgtY;
    } else if (ne >= 0 && nearEff >= 0.5 && nearEff < 1.0 && ned < 450) {
      order = ORD_DEFEND;                              // 밀리지는 않지만 이길 수도 없는 적이 가까우면 가까운 오아시스를 지킨다
      int h = w.eco.nearestHot(w.cx[species], w.cy[species]);
      tx = w.eco.hotX[h];
      ty = w.eco.hotY[h];
    } else if (ne >= 0 && nearEff < 0.5) {
      order = ORD_RETREAT;
      float far = -1;                                  // 적 무리에서 가장 먼 오아시스로 물러난다
      for (int h = 0; h < w.eco.hotX.length; h++) {
        float d = dist(w.eco.hotX[h], w.eco.hotY[h], w.cx[ne], w.cy[ne]);
        if (d > far) {
          far = d;
          tx = w.eco.hotX[h];
          ty = w.eco.hotY[h];
        }
      }
      rallyX = tx;
      rallyY = ty;
    } else {
      order = ORD_NONE;                                // 할 일이 없으면 자율 행동 (채집과 군집). 계속 이동시키면 먹이를 고갈시킨다.
    }
  }

  // ---------- 개체에 미치는 힘 ----------

  boolean free(Agent me) {
    return me.state == AS_FLOCK || me.state == AS_REGROUP || me.state == AS_SUPPORT;
  }

  void force(World w, Agent me, Species s) {
    fx = 0;
    fy = 0;
    w.effOrder(me);                                    // 분대 전술 명령이 있으면 그것 (V0.7)
    int order = w.eOrd;
    float tx = w.eTx, ty = w.eTy;
    if (order == ORD_NONE) return;
    if (w.eco.enabled && me.energy < obeyMinEnergy * me.maxEnergy) return;   // 굶주린 개체는 명령보다 먹이 (채집 힘은 그대로)
    BoidsSystem b = w.boids;
    float obey = me.flockMul * (0.5 + 0.5 * me.energy / me.maxEnergy);
    float gx = tx, gy = ty;
    if (order != ORD_DEFEND) {                         // 진형 중이면 목표도 분대 위치와 슬롯만큼 옮긴다 (한 점으로 몰리지 않도록)
      Squad q = w.squads.of(me);
      float k = w.squads.strength(me, q);
      if (k > 0) {
        gx = tx + (q.tgtX - tx + q.dirX * me.slotU - q.dirY * me.slotV) * k;
        gy = ty + (q.tgtY - ty + q.dirY * me.slotU + q.dirX * me.slotV) * k;
      }
    }
    float dx = gx - me.x, dy = gy - me.y;
    float d = sqrt(dx * dx + dy * dy);
    if (w.useFlow && w.nObs > 0 && d > FF_CELL * 1.5 && order != ORD_DEFEND && w.segBlocked(me.x, me.y, gx, gy, FF_CLEAR)) {
      FlowField ff = w.flow.get(w, tx, ty);            // 직선이 장애물에 막혔으면 공유 경로 장을 따른다 (V0.7 Flow Field)
      if (ff.sample(me.x, me.y)) {
        w.flow.uses++;
        dx = ff.outX * d;
        dy = ff.outY * d;
      }
    }

    if (order == ORD_MOVE || order == ORD_ATTACK) {
      if (!free(me)) return;
      float old = me.speedMul;
      if (order == ORD_MOVE) me.speedMul = old * constrain(d / 160.0, 0.2, 1.0);     // 도착하면 속도를 줄인다
      b.steer(dx, dy, me, s.maxForce);
      me.speedMul = old;
      fx = b.outX * 1.2 * obey;
      fy = b.outY * 1.2 * obey;
    } else if (order == ORD_DEFEND) {
      if (d > radius * 0.8) {                          // 방어 구역 밖이면 돌아온다
        b.steer(dx, dy, me, s.maxForce);
        float k = d > radius * 1.5 ? 2.0 : 1.2;
        fx = b.outX * k * obey;
        fy = b.outY * k * obey;
      }
    } else if (order == ORD_RETREAT) {
      if (d > 120) {
        b.steer(dx, dy, me, s.maxForce);
        fx = b.outX * 1.6 * obey;
        fy = b.outY * 1.6 * obey;
      }
    }
  }
}
