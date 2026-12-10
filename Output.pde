// 출력 : 스크린샷, 연속 프레임 녹화(동영상 재료), 전장 PDF
//
//   [P] 스크린샷   : captures/swarm-날짜-시각.png
//   [I] 녹화       : frames/날짜-시각/frame-######.jpg 를 2프레임마다 저장 (30fps, 최대 2분). 다시 누르면 멈춘다.
//                    Processing의 도구 -> 무비 메이커(Movie Maker)에 이 폴더를 넣으면 동영상이 된다 (30fps).
//                    저장하는 동안은 프레임이 떨어질 수 있다.
//   [J] 전장 PDF   : captures/battle-날짜-시각.pdf. 전장(지형, 개체, 효과)만 벡터로 저장해 크게 인쇄해도 선명하다.
//                    HUD와 글자는 넣지 않는다.
//   [X] 통계 CSV   : 기존 관찰 도구 (Observe.pde)
//
// 수업 연결 : CH17 saveFrame("####"), beginRecord(PDF)/endRecord(), 무비 메이커, 애플리케이션 내보내기
//             CH13 시간 정보 year()/month()/day()/hour()/minute()/second(), nf()

import processing.pdf.*;

class Recorder {
  boolean shotPending, pdfPending, pdfActive, recording;
  int recFrames;
  String recDir = "", pdfPath = "";
  final int REC_MAX = 3600;                     // 30fps로 2분

  String stamp() {
    return nf(year(), 4) + nf(month(), 2) + nf(day(), 2) + "-" + nf(hour(), 2) + nf(minute(), 2) + nf(second(), 2);
  }

  void requestShot() {
    shotPending = true;
  }

  void requestPdf() {
    pdfPending = true;
  }

  void toggleRecording() {
    recording = !recording;
    if (recording) {
      recFrames = 0;
      recDir = "frames/" + stamp();
      toast("녹화 시작 [I] : " + recDir + "  (다시 누르면 멈춤)");
    } else {
      toast("녹화 끝 : " + recDir + " 에 " + recFrames + "장. 도구 -> 무비 메이커에서 30fps로 동영상을 만드세요");
    }
  }

  // 전장을 그리기 직전/직후에 부른다 : 그 사이의 그리기만 PDF에 들어간다
  void beginPdf() {
    if (!pdfPending) return;
    pdfPending = false;
    pdfPath = "captures/battle-" + stamp() + ".pdf";
    try {
      beginRecord(PDF, sketchPath(pdfPath));
      pdfActive = true;
    }
    catch (Throwable t) {
      toast("PDF를 만들 수 없습니다 : " + t.getClass().getSimpleName());
      println("PDF 오류 : " + t);
    }
  }

  void endPdf() {
    if (!pdfActive) return;
    pdfActive = false;
    try {
      endRecord();
      toast("PDF 저장 : " + pdfPath);
    }
    catch (Throwable t) {
      toast("PDF 저장 실패 : " + t.getClass().getSimpleName());
      println("PDF 오류 : " + t);
    }
  }

  // 한 프레임을 다 그린 뒤 (녹화 표시를 그리기 전에) 부른다
  void afterFrame() {
    if (shotPending) {
      shotPending = false;
      String f = "captures/swarm-" + stamp() + ".png";
      saveFrame(f);
      toast("스크린샷 저장 : " + f);
    }
    if (recording && frameCount % 2 == 0) {
      saveFrame(recDir + "/frame-######.jpg");
      recFrames++;
      if (recFrames >= REC_MAX) toggleRecording();
    }
  }

  // 녹화 중 표시 (저장된 프레임에는 들어가지 않는다)
  void drawIndicator() {
    if (!recording) return;
    float x = width / 2 - 70, y = height - (hud.visible ? hud.HELP_H : 0) - 34;
    noStroke();
    fill(0, 160);
    rect(x, y, 140, 26, 6);
    if ((frameCount / 20) % 2 == 0) {
      fill(255, 60, 60);
      ellipse(x + 16, y + 13, 12, 12);
    }
    fill(255);
    textSize(13);
    textAlign(LEFT, CENTER);
    text("REC " + clockText(recFrames / 30.0) + "  [I]", x + 30, y + 12);
  }
}
