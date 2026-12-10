// 손전등 지휘 (선택 기능) : 웹캠에서 가장 밝은 점(휴대폰 손전등)을 찾아 지휘한다.
//
//   켜는 방법 : 1) 스케치 -> 라이브러리 가져오기 -> 라이브러리 관리에서 "Video Library for Processing 4" 설치
//               2) 이 파일을 swarm_war.pde 가 있는 폴더로 옮긴다 (extras 폴더 밖으로)
//               3) 실행하고 ] 키
//   지휘 중이면 밝은 점 위치로 이동 명령(1.2초마다), 관찰 중이면 카메라가 그곳을 따라간다.
//   화면 오른쪽 아래에 실루엣(평균 밝기를 문턱값으로 흑백)과 밝은 점을 보여 준다.
//   이 파일이 없으면 본 스케치는 Video 라이브러리 없이도 실행된다 (Cinema.pde의 makeWebcam 참고).
//
// 수업 연결 : CH14 Capture(list, start, read, available), 밝은 픽셀 추적, 실루엣 검출(문턱값)
//             CH13 pixels[], brightness()  CH11 이징

import processing.video.*;

class Webcam implements WebcamPort {
  Capture capture;
  boolean on;
  PImage view;                       // 160x120 실루엣
  final int VW = 160, VH = 120;
  final float POINT_MIN = 235;       // 이보다 밝은 점이 있어야 '가리키는 중'
  float bright;                      // 가장 밝은 점의 밝기
  int bx, by;                        // 가장 밝은 점 (view 좌표, 좌우 반전)
  float px = -1, py = -1;            // 가리키는 위치 (0~1, 이징)
  boolean pointing;
  int lastOrder = -100000;
  float lastOx = -1000, lastOy = -1000;

  public void toggle(PApplet app) {
    if (on) {
      try {
        capture.stop();
      }
      catch (Throwable t) {
      }
      on = false;
      pointing = false;
      toast("손전등 지휘 끔");
      return;
    }
    try {
      String[] list = Capture.list();
      if (list == null || list.length == 0) {
        toast("카메라를 찾지 못했습니다");
        return;
      }
      capture = new Capture(app, 320, 240);
      capture.start();
      if (view == null) view = createImage(VW, VH, RGB);
      on = true;
      toast("손전등 지휘 켬 : 카메라에 손전등을 비추세요 (" + list.length + "대 중 기본 카메라)");
    }
    catch (Throwable t) {
      toast("카메라를 열 수 없습니다 : " + t.getClass().getSimpleName());
      println("카메라 오류 : " + t);
    }
  }

  public void update(World w, Camera c, WarView v, int player) {
    if (!on || capture == null) return;
    try {
      if (capture.available()) {
        capture.read();
        analyze();
      }
    }
    catch (Throwable t) {
      println("카메라 읽기 오류 : " + t);
      on = false;
      return;
    }
    if (!pointing) return;
    float wx = px * WORLD_W, wy = py * WORLD_H;
    if (player >= 0) {                                   // 지휘 : 1.2초마다, 90px 이상 옮겼을 때만 이동 명령
      if (millis() - lastOrder > 1200 && dist(wx, wy, lastOx, lastOy) > 90) {
        w.cmd[player].moveTo(wx, wy);
        snd.command();
        lastOrder = millis();
        lastOx = wx;
        lastOy = wy;
      }
    } else {                                              // 관찰 : 카메라가 부드럽게 따라간다 (이징)
      c.cx += (wx - c.cx) * 0.05;
      c.cy += (wy - c.cy) * 0.05;
      c.clampCenter();
      v.camMode = CAM_FREE;
    }
  }

  // 밝은 픽셀 추적 + 실루엣 (CH14.4). 320x240을 160x120으로 건너뛰며 본다. 거울처럼 좌우를 뒤집는다.
  void analyze() {
    capture.loadPixels();
    int cw = capture.width, ch = capture.height;
    if (cw <= 0 || ch <= 0 || capture.pixels == null) return;
    float sum = 0;
    for (int i = 0; i < capture.pixels.length; i += 7) sum += brightness(capture.pixels[i]);
    float mean = sum / max(1, capture.pixels.length / 7);    // 문턱값 = 평균 밝기 (조명에 따라 저절로 맞춰진다)
    view.loadPixels();
    float best = -1;
    int bi = 0, bj = 0;
    color dark = color(10, 14, 22), lightC = color(70, 90, 120);
    for (int j = 0; j < VH; j++) {
      int sy = min(ch - 1, (int) ((j + 0.5) * ch / VH));
      for (int i = 0; i < VW; i++) {
        int sx = cw - 1 - min(cw - 1, (int) ((i + 0.5) * cw / VW));
        float b = brightness(capture.pixels[sy * cw + sx]);
        view.pixels[j * VW + i] = b < mean ? dark : lightC;
        if (b > best) {
          best = b;
          bi = i;
          bj = j;
        }
      }
    }
    view.updatePixels();
    bright = best;
    bx = bi;
    by = bj;
    pointing = best >= POINT_MIN;
    if (pointing) {
      float tx = (bi + 0.5) / VW, ty = (bj + 0.5) / VH;
      if (px < 0) {
        px = tx;
        py = ty;
      }
      px += (tx - px) * 0.35;
      py += (ty - py) * 0.35;
    }
  }

  // 화면 표시 : 실루엣 창 + 전장 위의 손전등 표시
  public void draw(Camera c, float x, float y) {
    if (!on) return;
    noStroke();
    fill(0, 170);
    rect(x - 6, y - 22, VW + 12, VH + 30, 6);
    if (view != null) image(view, x, y);
    fill(230);
    textSize(12);
    textAlign(LEFT, TOP);
    text("손전등 지휘 []]  밝기 " + int(bright), x, y - 19);
    if (pointing) {
      noFill();
      stroke(255, 225, 120);
      strokeWeight(2);
      ellipse(x + bx, y + by, 14, 14);
      float sx = c.toScreenX(px * WORLD_W), sy = c.toScreenY(py * WORLD_H);
      float r = 34 + 8 * sin(frameCount * 0.2);
      ellipse(sx, sy, r, r);
      line(sx - r * 0.7, sy, sx - r * 0.35, sy);
      line(sx + r * 0.35, sy, sx + r * 0.7, sy);
      strokeWeight(1);
    }
  }
}
