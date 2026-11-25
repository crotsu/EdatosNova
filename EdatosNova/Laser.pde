//------------------
// 戦闘機のレーザー
//------------------

class Laser {
  float x, y;           // レーザーのxy座標
  float speedX, speedY; // レーザーのx,y軸方向の移動速度
  float angle;          // 真上から何ラジアン傾いているか
  boolean alive;        // レーザーが残っているかどうか
  int damage;           // レーザーが敵に与えるダメージ

  // コンストラクタ．(sx, sy)から，真上からangleだけ傾いた向きに飛ぶ
  Laser(float sx, float sy, float a) {
    alive = true;
    x = sx;
    y = sy - 24; // 機体の先から出ているように見せるため，上にずらす
    angle = a;
    speedX = 17 * sin(a);
    speedY = -17 * cos(a);
    damage = 10;
  }

  // レーザーの移動と，敵との当たり判定
  void update() {
    x = x + speedX;
    y = y + speedY;

    for (int i=0; i<enemies.size(); i++) {
      Enemy enemy = enemies.get(i);
      // レーザーが生きていて，敵に攻撃が効く状態で，かつ敵との距離が近ければ当たり
      if (alive && enemy.canBeHit() && enemy.hits(x, y, 6)) {
        enemy.damage(damage);
        alive = false; // 敵に当たったレーザーは消える
        explosions.add(new Explosion(x, y - 8, 0.18)); // 当たったところに小さな火花
      }
    }
    // 画面の外に出たら消える
    if (x < -30 || x > width+30 || y < -40) {
      alive = false;
    }
  }

  // レーザーの表示
  void display() {
    if (angle == 0) {
      image(laserImg, x, y);
    }
    else { // 傾いたレーザーは，画像を回して描く
      pushMatrix();
      translate(x, y);
      rotate(angle);
      image(laserImg, 0, 0);
      popMatrix();
    }
  }
}
