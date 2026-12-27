//------------------------------------------------------------
// EDATOS NOVA
// 体験入学用シューティングゲーム「Edatos Second」を元にした新作．
//
// 操作方法
//   マウス移動      … 戦闘機を動かす
//   左ボタン / Z    … レーザー（押しっぱなしで連射）
//   H               … ホーミングレーザー
//   右ボタン / SPACE … ボム（BOMBゲージが満タンのとき）
//   P               … 一時停止
//------------------------------------------------------------

// 場面の番号
final int TITLE    = 0; // オープニング画面
final int PLAY     = 1; // ゲーム中
final int GAMEOVER = 2; // ゲームオーバー
final int CLEAR    = 3; // 全ステージクリア
int scene = TITLE;      // 今の場面

// 主要なデータ宣言
Background background;               // 背景（星雲と星）
Ship ship;                           // 戦闘機
Stage stage;                         // ステージの進行（敵をいつ出すか）
Boss boss;                           // 戦っているボス（いないときはnull）
ArrayList<Enemy> enemies;            // 敵（ボスもこの中に入る）
ArrayList<Bullet> bullets;           // 敵の弾
ArrayList<Laser> lasers;             // 戦闘機のレーザー
ArrayList<HomingLaser> homingLasers; // 戦闘機のホーミングレーザー
ArrayList<Explosion> explosions;     // 爆発
ArrayList<Item> items;               // アイテム
ArrayList<Popup> popups;             // 得点などの浮かび上がる文字

int score = 0;         // スコア
int highScore = 0;     // ハイスコア（ファイルに保存する）
int combo = 0;         // 連続で倒した数
int comboTimer = 0;    // コンボが続く残り時間（フレーム数）．0になるとコンボが切れる
int killCount = 0;     // 倒した敵の数（パワーアップアイテムを出すタイミングに使う）
float bombGauge = 0;   // ボムのゲージ．100で満タン
float shake = 0;       // 画面の揺れの大きさ
float flash = 0;       // 画面全体が白く光る強さ（0から255）
int sceneTimer = 0;    // 今の場面になってからの経過フレーム数
boolean paused = false;// 一時停止中かどうか

// キーが押されているかどうか（keyは最後に押したキーしか分からないので，自分で覚えておく）
boolean keyShot = false, keyHoming = false, keyBomb = false;

Gamepad gamepad;
Gamepad.State pad = Gamepad.State.NONE;
boolean padMenuWasPressed = false;
boolean moveWithGamepad = false;
int lastMouseX, lastMouseY;

// 画像（setupで1度だけ読み込んで使い回す）
PImage shipImg, laserImg, backgroundImg;
PImage[] enemyImg  = new PImage[3]; // 敵の画像．0:ドローン，1:ウィーバー，2:ガンナー
PImage[] bossImg   = new PImage[3]; // ボスの画像
PImage[] bulletImg = new PImage[3]; // 敵の弾の画像．0:ピンク，1:水色，2:大きいオレンジ
PImage[] itemImg   = new PImage[2]; // アイテムの画像．0:パワーアップ，1:回復

// 動作確認用：環境変数 NOVA_TEST を設定して起動すると，自動操縦で早送りして画面を保存する
String testDir = System.getenv("NOVA_TEST");
boolean testMode = (testDir != null);

//-------------------------------
// ゲーム起動時に１度だけ実行する
//-------------------------------
void setup() {
  size(480, 720);
  pixelDensity(1);   // 高解像度画面でも1倍で描画する（速く描くため）
  frameRate(60);
  imageMode(CENTER); // 画像座標の指定方法を中心に設定

  // 画像を読み込む
  shipImg       = loadImage("ship.png");
  laserImg      = loadImage("shot.png");
  backgroundImg = loadImage("background.png");
  enemyImg[0]   = loadImage("enemy_drone.png");
  enemyImg[1]   = loadImage("enemy_weaver.png");
  enemyImg[2]   = loadImage("enemy_gunner.png");
  bossImg[0]    = loadImage("boss1.png");
  bossImg[1]    = loadImage("boss2.png");
  bossImg[2]    = loadImage("boss3.png");
  bulletImg[0]  = loadImage("bullet_pink.png");
  bulletImg[1]  = loadImage("bullet_cyan.png");
  bulletImg[2]  = loadImage("bullet_big.png");
  itemImg[0]    = loadImage("item_power.png");
  itemImg[1]    = loadImage("item_heal.png");

  makeFlashImages(); // 敵が攻撃を受けたときに白く光る画像を作る

  textFont(createFont(chooseFont(), 48, true));

  background = new Background();
  loadHighScore();
  resetGame();
  if (testMode == false) {
    startSound(); // 音を読み込んで，BGMを流し始める
    startGamepad();
  }
}

//------------------------------------------------------------
// 文字のフォントを選ぶ．候補を順に調べて，このパソコンに入っている最初のものを使う
//------------------------------------------------------------
String chooseFont() {
  String[] wanted = { "AvenirNext-Bold", "HelveticaNeue-Bold", "Arial-BoldMT", "Arial Bold", "DejaVu Sans Bold" };
  String[] installed = PFont.list();
  for (String w : wanted) {
    for (String name : installed) {
      if (name.equals(w)) return w;
    }
  }
  return "SansSerif"; // どれも無ければ，標準のフォント
}

//------------------------------------------------------------
// ゲームを初期状態にする（起動時と，再スタート時に実行する）
//------------------------------------------------------------
void resetGame() {
  ship = new Ship();
  stage = new Stage();
  boss = null;
  enemies = new ArrayList<Enemy>();
  bullets = new ArrayList<Bullet>();
  lasers  = new ArrayList<Laser>();
  homingLasers = new ArrayList<HomingLaser>();
  explosions = new ArrayList<Explosion>();
  items = new ArrayList<Item>();
  popups = new ArrayList<Popup>();
  score = 0;
  combo = 0;
  comboTimer = 0;
  killCount = 0;
  bombGauge = 50; // 最初から半分たまっている
  shake = 0;
  flash = 0;
  paused = false;
  moveWithGamepad = false;
}

// 場面を切り替える
void changeScene(int next) {
  scene = next;
  sceneTimer = 0;
}

//-------------------------------------------
// ゲーム実行時に１秒間に60回画面が更新される
//-------------------------------------------
void draw() {
  // 1. 動かす
  updateGamepad();
  int steps = testMode ? 6 : 1; // 動作確認のときは6倍速
  for (int i=0; i<steps; i++) {
    if (testMode) autoPilot();
    if (paused == false) {
      update();
    }
  }

  // 2. 描く
  pushMatrix();
  if (shake > 0.5) { // 画面を揺らす（爆発や被弾の迫力を出す）
    translate(random(-shake, shake), random(-shake, shake));
  }
  background.display();
  if (scene != TITLE) {
    displayWorld();
  }
  popMatrix();

  if (flash > 1) { // ボムなどで画面全体を白く光らせる
    noStroke();
    fill(255, flash);
    rect(0, 0, width, height);
  }

  // 3. 文字やゲージを描く
  if (scene == TITLE) {
    displayTitle();
  }
  else {
    stage.displayBanner();
    displayHUD();
    if (scene == GAMEOVER) displayGameOver();
    if (scene == CLEAR)    displayClear();
    if (paused)            displayPause();
  }

  if (testMode) testCapture();
}

//------------------------------------------------------------
// 全てのものを1フレームぶん動かす
//------------------------------------------------------------
void update() {
  sceneTimer++;
  background.update();
  shake = shake * 0.88; // 揺れと光はだんだん弱くなる
  flash = flash * 0.90;
  if (scene == TITLE) {
    return; // オープニング画面では背景だけ動かす
  }

  if (scene == PLAY) {
    stage.update(); // 敵やボスを出す
    handleInput();  // レーザー・ホーミング・ボムの発射
  }
  if (scene == PLAY && moveWithGamepad) {
    ship.updateFromStick(pad.x, pad.y);
  } else {
    ship.update(mouseX, mouseY);
  }

  // ArrayListから要素を削除するときは，後ろから順番に調べる．
  // 前から調べると，削除した後ろの要素が1つ前に詰められて，次の要素を調べ忘れてしまうため．
  for (int i=enemies.size()-1; i>=0; i--) {
    Enemy enemy = enemies.get(i);
    enemy.update();
    if (enemy.alive == false) enemies.remove(i);
  }
  for (int i=bullets.size()-1; i>=0; i--) {
    Bullet bullet = bullets.get(i);
    bullet.update();
    if (bullet.alive == false) bullets.remove(i);
  }
  for (int i=lasers.size()-1; i>=0; i--) {
    Laser laser = lasers.get(i);
    laser.update();
    if (laser.alive == false) lasers.remove(i);
  }
  for (int i=homingLasers.size()-1; i>=0; i--) {
    HomingLaser homing = homingLasers.get(i);
    homing.update();
    if (homing.alive == false) homingLasers.remove(i);
  }
  for (int i=items.size()-1; i>=0; i--) {
    Item item = items.get(i);
    item.update();
    if (item.alive == false) items.remove(i);
  }
  for (int i=explosions.size()-1; i>=0; i--) {
    Explosion explosion = explosions.get(i);
    explosion.update();
    if (explosion.alive == false) explosions.remove(i);
  }
  for (int i=popups.size()-1; i>=0; i--) {
    Popup popup = popups.get(i);
    popup.update();
    if (popup.alive == false) popups.remove(i);
  }

  // コンボ：一定時間敵を倒さないと切れる
  if (comboTimer > 0) {
    comboTimer--;
    if (comboTimer == 0) combo = 0;
  }

  // 戦闘機がやられたらゲームオーバー
  if (scene == PLAY && ship.alive == false) {
    changeScene(GAMEOVER);
    saveHighScore();
  }
}

//------------------------------------------------------------
// ゲームの世界を描く（奥にあるものから順に描く）
//------------------------------------------------------------
void displayWorld() {
  for (Item item : items)             item.display();
  for (Enemy enemy : enemies)         enemy.display();
  for (Laser laser : lasers)          laser.display();
  for (HomingLaser homing : homingLasers) homing.display();
  ship.display();
  blendMode(ADD); // 爆発は色を足し合わせて描く．重なったところが明るくなり，光って見える
  for (Explosion explosion : explosions)  explosion.display();
  blendMode(BLEND); // 普通の描き方に戻す
  for (Bullet bullet : bullets)       bullet.display(); // 敵の弾は見やすいように一番手前に描く
  for (Popup popup : popups)          popup.display();
}

//------------------------------------------------------------
// レーザー・ホーミングレーザー・ボムの発射
//------------------------------------------------------------
void handleInput() {
  if (ship.alive == false) return;

  // レーザー：押している間，ship.intervalフレームごとに発射する
  boolean shotPressed = (mousePressed && mouseButton == LEFT) || keyShot || pad.shot;
  ship.shotCount++;
  if (shotPressed && ship.shotCount >= ship.interval) {
    ship.shoot();
    ship.shotCount = 0;
  }

  // ホーミングレーザー：一度撃つとship.homingIntervalフレーム待つ
  ship.homingCount++;
  if ((keyHoming || pad.homing) && ship.homingCount >= ship.homingInterval) {
    ship.shootHoming();
    ship.homingCount = 0;
  }

  // ボム：ゲージが満タンのときだけ使える
  boolean bombPressed = (mousePressed && mouseButton == RIGHT) || keyBomb || pad.bomb;
  if (bombPressed && bombGauge >= 100) {
    useBomb();
  }
}

//------------------------------------------------------------
// ボム：敵の弾を全て消し，画面内の敵全てにダメージを与える
//------------------------------------------------------------
void useBomb() {
  bombGauge = 0;
  for (Bullet bullet : bullets) {
    explosions.add(new Explosion(bullet.x, bullet.y, 0.25)); // 消えた弾は小さな火花になる
  }
  bullets.clear();
  for (int i=enemies.size()-1; i>=0; i--) {
    enemies.get(i).damage(400);
  }
  explosions.add(new Explosion(ship.x, ship.y, 5.0));
  ship.invincible = 120; // 使った直後はしばらく無敵
  shake = 22;
  flash = 200;
  playSound(bombSound);
}

//------------------------------------------------------------
// 敵を倒したときの処理（得点，コンボ，アイテム）
//------------------------------------------------------------
void enemyKilled(Enemy enemy) {
  // コンボ：続けて倒すほど倍率が上がる（5体ごとに+1倍，最大8倍）
  combo++;
  comboTimer = 150;
  int gain = enemy.points * comboRate();
  score += gain;
  popups.add(new Popup("+" + gain, enemy.x, enemy.y, color(255, 230, 90)));

  addBombGauge(4);
  killCount++;
  // 10体倒すごとにパワーアップアイテムを出す
  if (killCount % 10 == 0) {
    items.add(new Item(enemy.x, enemy.y, 0));
  }
  // ガンナー（砲台型）は，3回に1回くらい回復アイテムを落とす
  else if (enemy.type == 2 && random(1) < 0.35) {
    items.add(new Item(enemy.x, enemy.y, 1));
  }

  explosions.add(new Explosion(enemy.x, enemy.y, enemy.type == 2 ? 1.5 : 1.0));
  shake = max(shake, 5);
  playSound(explosionSound);
}

// コンボによる得点の倍率
int comboRate() {
  return min(8, 1 + combo / 5);
}

void addBombGauge(float amount) {
  bombGauge = min(100, bombGauge + amount);
}

//------------------------------------------------------------
// 敵の弾を撃つための便利な関数
//------------------------------------------------------------
// 戦闘機を狙って，扇状にcount発撃つ．spreadは弾と弾の間の角度
void fireAimed(float x, float y, int count, float spread, float speed, int kind) {
  float angle = atan2(ship.y - y, ship.x - x); // 戦闘機がいる向き
  for (int i=0; i<count; i++) {
    float a = angle + (i - (count-1) / 2.0) * spread;
    bullets.add(new Bullet(x, y, a, speed, kind));
  }
}

// 全方向に輪のようにcount発撃つ．offsetで輪の向きをずらす
void fireRing(float x, float y, int count, float offset, float speed, int kind) {
  for (int i=0; i<count; i++) {
    bullets.add(new Bullet(x, y, offset + TWO_PI * i / count, speed, kind));
  }
}

//------------------------------------------------------------
// ゲームパッド・マウス・キーボード
//------------------------------------------------------------
void startGamepad() {
  if (platform == LINUX) {
    // Linuxでは，/dev/input/js0 などをJavaだけで読む．補助プログラムは使わない
    gamepad = Gamepad.linux();
    registerMethod("dispose", gamepad);
    return;
  }
  if (platform != MACOS) return;
  File helper = new File(sketchPath("gamepad-macos"));
  if (!helper.canExecute()) return;
  try {
    gamepad = new Gamepad(helper);
    registerMethod("dispose", gamepad);
  } catch (IOException e) {
    println("ゲームパッドを起動できませんでした: " + e.getMessage());
  }
}

void updateGamepad() {
  if (gamepad == null) return;

  Gamepad.State sample = gamepad.state();
  pad = focused ? sample : Gamepad.State.NONE;
  if (pad.menu && !padMenuWasPressed) {
    if (scene == PLAY) paused = !paused;
    else advanceScene();
  }
  padMenuWasPressed = sample.menu;

  // スティックを離すとその場に止まり，マウスを動かすとマウス操作に戻る
  if (!pad.connected || mouseX != lastMouseX || mouseY != lastMouseY) {
    moveWithGamepad = false;
  }
  if (pad.x != 0 || pad.y != 0) moveWithGamepad = true;
  lastMouseX = mouseX;
  lastMouseY = mouseY;
}

void mousePressed() {
  advanceScene();
}

void advanceScene() {
  // オープニング画面からゲームを開始する
  if (scene == TITLE) {
    resetGame();
    changeScene(PLAY);
    playBgm(bgmStage);
    ship.shotCount = -20; // 開始時にレーザーが出ないように少し待たせる
  }
  // ゲームオーバーやクリアの画面では，1秒待ってからオープニング画面に戻る
  else if ((scene == GAMEOVER || scene == CLEAR) && sceneTimer > 60) {
    resetGame();
    changeScene(TITLE);
    playBgm(bgmStage);
  }
}

void keyPressed() {
  if (key == 'z' || key == 'Z') keyShot = true;
  if (key == 'h' || key == 'H') keyHoming = true;
  if (key == ' ')               keyBomb = true;
  if ((key == 'p' || key == 'P') && scene == PLAY) paused = !paused;
}

void keyReleased() {
  if (key == 'z' || key == 'Z') keyShot = false;
  if (key == 'h' || key == 'H') keyHoming = false;
  if (key == ' ')               keyBomb = false;
}

//------------------------------------------------------------
// ハイスコアの読み込みと保存（スケッチのフォルダの highscore.txt）
//------------------------------------------------------------
void loadHighScore() {
  File file = new File(sketchPath("highscore.txt"));
  if (file.exists()) {
    String[] lines = loadStrings(file.getPath());
    if (lines != null && lines.length > 0) {
      highScore = int(trim(lines[0]));
    }
  }
}

void saveHighScore() {
  if (score > highScore && testMode == false) {
    highScore = score;
    saveStrings(sketchPath("highscore.txt"), new String[] { str(highScore) });
  }
}

//------------------------------------------------------------
// 動作確認用（ふつうに遊ぶときは使われない）
//------------------------------------------------------------
int testFrame = 0;
float testX = 240, testY = 600;

// 自動操縦：左右に動きながら撃ち続ける．やられないように無敵にする
void autoPilot() {
  if (frameCount < 3) return; // 最初はオープニング画面を保存する
  scene = (scene == TITLE) ? PLAY : scene;
  testFrame++;
  testX = width/2 + 170 * sin(testFrame * 0.021);
  testY = 590 + 60 * sin(testFrame * 0.013);
  keyShot = true;
  keyHoming = true;
  keyBomb = (testFrame % 900 > 880);
  if (ship.hp < 40) ship.hp = 100;
}

void testCapture() {
  if (frameCount == 2) saveFrame(testDir + "/title.png");
  if (frameCount % 100 == 0) {
    saveFrame(testDir + "/f" + nf(frameCount, 5) + ".png");
    println("frame " + frameCount + " stage " + (stage.number+1) + " wave " + stage.wave + " state " + stage.state
      + " enemies " + enemies.size() + " bullets " + bullets.size() + " score " + score + " fps " + nf(frameRate, 0, 1));
  }
  if (scene == CLEAR && sceneTimer > 200 || frameCount > 3000) {
    saveFrame(testDir + "/end.png");
    exit();
  }
}
