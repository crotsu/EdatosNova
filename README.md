# EDATOS NOVA

体験入学用シューティングゲーム「Edatos Second」を元にした新作．Processing 4 で動く．
イラスト，BGM，効果音は全てこのリポジトリのスクリプトで新しく作ったもの．

## 遊び方

Processing で `EdatosNova/EdatosNova.pde` を開いて実行する．追加のライブラリは不要．

| 操作 | 動作 |
|---|---|
| マウス移動 | 戦闘機を動かす |
| 左ボタン / Z | レーザー（押しっぱなしで連射） |
| H | ホーミングレーザー |
| 右ボタン / SPACE | ボム（BOMBゲージが満タンのとき） |
| P | 一時停止 |

- 全3ステージ．各ステージの最後にボスが出る
- 当たり判定は機体中央の光る点だけ．弾のすき間をすり抜けられる
- 敵を続けて倒すとコンボになり，得点が最大8倍になる
- 敵を10体倒すごとにパワーアップアイテムが出て，レーザーが4段階に強くなる
- 弾をぎりぎりでよける（かすり）と，ボムのゲージがたまる
- ハイスコアは `EdatosNova/highscore.txt` に保存される

### macOS のゲームパッド（試作）

リポジトリのルートで次のコマンドを実行し、補助プログラムをビルドする。Xcode Command Line Tools の Swift コンパイラを使う。

```sh
xcrun swiftc -O tools/gamepad-macos.swift -o EdatosNova/gamepad-macos
```

macOS でゲームパッドを接続・ペアリングし、通常どおり Processing で `EdatosNova/EdatosNova.pde` を開いて実行する。ゲームウィンドウがアクティブな間、[Apple Game Controller の Extended Gamepad プロファイル](https://developer.apple.com/documentation/gamecontroller/gcextendedgamepad)で認識された最初の1台を使える。ビルド前や未接続・切断時はマウスとキーボードで遊べる。

| ゲームパッドの操作 | 動作 |
|---|---|
| 左スティック / 十字キー | 戦闘機を動かす |
| 下のフェイスボタン（A 相当） | レーザー |
| 左のフェイスボタン（X 相当） | ホーミングレーザー |
| 右のフェイスボタン（B 相当） | ボム |
| メニューボタン | 開始、一時停止・再開、タイトルに戻る |

スティックを離すと機体はその場に止まり、方向入力がないときにマウスを動かすとマウス操作に戻る。ボタンの割り当ては `tools/gamepad-macos.swift` の `sendState` で変更して再ビルドできる。

## ファイル構成

| ファイル | 内容 |
|---|---|
| EdatosNova.pde | 全体の流れ（setup，draw，入力，得点） |
| Ship.pde | 戦闘機 |
| Laser.pde / HomingLaser.pde | 戦闘機のレーザー，ホーミングレーザー |
| Enemy.pde / Boss.pde | 敵3種類，ボス3体 |
| Bullet.pde | 敵の弾 |
| Stage.pde | ステージの進行（敵の編隊をいつ出すか） |
| Effects.pde | 爆発，アイテム，浮かび上がる文字 |
| Background.pde | 背景 |
| Hud.pde | スコアやゲージ，オープニング画面 |
| Sound.pde | BGMと効果音 |
| Gamepad.java | 補助プログラムからゲームパッド入力を受け取る |

## 素材の作り直し

```
python3 tools/make_art.py     # イラスト（numpy と Pillow が必要）
python3 tools/make_sound.py   # BGMと効果音（numpy が必要）
```

## 改造のヒント

- 戦闘機のHPや連射の速さ: `Ship.pde` のコンストラクタ
- 敵の強さ: `Enemy.pde` のコンストラクタ
- 敵の出る順番: `Stage.pde` の `stageWaves` と `launchWave`
- ボスの弾幕: `Boss.pde` の `fire`
