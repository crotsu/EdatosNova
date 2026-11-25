//-------------------------------------------------------------
// 敵
//   type 0 ドローン  … まっすぐ降りてきて，戦闘機を狙って撃つ
//   type 1 ウィーバー … 左右に蛇行しながら降りてきて，真下に撃つ
//   type 2 ガンナー  … 画面の上の方で止まり，3方向に撃ち続ける．硬い
//   type 3 ボス      … Boss.pde を見てね
//-------------------------------------------------------------

class Enemy {
  float x, y;           // 敵のxy座標
  float speedX, speedY; // 敵のx,y軸方向の移動速度
  int type;             // 敵の種類
  int hp, maxHp;        // 敵のHP
  float radius;         // 当たり判定の半径
  int points;           // 倒したときの得点
  boolean alive;        // 敵が残っているかどうか
  int age;              // 出現してからの経過フレーム数
  int flashCount;       // 攻撃を受けて白く光る残り時間（フレーム数）
  int fireCount;        // 弾を撃ってからの経過フレーム数
  int fireInterval;     // 弾を撃つ間隔（フレーム数）
  float baseX, swing;   // ウィーバー用：蛇行の中心のx座標と，振れ幅
  float targetY;        // ガンナー用：止まる位置のy座標

  // コンストラクタ．(ex, ey)に種類tの敵を出す．paramの意味は種類によって違う
  Enemy(int t, float ex, float ey, float param) {
    type = t;
    x = ex;
    y = ey;
    alive = true;
    age = 0;
    flashCount = 0;
    int level = stage.number; // ステージが進むほど，敵が強くなる

    if (type == 0) {        // ドローン：paramは横方向の速度
      hp = 30;
      radius = 20;
      points = 100;
      speedX = param;
      speedY = 2.4 + 0.3 * level;
      fireInterval = 110 - 15 * level;
    }
    else if (type == 1) {   // ウィーバー：paramは蛇行の振れ幅
      hp = 40;
      radius = 22;
      points = 150;
      baseX = ex;
      swing = param;
      speedY = 1.7;
      fireInterval = 75 - 10 * level;
    }
    else if (type == 2) {   // ガンナー：paramは止まる位置のy座標
      hp = 160;
      radius = 28;
      points = 400;
      targetY = param;
      speedY = 0;
      fireInterval = 85 - 10 * level;
    }
    maxHp = hp;
    fireCount = (int)random(fireInterval); // 敵ごとに撃つタイミングをずらす
  }

  // 敵の移動と攻撃
  void update() {
    age++;
    if (flashCount > 0) flashCount--;
    move();
    fire();

    // 戦闘機との体当たり
    if (ship.alive && hits(ship.x, ship.y, ship.hitRadius + 4)) {
      ship.hit(25);
    }
    // 画面の外に出たら消える
    if (x < -80 || x > width+80 || y > height+60) {
      alive = false;
    }
  }

  // 敵の移動
  void move() {
    if (type == 0) {
      x = x + speedX;
      y = y + speedY;
    }
    else if (type == 1) {
      y = y + speedY;
      x = baseX + swing * sin(age * 0.045); // sinを使うと，左右に行ったり来たりする
    }
    else if (type == 2) {
      if (age < 420) {
        y = lerp(y, targetY, 0.04); // 止まる位置までの距離の4%ずつ近づく
      }
      else { // 7秒たったら，加速しながら下へ去っていく
        speedY = speedY + 0.08;
        y = y + speedY;
      }
    }
  }

  // 敵の攻撃
  void fire() {
    fireCount++;
    if (fireCount < fireInterval) return;
    int level = stage.number;

    if (type == 0 && y > 0 && y < height * 0.55) { // 下まで来たらもう撃たない（よけられないので）
      fireAimed(x, y + 14, 1, 0, 2.8 + 0.4 * level, 0);
      fireCount = 0;
    }
    else if (type == 1 && y > 0 && y < height * 0.6) {
      bullets.add(new Bullet(x, y + 10, HALF_PI, 3.4 + 0.4 * level, 1)); // HALF_PI（90度）は真下
      fireCount = 0;
    }
    else if (type == 2 && age > 60 && age < 420) {
      fireAimed(x, y + 22, 3, 0.22, 2.6 + 0.4 * level, 0);
      fireCount = 0;
    }
  }

  // 攻撃が効く状態かどうか
  boolean canBeHit() {
    return alive && hp > 0 && y > -radius;
  }

  // 点(px, py)を中心とする半径rの円が，この敵に当たっているかどうか
  boolean hits(float px, float py, float r) {
    return dist(x, y, px, py) < radius + r;
  }

  // ダメージを受ける
  void damage(int amount) {
    if (canBeHit() == false) return;
    hp = hp - amount;
    flashCount = 3;
    if (hp <= 0) {
      hp = 0;
      die();
    }
  }

  // 倒されたとき
  void die() {
    alive = false;
    enemyKilled(this);
  }

  // 敵の表示
  void display() {
    if (flashCount > 0) {
      image(enemyFlashImg[type], x, y); // 攻撃を受けた瞬間は白く光らせる
    }
    else {
      image(enemyImg[type], x, y);
    }
  }
}

//-------------------------------------------------------------
// 攻撃を受けたときに表示する，真っ白な画像
//-------------------------------------------------------------
PImage[] enemyFlashImg = new PImage[3];
PImage[] bossFlashImg  = new PImage[3];

void makeFlashImages() {
  for (int i=0; i<3; i++) {
    enemyFlashImg[i] = whiteCopy(enemyImg[i]);
    bossFlashImg[i]  = whiteCopy(bossImg[i]);
  }
}

// 画像の形はそのままで，色だけを全て白にした画像を作る
PImage whiteCopy(PImage src) {
  PImage img = src.copy();
  img.loadPixels();
  for (int i=0; i<img.pixels.length; i++) {
    float a = alpha(img.pixels[i]);     // 元の画像の不透明度
    img.pixels[i] = color(255, 255, 255, a * 0.85);
  }
  img.updatePixels();
  return img;
}
