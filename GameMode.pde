// 게임 모드. 시뮬레이션 규칙은 같고, 승패 조건만 다르다. (V1.0에서 이름을 로드맵에 맞추고 생존전을 추가)
//   FREE      샌드박스    : 끝이 없다
//   SURVIVAL  전멸전      : 마지막까지 살아남는 종족이 승리
//   CONQUEST  지역 점령전 : 오아시스 7곳 중 많이 차지한 종족이 점수를 얻는다. 500점 먼저 얻거나 10분 뒤 최고 점수가 승리
//   EVOLUTION 진화        : 어느 종족이든 평균 세대가 12에 이르면(또는 15분) 평균 적응도가 가장 높은 종족이 승리
//   COMMAND   정복전      : 다른 종족을 모두 멸종시키거나, 전체의 70%를 30초 지키면 승리.
//                           지휘 중이면 지휘 종족 기준(멸종하면 패배), 관찰 모드면 어느 종족이든 먼저 달성한 쪽
//   TIMED     생존전      : 5분을 버틴다. 지휘 중이면 지휘 종족이 살아남으면 승리(멸종하면 패배),
//                           관찰 모드면 5분 뒤 개체 수가 가장 많은 종족. 그 전에 한 종족만 남으면 그 종족 승리
// 상수 값은 기존 검증과 저장된 결과를 위해 바꾸지 않는다. 화면의 순서는 MODE_ORDER를 따른다.
// 전쟁 모드(정복전, 전멸전, 생존전, 지역 점령전)에서는 전략 AI가 배고파도 지휘를 멈추지 않는다 (WAR_HUNGER_GATE).
// 샌드박스와 진화는 먹이가 모자라면 지휘를 멈추고 채집하는 안정된 생태계 그대로다.

final int MODE_FREE = 0, MODE_SURVIVAL = 1, MODE_CONQUEST = 2, MODE_EVOLUTION = 3, MODE_COMMAND = 4, MODE_TIMED = 5;
final int N_MODES = 6;
final int[] MODE_ORDER = {MODE_COMMAND, MODE_SURVIVAL, MODE_TIMED, MODE_CONQUEST, MODE_FREE, MODE_EVOLUTION};

String modeName(int m) {
  String[] n = {"샌드박스", "전멸전", "지역 점령전", "진화", "정복전", "생존전"};
  return n[m];
}

String modeRule(int m) {
  String[] r = {
    "승패 없이 자유롭게 관찰한다 (안정된 생태계, AI는 배고프면 채집 우선)",
    "마지막까지 살아남은 종족이 승리 (전술 AI 적극 전투)",
    "오아시스 7곳을 차지해 500점 먼저, 또는 10분 뒤 최고 점수 (전술 AI 적극 전투)",
    "평균 세대 12(또는 15분)에 이르면 평균 적응도 최고 종족이 승리 (안정된 생태계)",
    "다른 종족을 모두 없애거나 70%를 30초 유지하면 승리 (전술 AI 적극 전투)",
    "5분 버티기. 지휘 종족 생존 시 승리, 관찰 중이면 개체 수 1위 (전술 AI 적극 전투)"
  };
  return r[m];
}
final int WIN_NONE = -1, WIN_DRAW = -2, WIN_PLAYER_LOST = -3;

class GameMode {
  int mode = MODE_FREE;
  boolean over;
  int winner = WIN_NONE;
  float elapsed;                              // 모드 시작 후 시뮬레이션 시간 (초)
  long lastStep;
  float[] points = new float[N_SPECIES];      // 점령 점수
  int[] zoneOwner = new int[7];               // 구역 점유자 (-1 중립)
  float dominance;                            // 정복전 : 전체의 70% 이상을 지킨 시간
  int domSpecies = -1;                        // 정복전(관찰 모드) : 지금 70% 이상인 종족
  final float ZONE_R = 180;
  final float CONQUEST_POINTS = 500, CONQUEST_TIME = 600;
  final float EVO_GEN = 12, EVO_TIME = 900;
  final float COMMAND_SHARE = 0.7, COMMAND_HOLD = 30;
  final float SURVIVE_TIME = 300;

  int[] zoneCnt = new int[N_SPECIES * 7];

  String name() {
    return modeName(mode);
  }

  void setMode(int m, World w) {
    mode = m;
    reset(w);
  }

  // M 키 : 화면 순서(MODE_ORDER)대로 다음 모드
  void cycle(World w) {
    int k = 0;
    for (int i = 0; i < N_MODES; i++) if (MODE_ORDER[i] == mode) k = i;
    setMode(MODE_ORDER[(k + 1) % N_MODES], w);
  }

  // 서로를 없애는 것이 목표인 모드 : 전략·전술 AI가 적극적으로 싸운다 (샌드박스·진화는 안정된 생태계 그대로)
  boolean isWar(int m) {
    return m == MODE_COMMAND || m == MODE_SURVIVAL || m == MODE_TIMED || m == MODE_CONQUEST;
  }

  void reset(World w) {
    boolean war = isWar(mode);
    for (int s = 0; s < N_SPECIES; s++) {
      w.cmd[s].hungerGate = war ? WAR_HUNGER_GATE : AI_HUNGER_GATE;
      w.cmd[s].obeyMinEnergy = war ? WAR_OBEY_MIN_ENERGY : AI_OBEY_MIN_ENERGY;
    }
    over = false;
    winner = WIN_NONE;
    elapsed = 0;
    dominance = 0;
    domSpecies = -1;
    lastStep = w.stepCount;
    for (int s = 0; s < N_SPECIES; s++) points[s] = 0;
    for (int z = 0; z < zoneOwner.length; z++) zoneOwner[z] = -1;
  }

  int aliveSpecies(World w) {
    int n = 0;
    for (int s = 0; s < N_SPECIES; s++) if (w.pop[s] > 0) n++;
    return n;
  }

  // 프레임마다(또는 시뮬레이션을 진행한 뒤) 호출. 지난 호출 이후 진행된 시뮬레이션 시간만큼만 센다.
  void update(World w, int player) {
    if (w.stepCount < lastStep) lastStep = w.stepCount;       // 월드가 재시작되었다
    float dt = (w.stepCount - lastStep) * DT;
    lastStep = w.stepCount;
    if (mode == MODE_FREE || over) return;
    elapsed += dt;
    w.countSpecies();

    if (mode == MODE_SURVIVAL) {
      int alive = aliveSpecies(w);
      if (alive <= 1) finish(alive == 1 ? onlyAlive(w) : WIN_DRAW);
    } else if (mode == MODE_CONQUEST) {
      updateZones(w);
      for (int z = 0; z < zoneOwner.length; z++) if (zoneOwner[z] >= 0) points[zoneOwner[z]] += dt;
      int lead = leaderByPoints();
      if (points[lead] >= CONQUEST_POINTS || elapsed >= CONQUEST_TIME) finish(points[lead] > 0 ? lead : WIN_DRAW);
    } else if (mode == MODE_EVOLUTION) {
      w.refreshSpeciesStats();
      float g = 0;
      for (int s = 0; s < N_SPECIES; s++) if (w.pop[s] > 0) g = max(g, w.avgGen[s]);
      if (g >= EVO_GEN || elapsed >= EVO_TIME) finish(bestFitness(w));
    } else if (mode == MODE_COMMAND) {
      if (player >= 0 && w.pop[player] == 0) {
        finish(WIN_PLAYER_LOST);
      } else if (player >= 0) {
        if (aliveSpecies(w) == 1) {
          finish(player);
        } else {
          float share = w.pop[player] / (float) max(1, w.count);
          if (share >= COMMAND_SHARE) dominance += dt;
          else dominance = 0;
          if (dominance >= COMMAND_HOLD) finish(player);
        }
      } else {                                                  // 관찰 모드 : 어느 종족이든
        int alive = aliveSpecies(w);
        if (alive <= 1) {
          finish(alive == 1 ? onlyAlive(w) : WIN_DRAW);
        } else {
          int lead = -1;
          for (int s = 0; s < N_SPECIES; s++) if (w.pop[s] / (float) max(1, w.count) >= COMMAND_SHARE) lead = s;
          if (lead >= 0 && lead == domSpecies) dominance += dt;
          else dominance = 0;
          domSpecies = lead;
          if (lead >= 0 && dominance >= COMMAND_HOLD) finish(lead);
        }
      }
    } else if (mode == MODE_TIMED) {
      int alive = aliveSpecies(w);
      if (player >= 0 && w.pop[player] == 0) finish(WIN_PLAYER_LOST);
      else if (alive <= 1) finish(alive == 1 ? onlyAlive(w) : WIN_DRAW);
      else if (elapsed >= SURVIVE_TIME) finish(player >= 0 ? player : largestSpecies(w));
    }
  }

  int largestSpecies(World w) {
    int best = 0;
    for (int s = 1; s < N_SPECIES; s++) if (w.pop[s] > w.pop[best]) best = s;
    return best;
  }

  void finish(int win) {
    over = true;
    winner = win;
  }

  int onlyAlive(World w) {
    for (int s = 0; s < N_SPECIES; s++) if (w.pop[s] > 0) return s;
    return WIN_DRAW;
  }

  int leaderByPoints() {
    int best = 0;
    for (int s = 1; s < N_SPECIES; s++) if (points[s] > points[best]) best = s;
    return best;
  }

  // 평균 적응도(사망한 개체 기준)가 가장 높은 종족
  int bestFitness(World w) {
    int best = WIN_DRAW;
    float bf = -1;
    for (int s = 0; s < N_SPECIES; s++) {
      float f = w.evo.meanFitness(s);
      if (f > bf) {
        bf = f;
        best = s;
      }
    }
    return best;
  }

  // 구역 점유 : 구역 안의 개체가 8마리 이상이고, 2위의 1.3배 이상인 종족이 차지한다
  void updateZones(World w) {
    java.util.Arrays.fill(zoneCnt, 0);
    for (int i = 0; i < w.count; i++) {
      Agent a = w.pool[i];
      for (int z = 0; z < zoneOwner.length; z++) {
        float dx = a.x - w.eco.hotX[z], dy = a.y - w.eco.hotY[z];
        if (dx * dx + dy * dy < ZONE_R * ZONE_R) {
          zoneCnt[z * N_SPECIES + a.species]++;
          break;
        }
      }
    }
    for (int z = 0; z < zoneOwner.length; z++) {
      int best = -1, c1 = 0, c2 = 0;
      for (int s = 0; s < N_SPECIES; s++) {
        int c = zoneCnt[z * N_SPECIES + s];
        if (c > c1) {
          c2 = c1;
          c1 = c;
          best = s;
        } else if (c > c2) {
          c2 = c;
        }
      }
      zoneOwner[z] = (c1 >= 8 && c1 >= 1.3 * c2) ? best : -1;
    }
  }

  // 화면에 보일 한 줄 상태
  String status(World w) {
    if (mode == MODE_FREE) return "승패 없음";
    if (mode == MODE_SURVIVAL) return "생존 종족 " + aliveSpecies(w) + "/" + N_SPECIES;
    if (mode == MODE_CONQUEST) {
      String s = "점령 점수 ";
      for (int i = 0; i < N_SPECIES; i++) s += w.species[i].name.charAt(0) + " " + int(points[i]) + "  ";
      return s + "(목표 " + int(CONQUEST_POINTS) + ")";
    }
    if (mode == MODE_EVOLUTION) {
      float g = 0;
      for (int s = 0; s < N_SPECIES; s++) if (w.pop[s] > 0) g = max(g, w.avgGen[s]);
      return "최고 평균 세대 " + nf(g, 1, 1) + " / " + int(EVO_GEN);
    }
    if (mode == MODE_TIMED) {
      int left = max(0, ceil(SURVIVE_TIME - elapsed));
      return "남은 시간 " + left / 60 + ":" + nf(left % 60, 2) + "   생존 종족 " + aliveSpecies(w) + "/" + N_SPECIES;
    }
    String who = domSpecies >= 0 ? w.species[domSpecies].name + " " : "";
    return "지배 유지 " + who + nf(dominance, 1, 0) + " / " + int(COMMAND_HOLD) + "초 (70% 이상)";
  }

  String resultText(World w) {
    if (winner >= 0) return w.species[winner].name + " 승리!";
    if (winner == WIN_PLAYER_LOST) return "패배 - 지휘 종족 멸종";
    return "무승부";
  }
}
