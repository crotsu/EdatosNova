//-------------------------------------------------------------
// 背景
// 一番奥に星雲の画像をゆっくり流し，その手前に星を3層流す．
// 手前の星ほど速く流すと，奥行きがあるように見える．
//-------------------------------------------------------------

class Background {
  float scroll;      // 星雲をどれだけ流したか
  int starCount;     // 星の数
  float[] starX, starY, starSpeed;

  Background() {
    scroll = 0;
    starCount = 70;
    starX = new float[starCount];
    starY = new float[starCount];
    starSpeed = new float[starCount];
    for (int i=0; i<starCount; i++) {
      starX[i] = random(width);
      starY[i] = random(height);
      // 3層に分ける：遠い星は遅く，近い星は速い
      if (i % 5 == 0)      starSpeed[i] = random(5.0, 7.0);
      else if (i % 5 <= 2) starSpeed[i] = random(2.0, 3.2);
      else                 starSpeed[i] = random(0.8, 1.4);
    }
  }

  void update() {
    scroll = (scroll + 0.6) % backgroundImg.height;
    for (int i=0; i<starCount; i++) {
      starY[i] += starSpeed[i];
      if (starY[i] > height + 10) { // 下に出た星は，上に戻す
        starY[i] = -10;
        starX[i] = random(width);
      }
    }
  }

  void display() {
    background(4, 6, 16);
    // 星雲の画像は上下がつながるように作ってあるので，2枚並べて流す
    float h = backgroundImg.height;
    image(backgroundImg, width/2, scroll - h/2);
    image(backgroundImg, width/2, scroll + h/2);

    // 星：速い星ほど明るく，長い線にする
    for (int i=0; i<starCount; i++) {
      float s = starSpeed[i];
      stroke(170 + s * 10, 200 + s * 6, 255, 60 + s * 16);
      strokeWeight(1.3);
      line(starX[i], starY[i], starX[i], starY[i] - s);
    }
    noStroke();
  }
}
