// 시뮬레이션 세계 : 시드 RNG, 개체 풀, 격자, 고정 타임스텝.
// 시뮬레이션 안에서는 이 클래스의 rng만 사용한다 (Processing random()/noise() 금지) -> 같은 시드면 같은 결과.

class World {
  long seed;
  java.util.Random rng;
  Agent[] pool = new Agent[MAX_AGENTS];
  int count;
  int nextId;
  Species[] species;
  SpatialGrid grid;
  BoidsSystem boids;
  CombatSystem combat;
  Ecosystem eco;
  Evolution evo;
  Commander[] cmd = new Commander[N_SPECIES];
  SquadSystem squads = new SquadSystem();   // V0.6 분대와 진형 슬롯
  InfluenceMap influence = new InfluenceMap();   // V0.7 지역별 병력 집계 (5Hz)
  TacticalAI tactics = new TacticalAI();         // V0.7 분대 역할과 목표 (5Hz)
  long nsTac;

  // 개체에 적용되는 명령 : 분대에 전술 명령이 있으면 그것, 없으면 종족 명령 (결과는 eOrd, eTx, eTy)
  int eOrd;
  float eTx, eTy;
  void effOrder(Agent a) {
    Commander c = cmd[a.species];
    eOrd = c.order;
    eTx = c.tx;
    eTy = c.ty;
    Squad q = squads.of(a);
    if (q != null && q.order >= 0) {
      eOrd = q.order;
      eTx = q.tx;
      eTy = q.ty;
    }
  }

  // 장애물 (V0.6, 원형). 시드와 무관한 고정 배치라 난수를 쓰지 않는다.
  float[] obX = new float[MAX_OBS], obY = new float[MAX_OBS], obR = new float[MAX_OBS];
  int nObs;
  int obVer;                        // 장애물 배치가 바뀔 때마다 늘어난다 (Flow Field 캐시 무효화)
  FlowSystem flow = new FlowSystem();   // V0.7 목표별 공유 경로
  boolean useFlow = true;           // 끄면 직선 이동만 (비교 실험용)
  int forceSat;                    // 이번 스텝에 합력 상한(2.5 x maxForce)에 걸린 개체 수 (검증용)
  int playerSpecies = -1;           // 플레이어가 지휘하는 종족 (-1이면 모두 AI)
  Stats stats = new Stats();
  EventLog events = new EventLog(); // 타격/사망/번식 기록 (시각 효과가 읽어 간다. 시뮬레이션 결과에는 영향 없음)

  float acc;                        // 고정 스텝 시간 누적기
  long stepCount;
  float stepMs;                     // 최근 스텝 시간 (지수 이동 평균)
  long nsGrid, nsBoids, nsInt, nsCombat, nsEco, nsSquad;   // 성능 분석용 누적 시간
  float[] powerSum = new float[N_SPECIES];        // 종족별 전투력 합 (이전 스텝 기준)
  float[] meanEnergy = new float[N_SPECIES];      // 종족별 평균 에너지 비율 (0~1)
  float[] avgGen = new float[N_SPECIES];          // 종족별 평균/최대 세대
  int[] maxGen = new int[N_SPECIES];
  float[][] geneMean = new float[N_SPECIES][NGENE];   // 종족별 현재 개체들의 평균 유전자
  int[] pop = new int[N_SPECIES];

  // 종족별 통계 (전투)
  int[] kills = new int[N_SPECIES];
  int[] deaths = new int[N_SPECIES];
  int totalDeaths;
  int combatAgents;                 // 이번 스텝에 적을 감지한 개체 수
  float damageDealt;                // 누적 피해량 (검증용)
  float[] cx = new float[N_SPECIES];     // 종족별 무게중심
  float[] cy = new float[N_SPECIES];

  float[] homeX = {700, 1700, 1700};     // 종족별 초기 거점
  float[] homeY = {750, 450, 1050};
  int[] startPop = {INITIAL_PER_SPECIES, INITIAL_PER_SPECIES, INITIAL_PER_SPECIES};   // 시작 개체 수 (V1.0 설정 화면)
  int[] introduced = new int[N_SPECIES];  // 시작 이후 투입된 개체 수 (시작 + setPopulation으로 추가, 생존율 계산용)

  World(long seed) {
    for (int i = 0; i < MAX_AGENTS; i++) pool[i] = new Agent();
    species = makeSpecies();
    for (Species s : species) {
      if (s.perception > CELL) throw new RuntimeException("감지 반경이 CELL보다 큽니다: " + s.name);
    }
    grid = new SpatialGrid(WORLD_W, WORLD_H, CELL, MAX_AGENTS);
    boids = new BoidsSystem();
    combat = new CombatSystem();
    eco = new Ecosystem();
    evo = new Evolution();
    for (int s = 0; s < N_SPECIES; s++) cmd[s] = new Commander(s);
    reset(seed);
  }

  // 플레이어가 지휘할 종족을 바꾼다. 나머지 종족은 자체 AI가 지휘한다.
  void setPlayer(int s) {
    playerSpecies = s;
    for (int i = 0; i < N_SPECIES; i++) {
      boolean p = i == s;
      if (p && !cmd[i].isPlayer) cmd[i].order = ORD_NONE;     // 새로 지휘를 맡으면 일단 자율 행동
      cmd[i].isPlayer = p;
    }
  }

  void reset(long seed) {
    this.seed = seed;
    rng = new java.util.Random(seed);
    clear();
    acc = 0;
    stepCount = 0;
    nextId = 0;
    stepMs = 0;
    for (int s = 0; s < N_SPECIES; s++) {
      kills[s] = 0;
      deaths[s] = 0;
    }
    totalDeaths = 0;
    combatAgents = 0;
    damageDealt = 0;
    eco.reset();
    evo.reset();
    stats.reset();
    squads.reset();
    tactics.reset();
    influence.reset();
    placeObstacles(worldObstacles);
    flow.reset();
    for (int s = 0; s < N_SPECIES; s++) cmd[s].reset(homeX[s], homeY[s]);
    for (int s = 0; s < N_SPECIES; s++) {                    // 거점 반경은 개체 수에 맞춰 (기본 400마리 = 230px)
      int n = startPop[s];
      if (n > 0) spawnCluster(s, n, homeX[s], homeY[s], max(80, 230 * sqrt(n / (float) INITIAL_PER_SPECIES)));
    }
    for (int i = 0; i < count; i++) pool[i].age = rng.nextFloat() * 30;     // 번식 시점이 한꺼번에 몰리지 않게
    countSpecies();
    for (int s = 0; s < N_SPECIES; s++) introduced[s] = pop[s];
  }

  void clear() {
    for (int i = 0; i < count; i++) pool[i].alive = false;
    count = 0;
    squads.reset();
  }

  // ---------- 장애물 ----------

  // 고정 배치 8개 : 종족 거점(반경 230)과 오아시스를 피해 놓았다
  void placeObstacles(boolean on) {
    nObs = 0;
    obVer++;
    if (!on) return;
    float[][] L = {{1200, 600, 70}, {1200, 950, 80}, {400, 1150, 90}, {2200, 700, 60},
                   {800, 350, 60}, {1500, 750, 50}, {700, 1300, 60}, {1550, 1350, 50}};
    for (float[] o : L) addObstacle(o[0], o[1], o[2]);
  }

  void addObstacle(float x, float y, float r) {
    if (nObs >= MAX_OBS) return;
    obX[nObs] = x;
    obY[nObs] = y;
    obR[nObs] = r;
    nObs++;
    obVer++;
  }

  // 선분 (x0,y0)-(x1,y1)가 장애물(+pad)에 걸리는가
  boolean segBlocked(float x0, float y0, float x1, float y1, float pad) {
    float sx = x1 - x0, sy = y1 - y0;
    float len2 = sx * sx + sy * sy;
    for (int o = 0; o < nObs; o++) {
      float t = len2 > 1e-6 ? constrain(((obX[o] - x0) * sx + (obY[o] - y0) * sy) / len2, 0, 1) : 0;
      float px = x0 + sx * t - obX[o], py = y0 + sy * t - obY[o];
      float rr = obR[o] + pad;
      if (px * px + py * py < rr * rr) return true;
    }
    return false;
  }

  // 장애물 안이면 가장 가까운 가장자리 바깥으로 옮긴다. 결과는 pushX, pushY (옮겼으면 true)
  float pushX, pushY;
  boolean pushOut(float x, float y, float pad) {
    pushX = x;
    pushY = y;
    boolean moved = false;
    for (int o = 0; o < nObs; o++) {
      float dx = pushX - obX[o], dy = pushY - obY[o];
      float rr = obR[o] + pad;
      float d2 = dx * dx + dy * dy;
      if (d2 >= rr * rr) continue;
      float d = sqrt(d2);
      if (d < 1e-4) {
        dx = 1;
        dy = 0;
        d = 1;
      }
      pushX = obX[o] + dx / d * rr;
      pushY = obY[o] + dy / d * rr;
      moved = true;
    }
    return moved;
  }

  boolean insideObstacle(float x, float y) {
    for (int o = 0; o < nObs; o++) {
      float dx = x - obX[o], dy = y - obY[o];
      if (dx * dx + dy * dy < obR[o] * obR[o]) return true;
    }
    return false;
  }

  // ---------- 생성과 제거 ----------

  // 종족 기본 능력치로 초기화 (V0.4부터 유전자가 이 값을 바꾼다)
  void initStats(Agent a) {
    Species s = species[a.species];
    a.maxHp = s.hp;
    a.hp = s.hp;
    a.atk = s.attack;
    a.def = s.defense;
    a.speedMax = s.maxSpeed;
    a.perception = s.perception;
    a.aggression = s.aggression;
    a.evasion = s.evasion;
    a.power = 0;
    a.cooldown = 0;
    a.hurtTimer = 0;
    a.pendingDmg = 0;
    a.attackerSp = -1;
    a.state = AS_FLOCK;
    a.speedMul = 1;
    a.maxEnergy = 100;
    a.energy = a.maxEnergy * (0.55 + 0.4 * rng.nextFloat());
    a.age = 0;
    a.gen = 0;
    a.repCd = 0;
    a.eatIdx = -1;
    a.offspring = 0;
    a.eaten = 0;
    a.kills = 0;
    a.attacker = null;
    a.attackerId = -1;
  }

  Agent spawn(int s, float x, float y) {
    if (count >= MAX_AGENTS) return null;
    Agent a = pool[count++];
    Species sp = species[s];
    a.id = nextId++;
    a.species = s;
    a.x = constrain(x, 0, WORLD_W - 0.01);
    a.y = constrain(y, 0, WORLD_H - 0.01);
    float ang = rng.nextFloat() * TWO_PI;
    float rs = 0.5 + 0.5 * rng.nextFloat();
    a.heading = ang;
    a.ax = 0;
    a.ay = 0;
    initStats(a);
    a.alive = true;
    a.mate = null;
    a.mateId = -1;
    a.squad = -1;
    a.slotU = 0;
    a.slotV = 0;
    a.formK = 0;
    a.engT = 0;
    evo.initGenes(this, a);                        // 유전자와 그에 따른 능력치 (initStats의 기본값을 덮어쓴다)
    float spd = a.speedMax * rs;                   // 초기 속도는 이 개체 자신의 최대 속도 기준 (유전자로 달라진다)
    a.vx = cos(ang) * spd;
    a.vy = sin(ang) * spd;
    return a;
  }

  void spawnCluster(int s, int n, float cx, float cy, float radius) {
    for (int i = 0; i < n; i++) {
      float r = radius * sqrt(rng.nextFloat());
      float th = rng.nextFloat() * TWO_PI;
      if (spawn(s, cx + cos(th) * r, cy + sin(th) * r) == null) return;
    }
  }

  // 마지막 개체와 자리를 바꿔 제거 (풀 객체는 그대로 재사용)
  void removeAt(int i) {
    Agent t = pool[i];
    t.alive = false;
    pool[i] = pool[count - 1];
    pool[count - 1] = t;
    count--;
  }

  // 사망 기록 (removeAt 직전에 호출)
  void onDeath(Agent a) {
    events.add(EV_DEATH, a.x, a.y, a.species);
    deaths[a.species]++;
    totalDeaths++;
    if (a.attackerSp >= 0) {
      kills[a.attackerSp]++;
      Agent k = a.attacker;                        // 처치한 개체는 에너지를 얻는다 (포식)
      // 같은 스텝에 서로를 죽인 경우 이미 죽은 개체는 보상을 받지 않는다 (풀 순서에 따라 결과가 달라지지 않도록)
      if (eco.enabled && k != null && k.alive && k.hp > 0 && k.id == a.attackerId) {
        k.kills++;
        k.energy = min(k.maxEnergy, k.energy + species[k.species].killEnergy);
      }
    } else {
      eco.starved[a.species]++;
    }
    evo.onDeath(a);
    eco.onDeath(this, a);
  }

  void countSpecies() {
    for (int s = 0; s < N_SPECIES; s++) pop[s] = 0;
    for (int i = 0; i < count; i++) pop[pool[i].species]++;
  }

  // 종족별 개체 수와 무게중심 (매 스텝 계산 전에 갱신)
  void refreshSpeciesStats() {
    for (int s = 0; s < N_SPECIES; s++) {
      pop[s] = 0;
      cx[s] = 0;
      cy[s] = 0;
      avgGen[s] = 0;
      maxGen[s] = 0;
      powerSum[s] = 0;
      meanEnergy[s] = 0;
      for (int g = 0; g < NGENE; g++) geneMean[s][g] = 0;
    }
    for (int i = 0; i < count; i++) {
      Agent a = pool[i];
      Species sp = species[a.species];
      a.power = (a.atk / sp.attackCd) * a.hp * (1 + a.def / 100.0);   // AI가 첫 스텝부터 올바른 전투력을 보도록 여기서도 계산
      pop[a.species]++;
      powerSum[a.species] += a.power;
      meanEnergy[a.species] += a.energy / a.maxEnergy;
      cx[a.species] += a.x;
      cy[a.species] += a.y;
      avgGen[a.species] += a.gen;
      if (a.gen > maxGen[a.species]) maxGen[a.species] = a.gen;
      for (int g = 0; g < NGENE; g++) geneMean[a.species][g] += a.gene[g];
    }
    for (int s = 0; s < N_SPECIES; s++) {
      if (pop[s] > 0) {
        cx[s] /= pop[s];
        cy[s] /= pop[s];
        avgGen[s] /= pop[s];
        meanEnergy[s] /= pop[s];
        for (int g = 0; g < NGENE; g++) geneMean[s][g] /= pop[s];
      } else {
        cx[s] = homeX[s];
        cy[s] = homeY[s];
      }
    }
  }

  // 종족의 개체 수를 target으로 맞춘다. 늘릴 때는 그 종족 무리 근처에서 태어난다.
  int setPopulation(int s, int target) {
    target = max(0, target);
    countSpecies();
    int cur = pop[s];
    if (target > cur) {
      float px = homeX[s], py = homeY[s];
      if (cur > 0) {
        px = 0;
        py = 0;
        for (int i = 0; i < count; i++) {
          if (pool[i].species == s) {
            px += pool[i].x;
            py += pool[i].y;
          }
        }
        px /= cur;
        py /= cur;
      }
      for (int i = cur; i < target; i++) {
        float r = 80 * sqrt(rng.nextFloat());
        float th = rng.nextFloat() * TWO_PI;
        if (spawn(s, px + cos(th) * r, py + sin(th) * r) == null) break;
        introduced[s]++;
      }
    } else if (target < cur) {
      int toRemove = cur - target;
      for (int i = count - 1; i >= 0 && toRemove > 0; i--) {
        if (pool[i].species == s) {
          removeAt(i);
          toRemove--;
        }
      }
    }
    countSpecies();
    return pop[s];
  }

  // ---------- 시간 진행 ----------

  void step() {
    long t0 = System.nanoTime();
    refreshSpeciesStats();                                       // AI가 최신 개체 수, 무게중심, 전투력을 보도록
    for (int s = 0; s < N_SPECIES; s++) cmd[s].update(this);     // 자체 AI 지휘관의 명령 갱신
    long ts = System.nanoTime();
    squads.step(this);              // 분대 중심(매 스텝), 소속/방향/슬롯(5Hz)
    nsSquad += System.nanoTime() - ts;
    if (stepCount % TAC_PERIOD == 0) {
      ts = System.nanoTime();
      influence.update(this);       // 지역별 병력, 전선
      tactics.update(this);         // 분대 역할: 집중/돌파/측면/포위/후퇴/재집결/방어
      nsTac += System.nanoTime() - ts;
    }
    ts = System.nanoTime();
    eco.begin(this);                // 먹이 생성(일정한 양) + 먹이 격자
    long te = System.nanoTime() - ts;
    grid.build(pool, count);
    long t1 = System.nanoTime();
    boids.compute(this);            // Boids + 전투 + 채집 (이웃 순회 한 번)
    long t2 = System.nanoTime();
    boids.integrate(this);
    long t3 = System.nanoTime();
    eco.update(this);               // 먹기, 유지비, 굶주림
    long tc = System.nanoTime();
    combat.resolve(this);           // 피해 적용, 사망 (시체는 먹이가 된다)
    long tr = System.nanoTime();
    eco.reproduce(this);            // 번식
    eco.end();                      // 먹힌 먹이 정리
    long t4 = System.nanoTime();
    stepCount++;
    if (stepCount % 60 == 0) stats.sample(this);                 // 1초마다 그래프용 통계 기록
    nsGrid += t1 - t0 - te;         // 준비 : 종족 통계, 지휘관, 분대, 전술, 공간 격자 (분대/전술은 nsSquad/nsTac에도 따로)
    nsBoids += t2 - t1;
    nsInt += t3 - t2;
    nsCombat += tr - tc;            // 피해 적용과 사망 처리
    nsEco += te + (tc - t3) + (t4 - tr);   // 먹이 생성, 먹기·유지비, 번식, 먹이 정리
    stepMs = stepMs * 0.95 + ((t4 - t0) / 1000000.0f) * 0.05;
  }

  // 프레임 시간을 누적해 고정 스텝을 필요한 만큼 실행. 실행한 스텝 수를 돌려준다.
  int update(float frameDt, float timeScale) {
    acc += constrain(frameDt, 0, 0.1) * max(0, timeScale);     // 비정상적인 시간 값(음수, 아주 큰 값)에도 안전하게
    int n = 0;
    while (acc >= DT && n < MAX_STEPS_PER_FRAME) {
      step();
      acc -= DT;
      n++;
    }
    if (acc >= DT) acc = 0;         // 따라잡지 못하면 밀린 시간은 버린다
    return n;
  }
}
