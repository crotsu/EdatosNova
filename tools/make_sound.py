"""
EDATOS NOVA のBGMと効果音を合成するスクリプト．

  bgm_stage.wav … ステージのBGM        bgm_boss.wav … ボス戦のBGM
  shot.wav … レーザー    homing.wav … ホーミング    explosion.wav … 爆発
  bigexplosion.wav … ボスの爆発    bomb.wav … ボム    item.wav … アイテム
  damage.wav … 被弾    warning.wav … ボス出現の警報

使い方:  python3 tools/make_sound.py
必要なもの: numpy
"""

import wave
from pathlib import Path

import numpy as np

SR = 22050
DATA = Path(__file__).resolve().parent.parent / "EdatosNova" / "data"
rng = np.random.default_rng(5)


def write_wav(name, sig, peak=0.9):
    sig = sig / np.max(np.abs(sig)) * peak  # 音割れしないように音量をそろえる
    with wave.open(str(DATA / name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((sig * 32767).astype(np.int16).tobytes())
    print(f"{name}（{len(sig) / SR:.2f} 秒）")


def tt(length):
    return np.arange(int(length * SR)) / SR


def lowpass(x, cutoff):
    """高い音を削ってやわらかくする（cutoffは時間で変えてもよい）"""
    a = 1 - np.exp(-2 * np.pi * np.asarray(cutoff, np.float64) / SR) * np.ones(len(x))
    y = np.empty(len(x))
    s = 0.0
    for i in range(len(x)):
        s += a[i] * (x[i] - s)
        y[i] = s
    return y


def saw(freq, t, detune=0.0):
    f = np.asarray(freq) * (1 + detune)
    ph = np.cumsum(np.ones(len(t)) * f) / SR
    return 2 * (ph % 1) - 1


def sweep(f0, f1, t):
    """f0からf1へ音程が変わっていくときの位相"""
    f = f0 * (f1 / f0) ** (t / t[-1])
    return 2 * np.pi * np.cumsum(f) / SR


# ---------------------------------------------------------------- 効果音
def se_shot():
    t = tt(0.11)
    s = np.sign(np.sin(sweep(1900, 500, t))) * 0.5 + np.sin(sweep(3200, 900, t))
    return lowpass(s * np.exp(-t * 38), 5000)


def se_homing():
    t = tt(0.45)
    s = np.sin(sweep(300, 1500, t) + 3 * np.sin(2 * np.pi * 35 * t))
    return s * np.minimum(1, t * 40) * np.exp(-t * 6)


def se_explosion(length=0.6, low=70):
    t = tt(length)
    noise = lowpass(rng.uniform(-1, 1, len(t)), 3500 * np.exp(-t * 7) + 150)
    thump = np.sin(sweep(low * 2.2, low * 0.5, t)) * np.exp(-t * 9)
    return noise * np.exp(-t * 6) * 1.6 + thump


def se_bigexplosion():
    t = tt(1.8)
    out = np.zeros(len(t))
    for start in (0.0, 0.18, 0.4, 0.7):  # 何度か続けて爆発させる
        e = se_explosion(1.0, 50)
        i = int(start * SR)
        out[i:i + len(e)] += e[:len(out) - i]
    return out * np.exp(-t * 1.2)


def se_bomb():
    t = tt(1.4)
    whoosh = lowpass(rng.uniform(-1, 1, len(t)), 200 + 5000 * np.exp(-t * 3))
    boom = np.sin(sweep(160, 28, t))
    zap = np.sin(sweep(2400, 200, t)) * np.exp(-t * 9) * 0.5
    return (whoosh * 0.9 + boom * 1.2 + zap) * np.exp(-t * 2.6)


def se_item():
    out = np.zeros(int(0.32 * SR))
    for k, f in enumerate((880, 1318.5, 1760)):  # ラ→ミ→ラ と駆け上がる
        t = tt(0.16)
        s = (np.sin(2 * np.pi * f * t) + 0.3 * np.sin(4 * np.pi * f * t)) * np.exp(-t * 16)
        i = int(k * 0.07 * SR)
        out[i:i + len(s)] += s
    return out


def se_damage():
    t = tt(0.35)
    s = np.sign(np.sin(sweep(420, 70, t))) * 0.6 + rng.uniform(-1, 1, len(t)) * 0.7
    return lowpass(s, 2200) * np.exp(-t * 9)


def se_warning():
    out = []
    for _ in range(3):
        t = tt(0.42)
        s = np.sign(np.sin(sweep(520, 760, t))) * 0.5 + np.sin(sweep(260, 380, t))
        out.append(lowpass(s, 2600) * np.minimum(1, t * 60) * np.minimum(1, (0.42 - t) * 30))
        out.append(np.zeros(int(0.14 * SR)))
    return np.concatenate(out)


# ---------------------------------------------------------------- BGM
def note(n):  # 音の番号（69がラ=440Hz）を周波数に直す
    return 440.0 * 2 ** ((n - 69) / 12)


def make_bgm(bpm, chords, melody, bars_per_chord=1, repeats=4):
    """シンセウェーブ風のBGM．ベース，アルペジオ，パッド，ドラム，メロディを重ねる．
    chords: (ベースの音, 和音の音のリスト) を並べたもの
    melody: 16分音符ごとの音（0は休み）．和音1周ぶん"""
    step = 60 / bpm / 4                    # 16分音符1つの長さ（秒）
    steps_bar = 16
    total_steps = len(chords) * bars_per_chord * steps_bar * repeats
    n = int(total_steps * step * SR)
    out = np.zeros(n)

    def add(start_step, sig, gain=1.0):
        """曲の終わりからはみ出した音は頭に回す（くり返してもつながるように）"""
        i = int(start_step * step * SR)
        idx = (i + np.arange(len(sig))) % n
        np.add.at(out, idx, sig * gain)

    kick_t = tt(0.22)
    kick = np.sin(sweep(150, 42, kick_t)) * np.exp(-kick_t * 14)
    sn_t = tt(0.2)
    snare = (rng.uniform(-1, 1, len(sn_t)) * 0.8 + np.sin(2 * np.pi * 190 * sn_t) * 0.5) * np.exp(-sn_t * 22)
    hat_t = tt(0.05)
    hat = np.diff(rng.uniform(-1, 1, len(hat_t) + 1)) * np.exp(-hat_t * 90)

    duck = np.ones(n)  # キックが鳴る瞬間に他の音を下げて，リズムを強調する
    for rep in range(repeats):
        for ci, (root, tones) in enumerate(chords):
            for bar in range(bars_per_chord):
                base = ((rep * len(chords) + ci) * bars_per_chord + bar) * steps_bar
                full = rep > 0 or ci >= len(chords) // 2  # 前半は音を少なめにして，だんだん盛り上げる
                for s in range(steps_bar):
                    if s % 4 == 0:
                        add(base + s, kick, 1.0)
                        i = int((base + s) * step * SR)
                        m = min(n - i, int(0.18 * SR))
                        duck[i:i + m] = np.minimum(duck[i:i + m], 0.35 + 0.65 * np.arange(m) / int(0.18 * SR))
                    if s % 8 == 4:
                        add(base + s, snare, 0.55)
                    if s % 2 == 0 and full or s % 4 == 2:
                        add(base + s, hat, 0.22 if s % 4 == 2 else 0.12)
                    # ベース（8分音符）
                    if s % 2 == 0:
                        t = tt(step * 1.8)
                        b = lowpass(saw(note(root), t) + saw(note(root), t, 0.006), 300 + 900 * np.exp(-t * 14))
                        add(base + s, b * np.exp(-t * 5), 0.42)
                    # アルペジオ（16分音符）
                    t = tt(step * 2.5)
                    f = note(tones[s % len(tones)] + (12 if (s // len(tones)) % 2 else 0))
                    a = lowpass(np.sign(np.sin(2 * np.pi * f * t)) * 0.5 + saw(f, t, 0.004) * 0.5, 2600)
                    add(base + s, a * np.exp(-t * 11), 0.16 if full else 0.09)
                # パッド（和音をのばす）
                t = tt(step * steps_bar)
                pad = sum(saw(note(x), t, d) for x in tones[:3] for d in (-0.005, 0.004))
                env = np.minimum(1, t * 6) * np.minimum(1, (t[-1] - t) * 6)
                add(base, lowpass(pad, 900) * env, 0.045)
        # メロディ（2周目だけ）
        if rep >= repeats // 2:
            base = rep * len(chords) * bars_per_chord * steps_bar
            s = 0
            while s < len(melody):
                if melody[s]:
                    length = 1
                    while s + length < len(melody) and melody[s + length] == -1:
                        length += 1
                    t = tt(step * length * 1.15)
                    f = note(melody[s]) * (1 + 0.004 * np.sin(2 * np.pi * 5.5 * t))
                    lead = lowpass(saw(f, t) + saw(f, t, 0.007) + 0.5 * np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)), 3200)
                    env = np.minimum(1, t * 80) * np.exp(-t * 2.2) * np.minimum(1, (t[-1] - t) * 40)
                    add(base + s, lead * env, 0.15)
                    s += length
                else:
                    s += 1
    return np.tanh(out * duck * 1.3)


def bgm_stage():
    #         Am               F                C                G
    chords = [(45, [57, 60, 64, 69]), (41, [57, 60, 65, 69]), (48, [55, 60, 64, 67]), (43, [55, 59, 62, 67])]
    _ = -1  # 前の音をのばす
    melody = [76, _, _, 72, _, _, 69, _, 72, _, 76, _, 79, _, 76, _,
              77, _, _, 72, _, _, 69, _, 72, _, 77, _, 81, _, 79, 77,
              76, _, _, 72, _, _, 67, _, 72, _, 76, _, 79, _, 84, _,
              83, _, _, 79, _, _, 74, _, 79, _, 83, _, 86, _, _, 0]
    return make_bgm(124, chords, melody)


def bgm_boss():
    #         Dm               Bb               Gm               A
    chords = [(38, [57, 62, 65, 69]), (34, [58, 62, 65, 70]), (31, [55, 58, 62, 67]), (33, [57, 61, 64, 69])]
    _ = -1
    melody = [74, _, 77, _, 81, _, _, 77, 74, _, 77, _, 81, _, 86, _,
              82, _, _, 77, _, _, 74, _, 77, _, 82, _, 86, _, 82, _,
              79, _, 82, _, 86, _, _, 82, 79, _, 82, _, 86, _, 91, _,
              88, _, _, 85, _, _, 81, _, 85, _, 88, _, 93, _, _, 0]
    return make_bgm(148, chords, melody)


if __name__ == "__main__":
    DATA.mkdir(parents=True, exist_ok=True)
    write_wav("shot.wav", se_shot())
    write_wav("homing.wav", se_homing())
    write_wav("explosion.wav", se_explosion())
    write_wav("bigexplosion.wav", se_bigexplosion())
    write_wav("bomb.wav", se_bomb())
    write_wav("item.wav", se_item())
    write_wav("damage.wav", se_damage())
    write_wav("warning.wav", se_warning())
    write_wav("bgm_stage.wav", bgm_stage(), 0.8)
    write_wav("bgm_boss.wav", bgm_boss(), 0.8)
