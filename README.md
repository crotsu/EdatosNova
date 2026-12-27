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

### macOS のゲームパッド

macOS では，ゲームパッドでも遊べる．別のプロセスで動く補助プログラム `EdatosNova/gamepad-macos` が機器を読み，スケッチへ操作を送る．補助プログラムがないときや，機器がつながっていないときは，マウスとキーボードで今までどおり遊べる．

#### 使える機種

| 機器 | 読む道 | 状態 |
|---|---|---|
| Xbox や PlayStation など，Apple が対応している機種 | [GameController](https://developer.apple.com/documentation/gamecontroller/gcextendedgamepad) | 試作のときからある道．今回は実機で確かめていない |
| 一般の USB ゲームパッド（HID の Joystick，GamePad，Multi-axis Controller） | IOKit の HID | 補助プログラムは対応している．実機で確かめた機種は，下の JC-GP20S だけ |
| エレコム JC-GP20S（有線） | IOKit の HID | 背面のスイッチを「D」（DirectInput）にして使う．2026-12-27に，実機で遊べることを確かめた |

- JC-GP20S は，背面のスイッチを「D」（DirectInput）にしてからつなぐ．つながると `GP20S-Dinput` という名前で見える．「X」（XInput）のままだと macOS では見えない見込み（確かめていない）
- GameController が扱う機種は HID の側では読まないので，二重に入力されることはない
- 使うのは最初に見つかった1台だけ．GameController の機器があるときは，そちらを使う
- ゲームのウィンドウが手前にあるときだけ，操作が効く

#### 割り当て

| ゲームパッドの操作 | 動作 |
|---|---|
| 左スティック / 十字キー | 戦闘機を動かす |
| 下のボタン | レーザー（押しっぱなしで連射） |
| 左のボタン | ホーミングレーザー |
| 右のボタン | ボム（BOMBゲージが満タンのとき） |
| START | 開始，一時停止・再開，タイトルに戻る |

スティックを離すと機体はその場に止まり，方向の入力がないときにマウスを動かすとマウスの操作に戻る．

HID で読む機器のボタン番号は，`tools/gamepad-mapping.swift` の `ButtonLayout` と `ButtonTable` にまとめてある．番号は0から数える．

| 並び | 左 | 上 | 下 | 右 | BACK | START | 元にした機種 |
|---|---|---|---|---|---|---|---|
| `ButtonLayout.common`（いまの設定） | 0 | 1 | 2 | 3 | 10 | 11 | SDL_GameControllerDB にあるエレコムの多くの機種（U3613M，U3912T，U4013S など） |
| `ButtonLayout.u4113` | 0 | 3 | 1 | 2 | 8 | 9 | U4113 |

JC-GP20S は，いまの設定のまま使える．並びの違う機種を使うときは，`ButtonTable.layout` を直してビルドし直す．十字キーはハット，左スティックは軸0と軸1を読む．スティックの中央のずれを無視する範囲は `ButtonTable.deadZone` で決める．

#### ビルド

リポジトリのルートで次のコマンドを実行する．Xcode Command Line Tools の Swift コンパイラを使う．追加のライブラリは不要．

```sh
xcrun swiftc -O tools/gamepad-mapping.swift tools/gamepad-macos.swift -o EdatosNova/gamepad-macos
```

そのあと，通常どおり Processing で `EdatosNova/EdatosNova.pde` を開いて実行する．

#### 反応しないときの確かめ方

```sh
EdatosNova/gamepad-macos --probe        # 60秒間調べる
EdatosNova/gamepad-macos --probe 20     # 20秒間調べる
```

決めた秒数で必ず終わる．見つかった機器の名前，VID/PID，ボタンと軸の数，どちらの道（GameController か HID）で見つけたかを出す．そのあと，押したボタンの番号，ハットの向き，軸の動き，ゲームの操作を，変わったときだけ1行ずつ出す．

- 「機器なし」と出るとき：機器がつながっていないか，macOS から HID の機器として見えていない．JC-GP20S なら背面のスイッチを確かめる．`hidutil list` に出るかどうかも手がかりになる（エレコムの VendorID は 0x56e）
- ボタンを押して出る番号が上の表と違うとき：`tools/gamepad-mapping.swift` の表を直してビルドし直す

#### 試験

ボタン，軸，ハットの値を操作に直す部分は，機器がなくても試験できる．

```sh
sh tools/test-gamepad.sh
```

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
| Gamepad.java | 補助プログラムからゲームパッドの入力を受け取る |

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
