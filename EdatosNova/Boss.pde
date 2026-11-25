//-------------------------------------------------------------
// ボス（敵の一種なので，Enemyを元にして作る）
//   kind 0 VANGUARD  … 翼の砲から扇状に撃つ
//   kind 1 HYDRA     … 左右のポッドから渦巻き状に撃つ
//   kind 2 NOVA CORE … 回転しながら花のような弾幕を撃つ
// HPが半分になると攻撃が激しくなる（第2形態）．
//-------------------------------------------------------------

String[] bossNames = { "VANGUARD", "HYDRA", "NOVA CORE" };

class Boss extends Enemy {
  int kind;          // ボスの種類
  boolean entering;  // 登場中かどうか．登場中は攻撃が効かない
  int dying;         // 倒されてからの経過フレーム数（0なら倒されていない）．爆発しながら消えていく
  int phase;         // 0:第1形態，1:第2形態
  int t;             // 登場が終わってからの経過フレーム数
  float spiral;      // 渦巻き弾の今の角度
  float hitW, hitH;  // 当たり判定（横長のだ円）の横と縦の半径
  float moveRange;   // 左右に動く幅

  Boss(int k) {
    super(3, width/2, -170, 0);
    kind = k;
    entering = true;
    dying = 0;
    phase = 0;
    t = 0;
    spiral = 0;
    if (kind == 0)      { hp = 5000;  hitW = 125; hitH = 55; moveRange = 90;  points = 10000; }
    else if (kind == 1) { hp = 7500;  hitW = 130; hitH = 70; moveRange = 80;  points = 20000; }
    else                { hp = 10000; hitW = 95;  hitH = 95; moveRange = 60;  points = 30000; }
    maxHp = hp;
    radius = hitH;
  }

  void update() {
    age++;
    if (flashCount > 0) flashCount--;

    // 倒されたあと：あちこちで小さな爆発を起こし，最後に大爆発して消える
    if (dying > 0) {
      dying++;
      y = y + 0.3;
      if (dying % 7 == 0) {
        explosions.add(new Explosion(x + random(-hitW, hitW), y + random(-hitH, hitH), random(0.8, 1.6)));
        shake = max(shake, 8);
      }
      if (dying % 21 == 0) playSound(explosionSound);
      if (dying > 110) {
        explosions.add(new Explosion(x, y, 5.0));
        shake = 30;
        flash = 230;
        playSound(bigExplosionSound);
        items.add(new Item(x - 30, y, 0));
        items.add(new Item(x + 30, y, 1));
        alive = false;
        boss = null;
        stage.bossDefeated();
      }
      return;
    }

    // 登場中：画面の上からゆっくり降りてくる
    if (entering) {
      y = lerp(y, 150, 0.03);
      if (y > 145) entering = false;
      return;
    }

    // 左右にゆっくり動く
    t++;
    x = width/2 + moveRange * sin(t * 0.013);
    y = 150 + 14 * sin(t * 0.027);

    // HPが半分になったら第2形態へ．仕切り直しとして，今ある弾を消す
    if (phase == 0 && hp < maxHp / 2) {
      phase = 1;
      clearBullets();
      explosions.add(new Explosion(x, y, 2.5));
      shake = 16;
      playSound(explosionSound);
    }

    fire();

    if (ship.alive && hits(ship.x, ship.y, ship.hitRadius)) {
      ship.hit(25);
    }
  }

  // ボスの攻撃．t（経過フレーム数）を割った余りを使って，一定の間隔で撃つ
  void fire() {
    if (ship.alive == false) return;

    if (kind == 0) {
      // 翼の砲（左右）から，戦闘機を狙って3方向に撃つ
      int interval = (phase == 0) ? 50 : 40;
      if (t % interval == 0) {
        fireAimed(x - 118, y + 14, 3, 0.20, 3.0, 0);
        fireAimed(x + 118, y + 14, 3, 0.20, 3.0, 0);
      }
      // 中央から，大きな弾を5方向に撃つ
      if (t % 90 == 45) {
        fireAimed(x, y + 40, 5, 0.28, 2.6, 2);
      }
      // 第2形態：コアから渦巻き状に撃つ
      if (phase == 1 && t % 6 == 0) {
        spiral += 0.37;
        fireRing(x, y + 6, 2, spiral, 2.6, 1);
      }
    }
    else if (kind == 1) {
      // 左右のポッドから，逆向きの渦巻き
      int interval = (phase == 0) ? 7 : 12;
      if (t % interval == 0) {
        spiral += 0.21;
        bullets.add(new Bullet(x - 92, y + 4, spiral, 2.7, 1));
        bullets.add(new Bullet(x + 92, y + 4, PI - spiral, 2.7, 1));
      }
      if (t % 100 == 0) {
        fireAimed(x, y + 50, 3, 0.30, 3.0, 2);
      }
      // 第2形態：全方向の輪と，速い狙い撃ち
      if (phase == 1) {
        if (t % 48 == 0) {
          fireRing(x, y - 10, 18, t * 0.01, 2.5, 0);
        }
        if (t % 30 == 15) {
          fireAimed(x - 92, y + 4, 1, 0, 4.6, 1);
          fireAimed(x + 92, y + 4, 1, 0, 4.6, 1);
        }
      }
    }
    else {
      if (phase == 0) {
        // 4本の腕の渦巻き．ときどき回る向きが逆になる
        if (t % 7 == 0) {
          float direction = ((t / 260) % 2 == 0) ? 1 : -1;
          spiral += 0.12 * direction;
          fireRing(x, y, 4, spiral, 2.6, 0);
        }
        if (t % 110 == 0) {
          fireRing(x, y, 12, random(TWO_PI), 2.0, 2);
        }
      }
      else {
        // 6本の腕の渦巻き．回る速さをsinで変えると，花のような模様になる
        if (t % 8 == 0) {
          spiral += 0.09 + 0.07 * sin(t * 0.02);
          fireRing(x, y, 6, spiral, 2.7, 0);
        }
        if (t % 75 == 0) {
          fireAimed(x, y, 5, 0.20, 4.2, 1);
        }
        if (t % 140 == 70) {
          fireRing(x, y, 16, random(TWO_PI), 1.8, 2);
        }
      }
    }
  }

  // 登場中と，倒されたあとは攻撃が効かない
  boolean canBeHit() {
    return alive && hp > 0 && entering == false && dying == 0;
  }

  // ボスの当たり判定は，横長のだ円
  boolean hits(float px, float py, float r) {
    float dx = (px - x) / (hitW + r);
    float dy = (py - y) / (hitH + r);
    return dx*dx + dy*dy < 1;
  }

  void damage(int amount) {
    int before = flashCount;
    super.damage(amount);
    // ボスは攻撃を受け続けるので，ずっと白くならないように，ときどきだけ光らせる
    flashCount = (age % 8 == 0) ? 2 : before;
    addBombGauge(0.02); // ボスに当て続けると，ボムのゲージが少しずつたまる
  }

  // 倒されたとき：すぐには消えず，爆発の演出を始める
  void die() {
    dying = 1;
    clearBullets();
    combo++;
    comboTimer = 300;
    int gain = points * comboRate();
    score += gain;
    popups.add(new Popup("+" + gain, x, y, color(255, 230, 90)));
  }

  void display() {
    pushMatrix();
    translate(x, y);
    if (kind == 2) rotate(age * 0.006); // 最終ボスはゆっくり回る
    if (flashCount > 0 || (dying > 0 && dying % 6 < 2)) {
      image(bossFlashImg[kind], 0, 0);
    }
    else {
      image(bossImg[kind], 0, 0);
    }
    popMatrix();

    // コアの光を脈打たせる．第2形態では赤く速くなる
    float coreY = (kind == 0) ? 6 : (kind == 1) ? -10 : 0;
    float pulse = 0.5 + 0.5 * sin(age * (phase == 0 ? 0.08 : 0.25));
    noStroke();
    blendMode(ADD);
    if (phase == 0) fill(255, 120, 180, 50 + 60 * pulse);
    else            fill(255, 60, 40, 80 + 90 * pulse);
    ellipse(x, y + coreY, 44 + 22 * pulse, 44 + 22 * pulse);
    blendMode(BLEND);
  }
}

// 敵の弾を全て消して，小さな火花にする
void clearBullets() {
  for (Bullet bullet : bullets) {
    explosions.add(new Explosion(bullet.x, bullet.y, 0.25));
  }
  bullets.clear();
}
