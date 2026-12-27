//-------------------------------------------------------------
// 画面の文字やゲージ（スコア，HP，ボム，オープニング画面など）
//-------------------------------------------------------------

// 光る文字：色のついた文字を少しずつずらして重ね，その上に白い文字を描く
void glowText(String message, float x, float y, float size, color glow) {
  textSize(size);
  // 幅の広いフォントでも画面の両端で切れないように，はみ出すときだけ字を小さくする
  float w = textWidth(message);
  if (w > width - 24) textSize(size * (width - 24) / w);
  fill(glow, 45);
  for (int dx=-3; dx<=3; dx+=3) {
    for (int dy=-3; dy<=3; dy+=3) {
      text(message, x + dx, y + dy);
    }
  }
  fill(255);
  text(message, x, y);
}

// 斜めに切ったゲージを描く．rateは0から1
void gauge(float x, float y, float w, float h, float rate, color c) {
  float slant = h * 0.8; // 斜めにずらす量
  noStroke();
  fill(10, 16, 34, 200);
  quad(x + slant, y, x + w + slant, y, x + w, y + h, x, y + h);
  if (rate > 0) {
    float fw = w * constrain(rate, 0, 1);
    fill(c);
    quad(x + slant, y, x + fw + slant, y, x + fw, y + h, x, y + h);
    fill(255, 90); // 上半分を少し明るくして，つやを出す
    quad(x + slant, y, x + fw + slant, y, x + fw + slant/2, y + h/2, x + slant/2, y + h/2);
  }
  noFill();
  stroke(255, 120);
  strokeWeight(1);
  quad(x + slant, y, x + w + slant, y, x + w, y + h, x, y + h);
  noStroke();
}

//------------------------------------------------------------
// ゲーム中の表示
//------------------------------------------------------------
void displayHUD() {
  pushStyle();

  // スコア（左上）
  textAlign(LEFT, BASELINE);
  fill(80, 240, 255);
  textSize(11);
  text("SCORE", 14, 20);
  fill(255);
  textSize(24);
  text(nfc(score), 14, 44);

  // ハイスコア（右上）
  textAlign(RIGHT, BASELINE);
  fill(255, 90, 170);
  textSize(11);
  text("HI-SCORE", width - 14, 20);
  fill(255);
  textSize(16);
  text(nfc(max(score, highScore)), width - 14, 40);

  // ステージ（中央上）
  textAlign(CENTER, BASELINE);
  fill(255, 170);
  textSize(11);
  text("STAGE " + (stage.number + 1), width/2, 20);

  // コンボ（スコアの下）
  if (combo >= 2) {
    textAlign(LEFT, BASELINE);
    fill(255, 225, 90);
    textSize(20);
    text("x" + comboRate(), 14, 74);
    fill(255, 200);
    textSize(11);
    text(combo + " COMBO", 50, 73);
    gauge(14, 80, 90, 4, comboTimer / 150.0, color(255, 225, 90));
  }

  // ボスのHP
  if (boss != null) {
    textAlign(LEFT, BASELINE);
    fill(255, 120, 150);
    textSize(11);
    text(bossNames[boss.kind], 132, 62);
    gauge(130, 67, width - 156, 7, (float)boss.hp / boss.maxHp, boss.phase == 0 ? color(255, 80, 150) : color(255, 70, 40));
  }

  // 戦闘機のHP（左下）．少なくなると赤くなる
  float hpRate = (float)ship.hp / ship.maxHp;
  color hpColor = (hpRate > 0.5) ? color(70, 255, 160) : (hpRate > 0.25) ? color(255, 210, 60) : color(255, 70, 70);
  textAlign(LEFT, BASELINE);
  fill(255, 200);
  textSize(11);
  text("SHIELD", 14, height - 30);
  gauge(14, height - 24, 190, 11, hpRate, hpColor);

  // レーザーのレベル（HPの右上）
  textAlign(RIGHT, BASELINE);
  fill(255, 220, 60);
  text(ship.level == 3 ? "POWER MAX" : "POWER Lv." + (ship.level + 1), 212, height - 30);

  // ボムのゲージ（右下）．満タンになると点滅して知らせる
  boolean bombReady = (bombGauge >= 100);
  textAlign(LEFT, BASELINE);
  fill(255, 200);
  text("BOMB", 268, height - 30);
  if (bombReady && (frameCount / 15) % 2 == 0) {
    textAlign(RIGHT, BASELINE);
    fill(255, 120, 200);
    text("READY!  [SPACE]", 466, height - 30);
  }
  gauge(268, height - 24, 190, 11, bombGauge / 100.0, bombReady ? color(255, 90, 190) : color(150, 90, 255));

  // ホーミングレーザーの準備状況（中央下）．撃てるようになると明るくなる
  float homingRate = constrain((float)ship.homingCount / ship.homingInterval, 0, 1);
  noFill();
  strokeWeight(3);
  stroke(255, 60);
  ellipse(width/2, height - 22, 26, 26);
  stroke(255, 90, 190, homingRate >= 1 ? 255 : 140);
  arc(width/2, height - 22, 26, 26, -HALF_PI, -HALF_PI + TWO_PI * homingRate);
  noStroke();
  textAlign(CENTER, CENTER);
  fill(255, homingRate >= 1 ? 255 : 110);
  textSize(13);
  text("H", width/2, height - 23);

  popStyle();
}

//------------------------------------------------------------
// オープニング画面
//------------------------------------------------------------
void displayTitle() {
  pushStyle();
  textAlign(CENTER, CENTER);

  // タイトル
  glowText("EDATOS", width/2, 170, 76, color(40, 200, 255));
  textSize(30);
  fill(255, 70, 170);
  text("N  O  V  A", width/2, 232);
  stroke(255, 70, 170, 180);
  strokeWeight(2);
  line(width/2 - 170, 232, width/2 - 100, 232);
  line(width/2 + 100, 232, width/2 + 170, 232);
  noStroke();

  // 戦闘機をふわふわ浮かせる
  float bob = 8 * sin(frameCount * 0.05);
  blendMode(ADD);
  fill(40, 140, 255, 40);
  ellipse(width/2, 340 + bob, 150, 150);
  blendMode(BLEND);
  pushMatrix();
  translate(width/2, 340 + bob);
  scale(1.6);
  image(shipImg, 0, 0);
  popMatrix();

  // 開始方法をゆっくり点滅させる
  fill(255, 140 + 115 * sin(frameCount * 0.08));
  textSize(24);
  text(pad.connected ? "CLICK OR PRESS START" : "CLICK TO START", width/2, 450);

  // 操作方法
  String[][] controls = {
    { "MOUSE", "MOVE" },
    { "LEFT BUTTON / Z", "LASER" },
    { "H", "HOMING LASER" },
    { "RIGHT BUTTON / SPACE", "BOMB" },
    { "P", "PAUSE" }
  };
  textSize(13);
  for (int i=0; i<controls.length; i++) {
    float y = 510 + i * 24;
    textAlign(RIGHT, CENTER);
    fill(80, 240, 255);
    text(controls[i][0], width/2 - 10, y);
    textAlign(LEFT, CENTER);
    fill(255, 220);
    text(controls[i][1], width/2 + 10, y);
  }

  textAlign(CENTER, CENTER);
  fill(255, 90, 170);
  textSize(14);
  text("HI-SCORE  " + nfc(highScore), width/2, 660);
  popStyle();
}

//------------------------------------------------------------
// ゲームオーバー，クリア，一時停止
//------------------------------------------------------------
void displayResult(String title, color c) {
  pushStyle();
  noStroke();
  fill(0, 0, 10, min(150, sceneTimer * 3)); // 画面をだんだん暗くする
  rect(0, 0, width, height);
  textAlign(CENTER, CENTER);
  glowText(title, width/2, 270, 44, c);
  fill(255, 200);
  textSize(13);
  text("SCORE", width/2, 335);
  fill(255);
  textSize(40);
  text(nfc(score), width/2, 368);
  if (score > 0 && score >= highScore) {
    fill(255, 225, 90, 160 + 95 * sin(frameCount * 0.15));
    textSize(18);
    text("NEW RECORD!", width/2, 412);
  }
  if (sceneTimer > 60) {
    fill(255, 140 + 115 * sin(frameCount * 0.08));
    textSize(16);
    text(pad.connected ? "CLICK OR PRESS START TO RETURN" : "CLICK TO RETURN TO TITLE", width/2, 480);
  }
  popStyle();
}

void displayGameOver() {
  displayResult("GAME OVER", color(255, 50, 90));
}

void displayClear() {
  displayResult("MISSION COMPLETE", color(40, 200, 255));
}

void displayPause() {
  pushStyle();
  noStroke();
  fill(0, 0, 10, 150);
  rect(0, 0, width, height);
  textAlign(CENTER, CENTER);
  glowText("PAUSE", width/2, height/2 - 10, 44, color(40, 200, 255));
  fill(255, 200);
  textSize(14);
  text("PRESS P TO RESUME", width/2, height/2 + 36);
  popStyle();
}
