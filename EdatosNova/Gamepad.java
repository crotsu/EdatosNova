// ゲームパッドの入力を，別のスレッドで読む．道は2つある．
// ・macOS：補助プログラム gamepad-macos が1秒に約60行出す操作を読む
// ・Linux：/dev/input/js0 などを，Javaだけで読む（出来事の中身は LinuxJoystick.java）
// 試験：sh tools/test-gamepad.sh

import java.io.BufferedReader;
import java.io.File;
import java.io.IOException;
import java.io.InputStreamReader;
import java.nio.ByteBuffer;
import java.nio.channels.FileChannel;
import java.nio.charset.StandardCharsets;
import java.nio.file.AccessDeniedException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardOpenOption;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.TimeUnit;
import java.util.function.Consumer;

public class Gamepad {
  private static final double DEAD_ZONE = 0.20;
  private static final long TIMEOUT_NANOS = TimeUnit.MILLISECONDS.toNanos(250);

  private final Process helper;       // macOSの補助プログラム．Linuxでは null
  private final List<Path> devices;   // Linuxで順に調べる機器．macOSでは null
  private final long retryMillis;
  private final Consumer<String> log;
  final Thread reader;
  private volatile boolean closed = false;
  private volatile State latest = State.NONE;
  private String lastMessage = "";
  private Path opened; // いま開いている機器

  // macOS：補助プログラムを起動して読む
  public Gamepad(File executable) throws IOException {
    devices = null;
    retryMillis = 0;
    log = null;
    helper = new ProcessBuilder(executable.getAbsolutePath())
      .redirectError(ProcessBuilder.Redirect.INHERIT)
      .start();
    reader = startReader(this::readHelper);
  }

  // Linux：/dev/input/js0 から js3 までを順に調べ，最初に開けたものを使う．
  // 抜けたら1秒おきに開き直す．様子はProcessingのコンソールに出す
  public static Gamepad linux() {
    List<Path> devices = new ArrayList<Path>();
    for (int i = 0; i < 4; i++) devices.add(Paths.get("/dev/input/js" + i));
    return new Gamepad(devices, 1000, System.out::println);
  }

  Gamepad(List<Path> devices, long retryMillis, Consumer<String> log) {
    helper = null;
    this.devices = devices;
    this.retryMillis = retryMillis;
    this.log = log;
    reader = startReader(this::readDevices);
  }

  private Thread startReader(Runnable body) {
    Thread thread = new Thread(body, "EDATOS NOVA gamepad");
    thread.setDaemon(true); // スケッチが終わるときに，このスレッドを待たせない
    thread.start();
    return thread;
  }

  public State state() {
    State sample = latest;
    if (!sample.connected) return State.NONE;
    // 補助プログラムは同じ状態でも送り続けるので，途切れたら，つながっていない扱いにする．
    // Linuxの出来事は変わったときにだけ届くので，この決まりは使わない
    if (helper != null && System.nanoTime() - sample.receivedAt >= TIMEOUT_NANOS) return State.NONE;
    return sample;
  }

  public void dispose() {
    closed = true;
    if (helper != null) {
      helper.destroy();
    } else {
      reader.interrupt(); // 読み取りを待っているスレッドを起こして終わらせる
    }
  }

  //------------------------------------------------------------
  // macOS：補助プログラムの行を読む
  //------------------------------------------------------------
  private void readHelper() {
    try (BufferedReader input = new BufferedReader(
          new InputStreamReader(helper.getInputStream(), StandardCharsets.UTF_8))) {
      String line;
      while ((line = input.readLine()) != null) {
        latest = parseState(line);
      }
    } catch (IOException ignored) {
      // 終了時や読み取りの失敗時は，入力を解除する
    } finally {
      latest = State.NONE;
      dispose();
    }
  }

  static State parseState(String line) {
    String[] fields = line.split(" ");
    if (fields.length != 6) return State.NONE; // 未接続時は "-"

    try {
      float x = Float.parseFloat(fields[0]);
      float y = Float.parseFloat(fields[1]);
      if (!Float.isFinite(x) || !Float.isFinite(y)) return State.NONE;
      return State.of(x, y,
        fields[2].equals("1"), fields[3].equals("1"),
        fields[4].equals("1"), fields[5].equals("1"));
    } catch (NumberFormatException ignored) {
      return State.NONE;
    }
  }

  //------------------------------------------------------------
  // Linux：ジョイスティックの機器を読む
  //------------------------------------------------------------
  private void readDevices() {
    LinuxJoystick joystick = new LinuxJoystick();
    byte[] bytes = new byte[8 * 32];
    ByteBuffer buffer = ByteBuffer.wrap(bytes);
    try {
      while (!closed) {
        try (FileChannel device = openFirst()) {
          if (device != null) {
            joystick.reset();
            latest = joystick.state();
            // 抜けると read がエラーになる．読み終わり（-1）も，抜けた扱いにする
            int length;
            while (!closed && (length = device.read(buffer)) >= 0) {
              joystick.feed(bytes, length);
              buffer.clear();
              latest = joystick.state();
            }
          }
        } catch (IOException ignored) {
          // 抜けた．下で，すべて離した扱いにして開き直す
        }
        latest = State.NONE;
        if (opened != null && !closed) report("ゲームパッド：" + opened + " が抜けた");
        opened = null;
        buffer.clear();
        if (!closed) Thread.sleep(retryMillis);
      }
    } catch (InterruptedException ignored) {
      // dispose() で終わる
    } finally {
      latest = State.NONE;
    }
  }

  // 順に調べ，最初に開けたものを返す．どれも開けなければ null
  private FileChannel openFirst() {
    String failure = null;
    for (Path path : devices) {
      if (!Files.exists(path)) continue;
      try {
        FileChannel device = FileChannel.open(path, StandardOpenOption.READ);
        report("ゲームパッド：" + path + " につながった");
        opened = path;
        return device;
      } catch (IOException e) {
        if (failure == null) {
          failure = "ゲームパッド：" + path + " を開けない（"
            + (e instanceof AccessDeniedException ? "読む権限がない" : e.toString()) + "）";
        }
      }
    }
    if (closed) return null;
    report(failure != null ? failure
      : "ゲームパッド：" + devices.get(0) + " などが見つからない（つながっていない）");
    return null;
  }

  // 様子が変わったときにだけ，1行出す
  private void report(String message) {
    if (message.equals(lastMessage)) return;
    lastMessage = message;
    log.accept(message);
  }

  public static final class State {
    public static final State NONE = new State(false, 0, 0, false, false, false, false);

    public final boolean connected;
    public final float x, y;
    public final boolean shot, homing, bomb, menu;
    private final long receivedAt = System.nanoTime();

    // つながっている機器の操作を作る．x と y は -1〜1 で，右と下が正．
    // 中心付近の揺れを除き，斜め入力の速さも最大1にそろえる．どちらの道でも，ここを通す
    static State of(float x, float y, boolean shot, boolean homing, boolean bomb, boolean menu) {
      double length = Math.hypot(x, y);
      double scale = length <= DEAD_ZONE ? 0
        : (Math.min(length, 1) - DEAD_ZONE) / ((1 - DEAD_ZONE) * length);
      return new State(true, (float)(x * scale), (float)(y * scale), shot, homing, bomb, menu);
    }

    private State(boolean connected, float x, float y,
                  boolean shot, boolean homing, boolean bomb, boolean menu) {
      this.connected = connected;
      this.x = x;
      this.y = y;
      this.shot = shot;
      this.homing = homing;
      this.bomb = bomb;
      this.menu = menu;
    }
  }
}
