import java.io.BufferedReader;
import java.io.File;
import java.io.IOException;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.TimeUnit;

public class Gamepad {
  private static final double DEAD_ZONE = 0.20;
  private static final long TIMEOUT_NANOS = TimeUnit.MILLISECONDS.toNanos(250);

  private final Process helper;
  private volatile State latest = State.NONE;

  public Gamepad(File executable) throws IOException {
    helper = new ProcessBuilder(executable.getAbsolutePath())
      .redirectError(ProcessBuilder.Redirect.INHERIT)
      .start();
    Thread reader = new Thread(this::readInput, "EDATOS NOVA gamepad");
    reader.setDaemon(true);
    reader.start();
  }

  public State state() {
    State sample = latest;
    return sample.connected && System.nanoTime() - sample.receivedAt < TIMEOUT_NANOS
      ? sample : State.NONE;
  }

  public void dispose() {
    helper.destroy();
  }

  private void readInput() {
    try (BufferedReader input = new BufferedReader(
          new InputStreamReader(helper.getInputStream(), StandardCharsets.UTF_8))) {
      String line;
      while ((line = input.readLine()) != null) {
        latest = parseState(line);
      }
    } catch (IOException ignored) {
      // 終了時や読み取りの失敗時は、入力を解除する。
    } finally {
      latest = State.NONE;
      dispose();
    }
  }

  private static State parseState(String line) {
    String[] fields = line.split(" ");
    if (fields.length != 6) return State.NONE; // 未接続時は "-"

    try {
      float x = Float.parseFloat(fields[0]);
      float y = Float.parseFloat(fields[1]);
      if (!Float.isFinite(x) || !Float.isFinite(y)) return State.NONE;

      // 中心付近の揺れを除き、斜め入力の速さも最大1にそろえる。
      double length = Math.hypot(x, y);
      double scale = length <= DEAD_ZONE ? 0
        : (Math.min(length, 1) - DEAD_ZONE) / ((1 - DEAD_ZONE) * length);
      return new State(true, (float)(x * scale), (float)(y * scale),
        fields[2].equals("1"), fields[3].equals("1"),
        fields[4].equals("1"), fields[5].equals("1"));
    } catch (NumberFormatException ignored) {
      return State.NONE;
    }
  }

  public static final class State {
    public static final State NONE = new State(false, 0, 0, false, false, false, false);

    public final boolean connected;
    public final float x, y;
    public final boolean shot, homing, bomb, menu;
    private final long receivedAt = System.nanoTime();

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
