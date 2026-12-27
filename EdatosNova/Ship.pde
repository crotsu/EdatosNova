//---------------
// 戦闘機（自機）
//---------------

class Ship {
  float x, y;           // 戦闘機のxy座標
  int hp;               // 戦闘機のHP
  int maxHp;            // 戦闘機の最大HP
  boolean alive;        // 戦闘機が生きているかどうか
  float hitRadius;      // 当たり判定の半径．見た目よりずっと小さいので，弾のすき間をすり抜けられる
  int invincible;       // 無敵の残り時間（フレーム数）．被弾した直後は少しの間ダメージを受けない
  int level;            // レーザーの強さ．0:1本，1:2本，2:4本，3:7本
  int interval;         // レーザーの発射間隔．値が小さいほど連写できる
  int shotCount;        // レーザーを発射してからの経過フレーム数
  int homingInterval;   // ホーミングレーザーの発射間隔（フレーム数）
  int homingCount;      // ホーミングレーザーを発射してからの経過フレーム数
  float tilt;           // 左右に動いたときの傾き
  int age;              // 経過フレーム数（炎のゆらぎに使う）

  // コンストラクタ(データ作成時に1度だけ行う)
  Ship() {
    alive = true;
    maxHp = hp = 100;
    x = width/2;      // 戦闘機の初期出現位置．x軸方向は真ん中
    y = 4*height/5;   // y軸方向は上から4/5のところ
    hitRadius = 4;
    invincible = 0;
    level = 0;
    interval = 5;
    shotCount = 0;
    homingInterval = 80;
    homingCount = homingInterval;
    tilt = 0;
    age = 0;
  }

  // 戦闘機の移動．マウスの位置(mx, my)へなめらかに近づく
  void update(float mx, float my) {
    if (testMode) { mx = testX; my = testY; }

    // マウスまでの距離の35%ずつ近づく．遠いほど速く，近いほどゆっくりになる
    move((mx - x) * 0.35, (my - y) * 0.35);
  }

  void updateFromStick(float sx, float sy) {
    move(sx * 8, sy * 8);
  }

  void move(float dx, float dy) {
    age++;
    if (invincible > 0) invincible--;
    if (alive == false) return;

    // ただし1フレームに動ける距離は16まで
    float d = mag(dx, dy);
    if (d > 16) {
      dx = dx * 16 / d;
      dy = dy * 16 / d;
    }
    x = constrain(x + dx, 16, width - 16);
    y = constrain(y + dy, 30, height - 30);
    tilt = lerp(tilt, constrain(dx * 0.03, -0.25, 0.25), 0.2);
  }

  // レベルに応じてレーザーを発射
  void shoot() {
    if (level == 0) {
      lasers.add(new Laser(x, y, 0));
    }
    else if (level == 1) {
      lasers.add(new Laser(x-9, y, 0));
      lasers.add(new Laser(x+9, y, 0));
    }
    else if (level == 2) {
      lasers.add(new Laser(x-9, y, 0));
      lasers.add(new Laser(x+9, y, 0));
      lasers.add(new Laser(x-16, y+6, -0.13));
      lasers.add(new Laser(x+16, y+6,  0.13));
    }
    else {
      lasers.add(new Laser(x, y-6, 0));
      lasers.add(new Laser(x-11, y, 0));
      lasers.add(new Laser(x+11, y, 0));
      lasers.add(new Laser(x-16, y+6, -0.13));
      lasers.add(new Laser(x+16, y+6,  0.13));
      lasers.add(new Laser(x-20, y+10, -0.30));
      lasers.add(new Laser(x+20, y+10,  0.30));
    }
    if (age % 2 == 0) playSound(shotSound); // 音が多すぎないように，2回に1回だけ鳴らす
  }

  // ホーミングレーザーを発射（機体の下へ扇状に4発出し，そこから敵へ向かう）
  void shootHoming() {
    homingLasers.add(new HomingLaser(x, y, -4.5, 2.5));
    homingLasers.add(new HomingLaser(x, y, -1.8, 4.2));
    homingLasers.add(new HomingLaser(x, y,  1.8, 4.2));
    homingLasers.add(new HomingLaser(x, y,  4.5, 2.5));
    playSound(homingSound);
  }

  // ダメージを受ける
  void hit(int damage) {
    if (alive == false || invincible > 0) return;
    hp -= damage;
    invincible = 90; // 1.5秒間は無敵
    combo = 0;       // コンボは切れる
    comboTimer = 0;
    shake = 14;
    flash = 90;
    playSound(damageSound);
    explosions.add(new Explosion(x, y, 0.6));
    if (hp <= 0) {
      hp = 0;
      alive = false;
      explosions.add(new Explosion(x, y, 3.0));
      shake = 26;
      playSound(bigExplosionSound);
    }
  }

  // パワーアップ
  void powerUp() {
    if (level < 3) {
      level++;
      popups.add(new Popup("POWER UP!", x, y - 30, color(255, 220, 60)));
    }
    else { // もう最大なら，代わりに得点
      score += 1000;
      popups.add(new Popup("+1000", x, y - 30, color(255, 220, 60)));
    }
  }

  // 回復
  void heal(int amount) {
    hp = min(maxHp, hp + amount);
    popups.add(new Popup("REPAIR", x, y - 30, color(90, 255, 150)));
  }

  // 戦闘機の表示
  void display() {
    if (alive == false) return;
    // 無敵の間は点滅させる
    if (invincible > 0 && (invincible / 4) % 2 == 0) return;

    pushMatrix();
    translate(x, y);
    rotate(tilt);

    // エンジンの炎（ゆらゆら伸び縮みさせる）
    float flame = 14 + 6 * sin(age * 0.9) + random(4);
    noStroke();
    blendMode(ADD); // 色を足し合わせて描く．重なったところが明るくなり，光って見える
    fill(40, 140, 255, 110);
    ellipse(-11, 30 + flame/2, 9, flame + 8);
    ellipse( 11, 30 + flame/2, 9, flame + 8);
    fill(190, 250, 255, 220);
    ellipse(-11, 29 + flame/4, 4, flame/2 + 4);
    ellipse( 11, 29 + flame/4, 4, flame/2 + 4);
    blendMode(BLEND); // 普通の描き方に戻す

    image(shipImg, 0, 0);
    popMatrix();

    // 当たり判定の位置を示す光る点
    noStroke();
    fill(255, 60, 160, 200);
    ellipse(x, y, hitRadius*2 + 5, hitRadius*2 + 5);
    fill(255);
    ellipse(x, y, hitRadius*2 - 1, hitRadius*2 - 1);
  }
}
