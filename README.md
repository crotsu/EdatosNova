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

### ゲームパッド

macOS と Linux では，ゲームパッドでも遊べる．機器がつながっていないときは，マウスとキーボードで今までどおり遊べる．Windows では，ゲームパッドは使えない．

| 環境 | 読み方 | 準備 | 状態 |
|---|---|---|---|
| macOS | 補助プログラム `EdatosNova/gamepad-macos` が機器を読み，スケッチへ操作を送る | 補助プログラムを1度ビルドする | JC-GP20S の実機で遊べることを確かめた（2026-12-27） |
| Linux | スケッチが `/dev/input/js0` などを Java だけで読む | いらない | Linux の実機では，まだ確かめていない |

使う機種は，エレコムの JC-GP20S（有線）．どちらの環境でも，背面のスイッチを「D」（DirectInput）にしてからつなぐ．

#### 割り当て

| ゲームパッドの操作 | 動作 |
|---|---|
| 左スティック / 十字キー | 戦闘機を動かす |
| 下のボタン | レーザー（押しっぱなしで連射） |
| 左のボタン | ホーミングレーザー |
| 右のボタン | ボム（BOMBゲージが満タンのとき） |
| START | 開始，一時停止・再開，タイトルに戻る |

スティックを離すと機体はその場に止まり，方向の入力がないときにマウスを動かすとマウスの操作に戻る．ゲームのウィンドウが手前にあるときだけ，操作が効く．

スティックの中央のずれを無視する範囲と，斜めの速さのそろえ方は，どちらの環境でも `EdatosNova/Gamepad.java` の同じ処理を通る．

#### Linux

準備はいらない．`EdatosNova` フォルダをコピーして，Processing で `EdatosNova.pde` を開いて実行するだけで動く．ビルドも，実行権も，追加のライブラリもいらない．

- `/dev/input/js0` から `js3` までを順に調べ，最初に開けたものを使う
- 起動したあとでつないでもよい．抜けると，すべて離した扱いになり，1秒おきに開き直すので，差し直せばまた使える
- JC-GP20S は，背面のスイッチを「D」にする．「X」のままだと，Linux では別の仕組みで読まれてボタンや軸の番号が変わる見込みで，割り当てが合わない（確かめていない）
- 名前付きパイプを `js0` の代わりに置いた試しでは動いたが，Linux の実機と JC-GP20S の組み合わせでは，まだ確かめていない．番号は，Linux カーネルのソースから決めた（下の「番号の表」）

反応しないときは，次の順に確かめる．

1. Processing のコンソール（エディタの下の黒い欄）を見る．様子が変わったときにだけ，1行出る

   | コンソールの行 | 意味 |
   |---|---|
   | `ゲームパッド：/dev/input/js0 につながった` | 読めている．それでも動かないときは，ゲームのウィンドウをクリックして手前に出す．背面のスイッチも確かめる |
   | `ゲームパッド：/dev/input/js0 などが見つからない（つながっていない）` | 機器がつながっていないか，Linux がジョイスティックとして見ていない |
   | `ゲームパッド：/dev/input/js0 を開けない（読む権限がない）` | 機器はあるが，読む権限がない |
   | `ゲームパッド：/dev/input/js0 が抜けた` | 読んでいる途中で抜けた．差し直せば，また使える |

2. 端末で，機器があるかどうかと，権限を見る

   ```sh
   ls -l /dev/input/js0
   ```

   - 「そのようなファイルやディレクトリはありません」と出るとき：差し直す．別の USB の口も試す．それでも出ないときは，`sudo modprobe joydev` でジョイスティックの仕組みを読み込んでから差し直す
   - `crw-rw-r--` のように，最後の3文字の先頭が `r` なら，だれでも読める．`crw-rw----` のように `-` なら，持ち主とグループ（多くは `input`）しか読めない

3. 読む権限がないとき

   ```sh
   sudo chmod a+r /dev/input/js0        # その場だけ直す．差し直すと元に戻る
   sudo usermod -aG input "$USER"       # ずっと直す．ログインし直すと効く
   ```

4. `js0` が別の機器のとき：ジョイスティックとして見える機器がほかにもつながっていると，そちらが `js0` になり，「つながった」と出るのに動かない．ほかの機器を抜いてから，スケッチを起動し直す

#### macOS

別のプロセスで動く補助プログラム `EdatosNova/gamepad-macos` が機器を読む．補助プログラムがないときは，マウスとキーボードで遊べる．

準備として，リポジトリのルートで次のコマンドを1度実行する．Xcode Command Line Tools の Swift コンパイラを使う．追加のライブラリは不要．

```sh
xcrun swiftc -O tools/gamepad-mapping.swift tools/gamepad-macos.swift -o EdatosNova/gamepad-macos
```

そのあと，通常どおり Processing で `EdatosNova/EdatosNova.pde` を開いて実行する．

| 機器 | 読む道 | 状態 |
|---|---|---|
| Xbox や PlayStation など，Apple が対応している機種 | [GameController](https://developer.apple.com/documentation/gamecontroller/gcextendedgamepad) | 試作のときからある道．実機では確かめていない |
| 一般の USB ゲームパッド（HID の Joystick，GamePad，Multi-axis Controller） | IOKit の HID | 補助プログラムは対応している．実機で確かめた機種は，下の JC-GP20S だけ |
| エレコム JC-GP20S（有線） | IOKit の HID | 背面のスイッチを「D」（DirectInput）にして使う．2026-12-27に，実機で遊べることを確かめた |

- JC-GP20S は，つながると `GP20S-Dinput` という名前で見える．「X」（XInput）のままだと macOS では見えない見込み（確かめていない）
- GameController が扱う機種は HID の側では読まないので，二重に入力されることはない
- 使うのは最初に見つかった1台だけ．GameController の機器があるときは，そちらを使う

反応しないときは，補助プログラムで確かめる．

```sh
EdatosNova/gamepad-macos --probe        # 60秒間調べる
EdatosNova/gamepad-macos --probe 20     # 20秒間調べる
```

決めた秒数で必ず終わる．見つかった機器の名前，VID/PID，ボタンと軸の数，どちらの道（GameController か HID）で見つけたかを出す．そのあと，押したボタンの番号，ハットの向き，軸の動き，ゲームの操作を，変わったときだけ1行ずつ出す．

- 「機器なし」と出るとき：機器がつながっていないか，macOS から HID の機器として見えていない．JC-GP20S なら背面のスイッチを確かめる．`hidutil list` に出るかどうかも手がかりになる（エレコムの VendorID は 0x56e）
- ボタンを押して出る番号が下の表と違うとき：表を直してビルドし直す

#### 番号の表

ボタンと軸の番号は，環境ごとに1か所ずつ，合わせて2か所にまとめてある．同じ番号を2か所で持っているので，片方を直したら，もう片方も直す．番号は0から数える．

| 環境 | 表のある場所 |
|---|---|
| macOS | `tools/gamepad-mapping.swift` の `ButtonLayout` と `ButtonTable`（直したらビルドし直す） |
| Linux | `EdatosNova/LinuxJoystick.java` の先頭の定数（直したらスケッチを起動し直す） |

| 並び | 左 | 上 | 下 | 右 | BACK | START | 元にした機種 |
|---|---|---|---|---|---|---|---|
| `ButtonLayout.common`（いまの設定．Linux の側もこの番号） | 0 | 1 | 2 | 3 | 10 | 11 | SDL_GameControllerDB にあるエレコムの多くの機種（U3613M，U3912T，U4013S など） |
| `ButtonLayout.u4113`（macOS の側だけにある） | 0 | 3 | 1 | 2 | 8 | 9 | U4113 |

JC-GP20S は，いまの設定のまま使える．macOS で並びの違う機種を使うときは，`ButtonTable.layout` を直してビルドし直す．

| | macOS | Linux |
|---|---|---|
| 左スティック | 軸0（左右）と軸1（上下） | 軸0（左右）と軸1（上下）．値は -32767〜32767 |
| 十字キー | ハット（0〜7，中立は15） | 軸4（左右）と軸5（上下）．値は -32767，0，32767 |

Linux の番号は，実機ではなく，カーネル（v5.10）のソースから決めた．

- ボタン：`drivers/hid/hid-input.c` の `hidinput_configure_usage()` は，HID の用途が Joystick のとき，ボタン n（1から数える）を `BTN_JOYSTICK + (n - 1)` にする．`drivers/input/joydev.c` の `joydev_connect()` は，それを小さい順に0から数える．だから，macOS で見える番号と同じになる
- 軸：`hid-input.c` は，X，Y，Z，Rz を `ABS_X`(0)，`ABS_Y`(1)，`ABS_Z`(2)，`ABS_RZ`(5) に，ハットを `ABS_HAT0X`(16) と `ABS_HAT0Y`(17) にする．`joydev_connect()` は，機器が持つ軸だけを小さい順に0から数えるので，JC-GP20S（軸4本とハット1つ）では，X=0，Y=1，Z=2，Rz=3，ハットの左右=4，ハットの上下=5 になる
- 値：ハットは -1〜1 の軸になり，`joydev_correct()` が -32767，0，32767 に直す

#### 試験

出来事や値を操作に直す部分は，機器がなくても試験できる．追加のライブラリは使わない．

```sh
sh tools/test-gamepad.sh
```

- Swift の試験（macOS の補助プログラムの割り当て）は，Swift がある環境でだけ走る
- Java の試験（`Gamepad.java` と `LinuxJoystick.java`）は，どちらの環境でも走る．`javac` は，PATH，`JAVA_HOME`，Processing に入っている JDK の順に探す．Linux では，Processing のフォルダの中の JDK の `bin` を PATH に足すか，`JAVA_HOME` で教える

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
| Gamepad.java | ゲームパッドの入力を別のスレッドで読む（macOS は補助プログラムから，Linux は /dev/input/js0 などから） |
| LinuxJoystick.java | Linux のジョイスティックの出来事を操作に直す．ボタンと軸の番号の表 |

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
