//-------------------------------------------------------------
// 音（BGMと効果音）
// Javaに最初から入っている音声の機能（javax.sound.sampled）を使うので，
// Processingに追加のライブラリを入れなくても鳴らせる．
// 音声ファイルは全て tools/make_sound.py で作っている．
//-------------------------------------------------------------

import javax.sound.sampled.*;

Clip bgmStage;         // ステージのBGM
Clip bgmBoss;          // ボス戦のBGM
Clip currentBgm;       // 今流れているBGM
float bgmVolume = -9;  // BGMの音量（デシベル）．0が元の大きさで，マイナスにするほど小さくなる

SoundEffect shotSound;         // レーザーの発射音
SoundEffect homingSound;       // ホーミングレーザーの発射音
SoundEffect explosionSound;    // 敵を倒したときの爆発音
SoundEffect bigExplosionSound; // ボスや戦闘機の大爆発
SoundEffect bombSound;         // ボム
SoundEffect itemSound;         // アイテムを取った音
SoundEffect damageSound;       // 被弾した音
SoundEffect warningSound;      // ボス出現の警報

// dataフォルダの音声ファイルを読み込み，音量を設定する．読み込めなければnullを返す
Clip loadSound(String fileName, float volume) {
  try {
    AudioInputStream stream = AudioSystem.getAudioInputStream(new File(dataPath(fileName)));
    Clip clip = AudioSystem.getClip();
    clip.open(stream);
    FloatControl gain = (FloatControl) clip.getControl(FloatControl.Type.MASTER_GAIN);
    gain.setValue(volume);
    return clip;
  }
  catch (Exception e) {
    // 音が出せない環境でもゲームは遊べるように，エラーを表示するだけにする
    println(fileName + " を読み込めませんでした: " + e);
    return null;
  }
}

// 音を読み込んで，BGMのくり返し再生を始める（setupで1度だけ呼ぶ）
void startSound() {
  shotSound         = new SoundEffect("shot.wav", 3, -18);        // 何度も鳴るので小さめにする
  homingSound       = new SoundEffect("homing.wav", 2, -8);
  explosionSound    = new SoundEffect("explosion.wav", 4, -6);    // 敵を続けて倒すことがあるので4つ
  bigExplosionSound = new SoundEffect("bigexplosion.wav", 1, -2);
  bombSound         = new SoundEffect("bomb.wav", 1, -2);
  itemSound         = new SoundEffect("item.wav", 2, -8);
  damageSound       = new SoundEffect("damage.wav", 1, -4);
  warningSound      = new SoundEffect("warning.wav", 1, -6);
  bgmStage = loadSound("bgm_stage.wav", bgmVolume);
  bgmBoss  = loadSound("bgm_boss.wav", bgmVolume);
  playBgm(bgmStage);
}

// BGMを切り替える．今流れている曲と同じなら何もしない
void playBgm(Clip next) {
  if (next == null || next == currentBgm) return;
  if (currentBgm != null) currentBgm.stop();
  currentBgm = next;
  currentBgm.setFramePosition(0);        // 頭から流す
  currentBgm.loop(Clip.LOOP_CONTINUOUSLY); // ずっとくり返す
}

// 効果音を鳴らす（音が読み込まれていないときは何もしない）
void playSound(SoundEffect se) {
  if (se != null) se.play();
}

//-------------------------------------------------------------
// 効果音
// 1つのClipは同時に1回しか鳴らせないので，同じ音を何個か用意して順番に使う．
// これで，続けて鳴らしても前の音が途切れずに重なって聞こえる．
//-------------------------------------------------------------
class SoundEffect {
  Clip[] clips; // 同じ音を何個か用意しておく
  int next;     // 次に使うClipの番号

  // fileName: dataフォルダの音声ファイル名，count: 同時に鳴らせる数，volume: 音量（デシベル）
  SoundEffect(String fileName, int count, float volume) {
    clips = new Clip[count];
    for (int i=0; i<count; i++) {
      clips[i] = loadSound(fileName, volume);
    }
    next = 0;
  }

  // 音を鳴らす
  void play() {
    Clip clip = clips[next];
    next = (next + 1) % clips.length; // 次は隣のClipを使う
    if (clip != null) {
      clip.stop();
      clip.setFramePosition(0); // 頭から鳴らす
      clip.start();
    }
  }
}
