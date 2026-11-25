//-------------------------------------------------------------
// 演出：爆発，アイテム，浮かび上がる文字
//-------------------------------------------------------------

//-------------------------------------------------------------
// 爆発
// 「白い閃光」「火の玉」「広がる衝撃波の輪」「飛び散る火花」を重ねて描く．
// sizeで大きさを変えられる．0.5未満のときは火花だけの小さなものになる．
// （描くときは，displayWorldで色を足し合わせる描き方にしている）
//-------------------------------------------------------------
class Explosion {
  float x, y;      // 爆発の中心座標
  float size;      // 爆発の大きさ（1がふつうの敵）
  int age;         // 爆発してからの経過フレーム数
  int lifeTime;    // 爆発が続く時間（フレーム数）
  boolean alive;   // 爆発が続いているかどうか
  int sparkCount;  // 火花の数
  float[] sparkX, sparkY;           // 火花の座標
  float[] sparkSpeedX, sparkSpeedY; // 火花の速度

  Explosion(float ex, float ey, float s) {
    x = ex;
    y = ey;
    size = s;
    age = 0;
    alive = true;
    lifeTime = (int)(18 + 22 * min(size, 2.5));

    // 火花を作る．向きと速さをランダムにして，四方八方に飛び散らせる
    sparkCount = constrain((int)(26 * size), 3, 80);
    sparkX = new float[sparkCount];
    sparkY = new float[sparkCount];
    sparkSpeedX = new float[sparkCount];
    sparkSpeedY = new float[sparkCount];
    for (int i=0; i<sparkCount; i++) {
      float angle = random(TWO_PI);                           // 飛ぶ向き
      float speed = random(1.5, 7) * (0.6 + 0.5 * min(size, 3)); // 飛ぶ速さ
      sparkX[i] = x;
      sparkY[i] = y;
      sparkSpeedX[i] = speed * cos(angle);
      sparkSpeedY[i] = speed * sin(angle);
    }
  }

  void update() {
    age++;
    for (int i=0; i<sparkCount; i++) {
      sparkX[i] += sparkSpeedX[i];
      sparkY[i] += sparkSpeedY[i];
      sparkSpeedX[i] *= 0.93; // 空気の抵抗でだんだん遅くなる
      sparkSpeedY[i] *= 0.93;
    }
    if (age >= lifeTime) alive = false;
  }

  void display() {
    float t = (float)age / lifeTime; // 爆発の進み具合．0（始まり）から1（終わり）

    if (size >= 0.5) {
      noStroke();
      // 白い閃光：最初の一瞬だけ
      if (t < 0.25) {
        fill(255, 255, 255, 230 * (1 - t / 0.25));
        ellipse(x, y, 90 * size, 90 * size);
      }
      // 火の玉：広がりながら，黄色から赤へ変わって消える
      float r = 70 * min(size, 2.5) * sqrt(t);
      fill(255, 200 - 150 * t, 60 - 40 * t, 190 * (1 - t));
      ellipse(x, y, r, r);
      fill(255, 240, 200, 160 * (1 - t) * (1 - t));
      ellipse(x, y, r * 0.5, r * 0.5);
      // 衝撃波の輪：だんだん広がって薄くなる
      noFill();
      stroke(110, 210, 255, 220 * (1 - t));
      strokeWeight(max(1, 5 * (1 - t) * min(size, 3)));
      float ring = 170 * size * (1 - (1 - t) * (1 - t));
      ellipse(x, y, ring, ring);
    }

    // 火花：短い線で描く．だんだん赤く，薄くなる
    stroke(255, 230 - 150 * t, 120 - 100 * t, 255 * (1 - t));
    strokeWeight(size < 0.5 ? 1.5 : 2);
    for (int i=0; i<sparkCount; i++) {
      line(sparkX[i], sparkY[i], sparkX[i] - sparkSpeedX[i] * 2, sparkY[i] - sparkSpeedY[i] * 2);
    }
    noStroke();
  }
}

//-------------------------------------------------------------
// アイテム
//   kind 0 … パワーアップ（レーザーが強くなる）
//   kind 1 … 回復（HPが30回復する）
// 近づくと戦闘機に吸い寄せられる．
//-------------------------------------------------------------
class Item {
  float x, y;     // アイテムのxy座標
  float speedY;   // y軸方向の移動速度
  int kind;       // アイテムの種類
  int age;        // 出現してからの経過フレーム数
  boolean alive;  // アイテムが残っているかどうか

  Item(float ix, float iy, int k) {
    x = constrain(ix, 30, width - 30);
    y = iy;
    kind = k;
    speedY = -2.5; // 最初は少し上に跳ねる
    age = 0;
    alive = true;
  }

  void update() {
    age++;
    speedY = min(speedY + 0.08, 2.2); // だんだん下向きに加速して，一定の速さで落ちる
    y = y + speedY;

    if (ship.alive) {
      float d = dist(ship.x, ship.y, x, y);
      if (d < 28) { // 取った
        if (kind == 0) ship.powerUp();
        else           ship.heal(30);
        playSound(itemSound);
        alive = false;
      }
      else if (d < 110) { // 近くにあると，戦闘機に吸い寄せられる
        x = x + (ship.x - x) / d * 7;
        y = y + (ship.y - y) / d * 7;
      }
    }
    if (y > height + 40) alive = false;
  }

  void display() {
    pushMatrix();
    translate(x, y);
    scale(1.0 + 0.12 * sin(age * 0.2)); // 大きさを脈打たせて目立たせる
    image(itemImg[kind], 0, 0);
    popMatrix();
  }
}

//-------------------------------------------------------------
// 浮かび上がって消える文字（得点など）
//-------------------------------------------------------------
class Popup {
  String message;
  float x, y;
  color c;
  int age;
  boolean alive;

  Popup(String m, float px, float py, color pc) {
    message = m;
    x = constrain(px, 40, width - 40);
    y = py;
    c = pc;
    age = 0;
    alive = true;
  }

  void update() {
    age++;
    y = y - 0.9;
    if (age > 50) alive = false;
  }

  void display() {
    pushStyle();
    textAlign(CENTER, CENTER);
    textSize(15);
    fill(c, 255 * min(1, (50 - age) / 20.0));
    text(message, x, y);
    popStyle();
  }
}
