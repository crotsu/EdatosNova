// Linuxのジョイスティック（/dev/input/js0 など）の出来事を，ゲームの操作に直す．
// 機器には触れない．読むのは Gamepad.java の側．
// 試験：sh tools/test-gamepad.sh
//
// 出来事は1つ8バイトで，リトルエンディアン．
//   時刻（u32），値（s16），種類（u8），番号（u8）
// 種類は 1 がボタン，2 が軸．開いた直後に届く初めの値には 0x80 が付く．
// https://www.kernel.org/doc/html/v5.10/input/joydev/joystick-api.html

final class LinuxJoystick {
  //------------------------------------------------------------
  // 番号の表（0から数えた番号）．エレコム JC-GP20S（背面のスイッチは「D」）のもの．
  // Macの側の tools/gamepad-mapping.swift（ButtonLayout.common と ButtonTable）と
  // 同じ番号を2か所で持っている．片方を直したら，もう片方も直す．
  //
  // 番号の根拠（カーネル v5.10 のソース．Linuxの実機では，まだ確かめていない）
  // ・ボタン：hid-input.c の hidinput_configure_usage() は，用途が Joystick のとき，
  //   HIDのボタン n（1から数える）を BTN_JOYSTICK + (n - 1) にする（15番まで）．
  //   joydev.c の joydev_connect() は，BTN_JOYSTICK から上を先に，小さい順に0から数える．
  //   だから，Macで見える番号（HIDのボタンの順）と同じになる．
  // ・軸：hid-input.c は X，Y，Z，Rz を ABS_X(0)，ABS_Y(1)，ABS_Z(2)，ABS_RZ(5) に，
  //   ハットを ABS_HAT0X(16) と ABS_HAT0Y(17) にする．joydev_connect() は，
  //   機器が持つ軸だけを小さい順に0から数えるので，X=0，Y=1，Z=2，Rz=3，
  //   ハットの左右=4，ハットの上下=5 になる．
  // ・値：ハットは -1〜1 の軸になり，joydev_correct() が -32767，0，32767 に直す．
  //   スティックも -32767〜32767 に直る．右と下が正．
  //------------------------------------------------------------
  static final int BUTTON_LEFT = 0;
  static final int BUTTON_DOWN = 2;
  static final int BUTTON_RIGHT = 3;
  static final int BUTTON_START = 11;

  // 操作の割り当て．下のボタンでレーザー，左でホーミング，右でボム，STARTでメニュー
  static final int SHOT = BUTTON_DOWN;
  static final int HOMING = BUTTON_LEFT;
  static final int BOMB = BUTTON_RIGHT;
  static final int MENU = BUTTON_START;

  static final int STICK_X = 0; // 左スティック
  static final int STICK_Y = 1;
  static final int HAT_X = 4;   // 十字キー
  static final int HAT_Y = 5;

  private static final int EVENT_SIZE = 8;
  private static final int TYPE_BUTTON = 1;
  private static final int TYPE_AXIS = 2;
  private static final int TYPE_INIT = 0x80; // 開いた直後の初めの値
  private static final float AXIS_MAX = 32767;

  private final boolean[] buttons = new boolean[256];
  private final short[] axes = new short[256];
  private final byte[] pending = new byte[EVENT_SIZE]; // 8バイトそろう前の分
  private int pendingLength = 0;

  // 読んだバイトを与える．8バイトそろった出来事から順に，状態に入れる
  void feed(byte[] data, int length) {
    for (int i = 0; i < length; i++) {
      pending[pendingLength++] = data[i];
      if (pendingLength == EVENT_SIZE) {
        pendingLength = 0;
        apply(pending);
      }
    }
  }

  private void apply(byte[] event) {
    short value = (short) ((event[4] & 0xff) | (event[5] << 8));
    int type = event[6] & 0xff & ~TYPE_INIT; // 初めの値も，ふつうの出来事と同じに扱う
    int number = event[7] & 0xff;
    if (type == TYPE_BUTTON) {
      buttons[number] = value != 0;
    } else if (type == TYPE_AXIS) {
      axes[number] = value;
    }
  }

  // すべて離した状態に戻す．抜けたときと，開き直す前に呼ぶ
  void reset() {
    java.util.Arrays.fill(buttons, false);
    java.util.Arrays.fill(axes, (short) 0);
    pendingLength = 0;
  }

  // いまの状態を，ゲームの操作に直す
  Gamepad.State state() {
    float x, y;
    if (axes[HAT_X] != 0 || axes[HAT_Y] != 0) {
      // 十字キーを優先する
      x = Integer.signum(axes[HAT_X]);
      y = Integer.signum(axes[HAT_Y]);
    } else {
      x = Math.max(-1, axes[STICK_X] / AXIS_MAX);
      y = Math.max(-1, axes[STICK_Y] / AXIS_MAX);
    }
    return Gamepad.State.of(x, y, buttons[SHOT], buttons[HOMING], buttons[BOMB], buttons[MENU]);
  }
}
