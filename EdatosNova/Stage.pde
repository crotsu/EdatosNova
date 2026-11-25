//-------------------------------------------------------------
// ステージの進行
// 敵の編隊（ウェーブ）を順番に出し，全て出し終わったらボスを出す．
// ボスを倒すと次のステージへ進む．全3ステージ．
//-------------------------------------------------------------

String[] stageNames = { "ORBITAL GATE", "DEEP NEBULA", "NOVA CORE" };

// 各ステージで出す編隊の番号（番号の意味は launchWave を見てね）
int[][] stageWaves = {
  { 1, 2, 5, 3, 1, 4, 8, 5, 4 },
  { 5, 2, 3, 4, 6, 8, 7, 5, 6, 4, 8 },
  { 8, 6, 7, 5, 6, 4, 7, 8, 6, 7, 5, 8, 7 }
};

// 「何フレーム後に，どの敵を，どこに出すか」の予約
class Spawn {
  int delay;      // あと何フレームで出すか
  int type;       // 敵の種類
  float x, param; // 出すx座標と，敵ごとの設定値
  Spawn(int d, int t, float sx, float p) {
    delay = d;
    type = t;
    x = sx;
    param = p;
  }
}

class Stage {
  final int WAVES = 0, WARNING = 1, BOSS = 2, CLEARED = 3; // 進行状態の番号
  int number;  // ステージ番号（0から2）
  int wave;    // 次に出す編隊が何番目か
  int state;   // 今の進行状態
  int timer;   // 今の状態になってから（または編隊を出してから）の経過フレーム数
  int total;   // ステージが始まってからの経過フレーム数
  ArrayList<Spawn> queue; // 敵の出現予約

  Stage() {
    number = 0;
    start();
  }

  // ステージの最初から始める
  void start() {
    wave = 0;
    state = WAVES;
    timer = 0;
    total = 0;
    queue = new ArrayList<Spawn>();
  }

  void update() {
    timer++;
    total++;

    if (state == WAVES) {
      // 予約されている敵を，時間が来たら出す
      for (int i=queue.size()-1; i>=0; i--) {
        Spawn s = queue.get(i);
        s.delay--;
        if (s.delay <= 0) {
          enemies.add(new Enemy(s.type, s.x, -40, s.param));
          queue.remove(i);
        }
      }
      // 次の編隊へ：敵を全て倒したらすぐ，倒せなくても7秒たったら進む
      boolean allGone = queue.isEmpty() && enemies.isEmpty() && timer > 50;
      if (total > 130 && (allGone || timer > 420)) {
        if (wave < stageWaves[number].length) {
          launchWave(stageWaves[number][wave]);
          wave++;
          timer = 0;
        }
        else if (allGone) { // 全ての編隊が終わったら，ボス出現の警報
          state = WARNING;
          timer = 0;
          playSound(warningSound);
          playBgm(bgmBoss);
        }
      }
    }
    else if (state == WARNING) {
      if (timer > 170) {
        boss = new Boss(number);
        enemies.add(boss);
        state = BOSS;
        timer = 0;
      }
    }
    else if (state == CLEARED) {
      if (timer > 240) {
        if (number == 2) { // 最終ステージをクリア
          score += ship.hp * 100; // 残りHPのボーナス
          changeScene(CLEAR);
          saveHighScore();
        }
        else { // 次のステージへ
          number++;
          start();
          playBgm(bgmStage);
        }
      }
    }
  }

  // ボスを倒したときに呼ばれる
  void bossDefeated() {
    state = CLEARED;
    timer = 0;
    ship.heal(30);
  }

  // 敵の出現を予約する
  void reserve(int delay, int type, float x, float param) {
    queue.add(new Spawn(delay, type, x, param));
  }

  // 編隊を出す
  void launchWave(int id) {
    if (id == 1) {        // ドローンが横一列に5機
      for (int i=0; i<5; i++) reserve(i*8, 0, 80 + i*80, 0);
    }
    else if (id == 2) {   // ウィーバーが左側に5機，連なって降りてくる
      for (int i=0; i<5; i++) reserve(i*28, 1, 150, 90);
    }
    else if (id == 3) {   // ウィーバーが右側に5機
      for (int i=0; i<5; i++) reserve(i*28, 1, 330, -90);
    }
    else if (id == 4) {   // ガンナー2機と，あとからドローン3機
      reserve(0, 2, 110, 150);
      reserve(0, 2, 370, 150);
      for (int i=0; i<3; i++) reserve(90 + i*20, 0, 160 + i*80, 0);
    }
    else if (id == 5) {   // ドローン7機がV字に並ぶ
      for (int i=0; i<7; i++) reserve(abs(i-3)*14, 0, 240 + (i-3)*58, 0);
    }
    else if (id == 6) {   // ウィーバーが両側から，中央にガンナー
      for (int i=0; i<4; i++) {
        reserve(i*30, 1, 110, 70);
        reserve(i*30 + 15, 1, 370, -70);
      }
      reserve(40, 2, 240, 120);
    }
    else if (id == 7) {   // ガンナー4機
      for (int i=0; i<4; i++) reserve(i*25, 2, 90 + i*100, 110 + (i%2)*70);
    }
    else if (id == 8) {   // ドローン12機が雨のように降る
      for (int i=0; i<12; i++) reserve(i*14, 0, random(40, width-40), random(-0.6, 0.6));
    }
  }

  // ステージ開始・警報・クリアの文字を描く
  void displayBanner() {
    if (scene != PLAY) return;
    pushStyle();
    textAlign(CENTER, CENTER);

    if (state == WAVES && total < 130) {
      // ステージ開始：文字がふわっと現れて消える
      float a = 255 * min(1, total / 20.0) * min(1, (130 - total) / 30.0);
      fill(80, 240, 255, a);
      textSize(16);
      text("STAGE " + (number + 1), width/2, height/2 - 46);
      fill(255, a);
      textSize(38);
      text(stageNames[number], width/2, height/2 - 10);
      stroke(80, 240, 255, a);
      strokeWeight(2);
      float w = 150 * min(1, total / 30.0);
      line(width/2 - w, height/2 + 22, width/2 + w, height/2 + 22);
    }
    else if (state == WARNING) {
      // 警報：赤い帯と文字を点滅させる
      float blink = 0.5 + 0.5 * sin(timer * 0.25);
      noStroke();
      fill(255, 30, 60, 50 + 70 * blink);
      rect(0, height/2 - 70, width, 110);
      fill(255, 60, 90, 255);
      rect(0, height/2 - 70, width, 3);
      rect(0, height/2 + 37, width, 3);
      fill(255, 230, 235, 140 + 115 * blink);
      textSize(52);
      text("WARNING", width/2, height/2 - 30);
      textSize(15);
      text("A HUGE ENEMY  " + bossNames[number] + "  IS APPROACHING", width/2, height/2 + 14);
    }
    else if (state == CLEARED && timer > 40) {
      float a = 255 * min(1, (timer - 40) / 20.0);
      fill(255, 225, 90, a);
      textSize(40);
      text("STAGE CLEAR", width/2, height/2 - 20);
      fill(255, a);
      textSize(15);
      text("SHIELD REPAIRED", width/2, height/2 + 20);
    }
    popStyle();
  }
}
