// EdatosNova/Gamepad.java と LinuxJoystick.java の試験．ゲームパッドには触れない．
// 実行：sh tools/test-gamepad.sh

import java.io.File;
import java.io.FileOutputStream;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.List;
import java.util.function.BooleanSupplier;

public class GamepadTests {
  static int checks = 0;
  static int failures = 0;

  static void check(String name, boolean condition) {
    checks++;
    if (!condition) {
      failures++;
      System.out.println("NG  " + name);
    }
  }

  static boolean near(double a, double b) {
    return Math.abs(a - b) <= 0.01;
  }

  // ジョイスティックの出来事の8バイト．時刻(u32)，値(s16)，種類(u8)，番号(u8)．リトルエンディアン
  static byte[] event(int type, int number, int value) {
    return new byte[] {
      0x10, 0x20, 0x30, 0x40, // 時刻は使わない
      (byte) (value & 0xff), (byte) ((value >> 8) & 0xff),
      (byte) type, (byte) number
    };
  }

  static final int BUTTON = 1, AXIS = 2, INIT = 0x80;

  static byte[] button(int number, boolean pressed) {
    return event(BUTTON, number, pressed ? 1 : 0);
  }

  static byte[] axis(int number, int value) {
    return event(AXIS, number, value);
  }

  static byte[] join(byte[]... parts) {
    int length = 0;
    for (byte[] p : parts) length += p.length;
    byte[] all = new byte[length];
    int at = 0;
    for (byte[] p : parts) {
      System.arraycopy(p, 0, all, at, p.length);
      at += p.length;
    }
    return all;
  }

  // 出来事を順に与えたあとの操作
  static Gamepad.State after(byte[]... events) {
    LinuxJoystick pad = new LinuxJoystick();
    byte[] all = join(events);
    pad.feed(all, all.length);
    return pad.state();
  }

  static boolean nothingPressed(Gamepad.State s) {
    return !s.shot && !s.homing && !s.bomb && !s.menu;
  }

  public static void main(String[] args) throws Exception {
    macLine();
    linuxButtons();
    linuxStick();
    linuxHat();
    linuxBytes();
    linuxReset();
    macHelperTimeout();
    linuxNotFound();
    linuxCannotOpen();
    linuxReconnect();

    if (failures == 0) {
      System.out.println("OK  " + checks + " 件すべて通った");
    } else {
      System.out.println("NG  " + checks + " 件のうち " + failures + " 件が失敗");
      System.exit(1);
    }
  }

  //------------------------------------------------------------
  // Macの道：補助プログラムの1行を読む
  //------------------------------------------------------------
  static void macLine() {
    Gamepad.State s = Gamepad.parseState("1.0 0.0 1 0 1 0");
    check("Mac：右いっぱいは x=1", s.connected && near(s.x, 1) && near(s.y, 0));
    check("Mac：レーザーとボム", s.shot && !s.homing && s.bomb && !s.menu);
    s = Gamepad.parseState("0.0 0.0 0 1 0 1");
    check("Mac：ホーミングとメニュー", !s.shot && s.homing && !s.bomb && s.menu);
    s = Gamepad.parseState("0.5 0.0 0 0 0 0");
    check("Mac：半分倒すと 0.375（デッドゾーンの外側を0〜1に伸ばす）", near(s.x, 0.375) && s.y == 0);
    s = Gamepad.parseState("0.1 -0.1 0 0 0 0");
    check("Mac：中央のずれは 0", s.connected && s.x == 0 && s.y == 0);
    s = Gamepad.parseState("1.0 -1.0 0 0 0 0");
    check("Mac：斜めの速さは長さ1にそろえる", near(s.x, 0.7071) && near(s.y, -0.7071));
    check("Mac：「-」はつながっていない", !Gamepad.parseState("-").connected);
    check("Mac：欄が足りない行はつながっていない", !Gamepad.parseState("0.0 0.0 1").connected);
    check("Mac：数でない行はつながっていない", !Gamepad.parseState("abc 0.0 0 0 0 0").connected);
    check("Mac：NaN はつながっていない", !Gamepad.parseState("NaN 0.0 0 0 0 0").connected);
  }

  //------------------------------------------------------------
  // Linuxの道：出来事から状態へ，状態から操作へ
  //------------------------------------------------------------
  static void linuxButtons() {
    Gamepad.State s = after();
    check("Linux：出来事がなくても，つながっていて何も押していない",
      s.connected && nothingPressed(s) && s.x == 0 && s.y == 0);

    s = after(button(2, true));
    check("Linux：下のボタン(2)でレーザー", s.shot && !s.homing && !s.bomb && !s.menu);
    s = after(button(0, true));
    check("Linux：左のボタン(0)でホーミング", !s.shot && s.homing && !s.bomb && !s.menu);
    s = after(button(3, true));
    check("Linux：右のボタン(3)でボム", !s.shot && !s.homing && s.bomb && !s.menu);
    s = after(button(11, true));
    check("Linux：START(11)でメニュー", !s.shot && !s.homing && !s.bomb && s.menu);
    check("Linux：上のボタン(1)は何もしない", nothingPressed(after(button(1, true))));
    check("Linux：BACK(10)は何もしない", nothingPressed(after(button(10, true))));
    check("Linux：12番は何もしない", nothingPressed(after(button(12, true))));

    check("Linux：押して離すと離れる", nothingPressed(after(button(2, true), button(2, false))));
    s = after(button(2, true), button(3, true));
    check("Linux：2つ同時に押せる", s.shot && s.bomb && !s.homing && !s.menu);
    s = after(button(2, true), button(3, true), button(2, false));
    check("Linux：片方を離しても，もう片方は残る", !s.shot && s.bomb);
    s = after(button(0, true), button(2, true), button(3, true), button(11, true));
    check("Linux：4つ同時に押せる", s.shot && s.homing && s.bomb && s.menu);

    // 開いた直後の初めの値には 0x80 が付く
    s = after(event(BUTTON | INIT, 2, 1));
    check("Linux：初めの値(0x81)で押されていれば，押した扱い", s.shot);
    s = after(event(BUTTON | INIT, 2, 0), event(BUTTON | INIT, 11, 0));
    check("Linux：初めの値(0x81)で離れていれば，離した扱い", nothingPressed(s));
    s = after(event(AXIS | INIT, 0, 32767));
    check("Linux：初めの値(0x82)の軸も読む", near(s.x, 1));

    check("Linux：知らない種類の出来事は無視する", nothingPressed(after(event(4, 2, 1))));
  }

  static void linuxStick() {
    Gamepad.State s = after(axis(0, 32767));
    check("Linux：軸0が 32767 で右いっぱい", near(s.x, 1) && s.y == 0);
    s = after(axis(0, -32767));
    check("Linux：軸0が -32767（負の値）で左いっぱい", near(s.x, -1) && s.y == 0);
    s = after(axis(1, -32767));
    check("Linux：軸1が -32767 で上いっぱい", s.x == 0 && near(s.y, -1));
    s = after(axis(1, 32767));
    check("Linux：軸1が 32767 で下いっぱい", s.x == 0 && near(s.y, 1));
    s = after(axis(0, -32768));
    check("Linux：-32768 でも -1 を超えない", near(s.x, -1) && s.x >= -1);

    s = after(axis(0, 16384));
    check("Linux：半分倒すと 0.375（Macと同じ処理）", near(s.x, 0.375));
    s = after(axis(0, 6000), axis(1, -2000));
    check("Linux：デッドゾーンの内側（長さ0.19）は 0", s.x == 0 && s.y == 0);
    s = after(axis(0, 5000), axis(1, 5000));
    check("Linux：デッドゾーンは合わせた長さで決める（長さ0.216は外側）", s.x > 0 && s.y > 0);
    s = after(axis(0, 32767), axis(1, 32767));
    check("Linux：スティックの斜めは長さ1にそろえる", near(s.x, 0.7071) && near(s.y, 0.7071));
    s = after(axis(0, 32767), axis(0, 0));
    check("Linux：スティックを戻すと止まる", s.x == 0 && s.y == 0);

    s = after(axis(2, 32767), axis(3, -32767));
    check("Linux：軸2と軸3（右スティック）は移動に使わない", s.x == 0 && s.y == 0);
    s = after(axis(6, 32767), axis(7, 32767));
    check("Linux：軸6より先は移動に使わない", s.x == 0 && s.y == 0);
  }

  static void linuxHat() {
    // 十字キーは軸4（左右）と軸5（上下）．値は -32767，0，32767
    int[][] directions = {
      {0, -1}, {1, -1}, {1, 0}, {1, 1}, {0, 1}, {-1, 1}, {-1, 0}, {-1, -1}
    };
    String[] names = {"上", "右上", "右", "右下", "下", "左下", "左", "左上"};
    for (int i = 0; i < directions.length; i++) {
      int dx = directions[i][0], dy = directions[i][1];
      Gamepad.State s = after(axis(4, dx * 32767), axis(5, dy * 32767));
      double length = Math.hypot(dx, dy);
      check("Linux：十字キーの" + names[i], near(s.x, dx / length) && near(s.y, dy / length));
    }
    Gamepad.State s = after(axis(4, 32767), axis(4, 0));
    check("Linux：十字キーを離すと止まる", s.x == 0 && s.y == 0);

    s = after(axis(0, 32767), axis(1, 32767), axis(4, -32767));
    check("Linux：十字キーをスティックより優先する", near(s.x, -1) && s.y == 0);
    s = after(axis(0, 32767), axis(4, -32767), axis(4, 0));
    check("Linux：十字キーを離すと，スティックに戻る", near(s.x, 1) && s.y == 0);
    s = after(axis(5, 32767), button(2, true));
    check("Linux：移動しながら撃てる", near(s.y, 1) && s.shot);
  }

  static void linuxBytes() {
    // 8バイトの途中で切れて届いても，続きが来ればつなげて読む
    LinuxJoystick pad = new LinuxJoystick();
    byte[] press = button(2, true);
    pad.feed(Arrays.copyOfRange(press, 0, 5), 5);
    check("Linux：8バイトに足りない間は，状態を変えない", !pad.state().shot);
    pad.feed(Arrays.copyOfRange(press, 5, 8), 3);
    check("Linux：続きが届いたら読む", pad.state().shot);

    // 長さの指定より先は読まない
    pad = new LinuxJoystick();
    byte[] two = join(button(2, true), button(3, true));
    pad.feed(two, 8);
    check("Linux：指定した長さまでしか読まない", pad.state().shot && !pad.state().bomb);

    // 1回にたくさん届いても，すべて読む
    pad = new LinuxJoystick();
    byte[] many = join(button(2, true), button(3, true), button(2, false), axis(0, -32767));
    pad.feed(many, many.length);
    Gamepad.State s = pad.state();
    check("Linux：1回に4つ届いても，順にすべて読む", !s.shot && s.bomb && near(s.x, -1));

    // 8バイトに足りないまま終わったら，その分は捨てる
    pad = new LinuxJoystick();
    byte[] cut = join(button(3, true), Arrays.copyOfRange(button(2, true), 0, 7));
    pad.feed(cut, cut.length);
    check("Linux：8バイトに足りない終わり方では，足りない分を使わない",
      pad.state().bomb && !pad.state().shot);
    pad.reset();
    byte[] next = button(0, true);
    pad.feed(next, next.length);
    s = pad.state();
    check("Linux：捨てた分は，次に開いたときの読み取りに混ざらない",
      s.homing && !s.shot && !s.bomb && !s.menu);
  }

  static void linuxReset() {
    LinuxJoystick pad = new LinuxJoystick();
    byte[] held = join(button(2, true), button(3, true), button(11, true), axis(0, 32767), axis(5, 32767));
    pad.feed(held, held.length);
    check("Linux：抜ける前は押している", pad.state().shot && pad.state().bomb && pad.state().menu);
    pad.reset();
    Gamepad.State s = pad.state();
    check("Linux：抜けたあとは，すべて離した扱い", nothingPressed(s) && s.x == 0 && s.y == 0);
  }

  //------------------------------------------------------------
  // スレッドを含めた試験
  //------------------------------------------------------------
  static boolean waitFor(BooleanSupplier condition) throws InterruptedException {
    long deadline = System.nanoTime() + 3_000_000_000L;
    while (System.nanoTime() < deadline) {
      if (condition.getAsBoolean()) return true;
      Thread.sleep(5);
    }
    return condition.getAsBoolean();
  }

  // Macの道：補助プログラムの行が250ミリ秒届かなければ，つながっていない扱い
  static void macHelperTimeout() throws Exception {
    Path dir = Files.createTempDirectory("edatos-gamepad");
    File helper = dir.resolve("helper.sh").toFile();
    Files.write(helper.toPath(),
      "#!/bin/sh\necho '1.0 0.0 1 0 0 0'\nsleep 5\n".getBytes(StandardCharsets.UTF_8));
    helper.setExecutable(true);
    Gamepad pad = new Gamepad(helper);
    try {
      check("Mac：補助プログラムの行を読む", waitFor(() -> pad.state().shot));
      Thread.sleep(400);
      check("Mac：250ミリ秒届かなければ，つながっていない扱い", !pad.state().connected && !pad.state().shot);
    } finally {
      pad.dispose();
      helper.delete();
      dir.toFile().delete();
    }
  }

  static void linuxNotFound() throws Exception {
    Path dir = Files.createTempDirectory("edatos-gamepad");
    List<String> log = Collections.synchronizedList(new ArrayList<String>());
    Gamepad pad = new Gamepad(Arrays.asList(dir.resolve("js0"), dir.resolve("js1")), 10, log::add);
    try {
      check("Linux：見つからないことを1行出す", waitFor(() -> log.size() >= 1));
      Thread.sleep(150); // 何度も調べ直す間
      check("Linux：見つからない間は，同じ行をくり返さない",
        log.size() == 1 && log.get(0).contains("見つからない"));
      check("Linux：見つからない間は，つながっていない", !pad.state().connected);
    } finally {
      pad.dispose();
      dir.toFile().delete();
    }
  }

  static void linuxCannotOpen() throws Exception {
    Path dir = Files.createTempDirectory("edatos-gamepad");
    File locked = dir.resolve("js0").toFile();
    Files.write(locked.toPath(), button(2, true));
    locked.setReadable(false, false);
    if (locked.canRead()) { // 管理者で走らせたときは確かめられない
      System.out.println("--  読む権限の試験は飛ばした（権限を外しても読めてしまう）");
      locked.delete();
      dir.toFile().delete();
      return;
    }
    List<String> log = Collections.synchronizedList(new ArrayList<String>());
    Gamepad pad = new Gamepad(Arrays.asList(locked.toPath(), dir.resolve("js1")), 10, log::add);
    try {
      check("Linux：開けないことを1行出す", waitFor(() -> log.size() >= 1));
      Thread.sleep(150);
      check("Linux：開けない間は，同じ行をくり返さない",
        log.size() == 1 && log.get(0).contains("開けない") && log.get(0).contains("js0"));
      check("Linux：開けない間は，つながっていない", !pad.state().connected);
    } finally {
      pad.dispose();
      locked.delete();
      dir.toFile().delete();
    }
  }

  // 名前付きパイプを js1 の代わりに置き，つなぐ，抜く，差し直すを確かめる
  static void linuxReconnect() throws Exception {
    Path dir = Files.createTempDirectory("edatos-gamepad");
    Path fifo = dir.resolve("js1");
    if (new ProcessBuilder("mkfifo", fifo.toString()).inheritIO().start().waitFor() != 0) {
      check("mkfifo で名前付きパイプを作れる", false);
      return;
    }
    List<String> log = Collections.synchronizedList(new ArrayList<String>());
    // js0 はないので，次の js1 を使う
    Gamepad pad = new Gamepad(Arrays.asList(dir.resolve("js0"), fifo), 20, log::add);
    try {
      OutputStream out = new FileOutputStream(fifo.toFile());
      check("Linux：開くと，つながった扱い", waitFor(() -> pad.state().connected));
      check("Linux：つながったことを1行出す",
        waitFor(() -> log.size() == 1) && log.get(0).contains("つながった") && log.get(0).contains("js1"));
      out.write(join(button(2, true), axis(4, 32767)));
      out.flush();
      check("Linux：スレッドが出来事を読む", waitFor(() -> pad.state().shot && pad.state().x > 0.9));
      Thread.sleep(400);
      check("Linux：出来事が届かなくても，押したままになる（250ミリ秒の決まりは使わない）",
        pad.state().connected && pad.state().shot);

      out.close(); // 抜けた
      check("Linux：抜けたら，つながっていない扱い", waitFor(() -> !pad.state().connected));
      Gamepad.State gone = pad.state();
      check("Linux：抜けたら，すべて離した扱い", nothingPressed(gone) && gone.x == 0 && gone.y == 0);
      check("Linux：抜けたことを1行出す",
        waitFor(() -> log.size() == 2) && log.get(1).contains("抜けた") && log.get(1).contains("js1"));

      out = new FileOutputStream(fifo.toFile()); // 差し直した
      check("Linux：差し直すと，またつながる", waitFor(() -> pad.state().connected));
      check("Linux：差し直した直後は，何も押していない", nothingPressed(pad.state()) && pad.state().x == 0);
      check("Linux：差し直したら，つながったことをもう一度出す",
        waitFor(() -> log.size() == 3) && log.get(2).contains("つながった"));
      out.write(button(0, true));
      out.flush();
      check("Linux：差し直したあとも読める", waitFor(() -> pad.state().homing));
      check("Linux：抜く前に押していたボタンは残らない", !pad.state().shot);

      pad.dispose();
      pad.reader.join(3000);
      check("Linux：閉じると，読み取りのスレッドが終わる", !pad.reader.isAlive());
      check("Linux：閉じたあとは，つながっていない", !pad.state().connected);
      out.close();
    } finally {
      pad.dispose();
      fifo.toFile().delete();
      dir.toFile().delete();
    }
  }
}
