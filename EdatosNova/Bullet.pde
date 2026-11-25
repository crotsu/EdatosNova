//--------
// 敵の弾
//--------

class Bullet {
  float x, y;           // 弾のxy座標
  float speedX, speedY; // 弾のx,y軸方向の移動速度
  int kind;             // 弾の種類．0:ピンク，1:水色（小さくて速い），2:大きいオレンジ
  float radius;         // 当たり判定の半径
  int damage;           // 弾が戦闘機に与えるダメージ
  boolean alive;        // 弾が残っているかどうか
  boolean grazed;       // もうかすったかどうか（1つの弾でかすりボーナスは1回だけ）

  // コンストラクタ．(bx, by)から，angleの向きへspeedの速さで飛ぶ
  Bullet(float bx, float by, float angle, float speed, int k) {
    alive = true;
    grazed = false;
    x = bx;
    y = by;
    speedX = speed * cos(angle);
    speedY = speed * sin(angle);
    kind = k;
    if (kind == 0)      { radius = 5; damage = 20; }
    else if (kind == 1) { radius = 4; damage = 15; }
    else                { radius = 9; damage = 30; }
  }

  // 弾の移動と，戦闘機との当たり判定
  void update() {
    x = x + speedX;
    y = y + speedY;

    if (ship.alive) {
      float d = dist(ship.x, ship.y, x, y);
      if (d < ship.hitRadius + radius) {
        // 戦闘機に当たった（無敵の間は弾が消えるだけ）
        ship.hit(damage);
        alive = false;
      }
      else if (d < radius + 26 && grazed == false && ship.invincible == 0) {
        // かすり：ぎりぎりでよけると，ボムのゲージと得点が少し増える
        grazed = true;
        addBombGauge(1.5);
        score += 10 * comboRate();
        explosions.add(new Explosion((x + ship.x) / 2, (y + ship.y) / 2, 0.15));
      }
    }
    // 画面の外に出たら消える
    if (x < -30 || x > width+30 || y < -30 || y > height+30) {
      alive = false;
    }
  }

  // 弾の表示
  void display() {
    image(bulletImg[kind], x, y);
  }
}
