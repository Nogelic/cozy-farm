#!/usr/bin/env python3
"""Generate 100% original CC0 cozy BGM loops (Ogg Vorbis) and tactile SFX WAVs for Cozy Farm Android."""
import math
import os
import random
import shutil
import struct
import subprocess
import tempfile
import wave

SAMPLE_RATE = 22050
OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "audio")


def write_wav(filename: str, samples: list[float]) -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, filename)
    peak = max((abs(s) for s in samples), default=1.0)
    scale = 0.88 / peak if peak > 0.88 else 1.0
    pcm = bytearray()
    for s in samples:
        v = max(-1.0, min(1.0, s * scale))
        pcm.extend(struct.pack("<h", int(v * 32767.0)))
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(bytes(pcm))


def write_bgm(filename: str, samples: list[float]) -> None:
    """Encode a looping BGM track to Ogg Vorbis (small download, seamless loop).

    Synthesis stays pure-Python; encoding uses ffmpeg's libvorbis (or oggenc as
    fallback) so the shipped asset is a compressed .ogg instead of a .wav.
    """
    if shutil.which("ffmpeg") is None and shutil.which("oggenc") is None:
        raise SystemExit("ffmpeg or oggenc is required to encode Ogg Vorbis BGM tracks")
    os.makedirs(OUT_DIR, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=OUT_DIR, suffix=".wav", delete=False) as tmp:
        src = tmp.name
    try:
        write_wav(os.path.basename(src), samples)
        dst = os.path.join(OUT_DIR, filename)
        if shutil.which("ffmpeg") is not None:
            subprocess.run(
                ["ffmpeg", "-y", "-loglevel", "error", "-i", src, "-c:a", "libvorbis", "-q:a", "3", dst],
                check=True,
            )
        else:
            subprocess.run(["oggenc", "-q", "3", "-o", dst, src], check=True)
    finally:
        if os.path.exists(src):
            os.remove(src)


def epiano_note(freq: float, dur: float, amp: float = 0.25) -> list[float]:
    n = max(1, int(SAMPLE_RATE * dur))
    out = [0.0] * n
    attack = max(1, int(SAMPLE_RATE * 0.015))
    for i in range(n):
        t = i / SAMPLE_RATE
        env = (i / attack) if i < attack else math.exp(-3.2 * (t - 0.015) / max(0.05, dur))
        # Fade out last 15ms to guarantee zero click
        tail = n - i
        if tail < int(SAMPLE_RATE * 0.015):
            env *= tail / (SAMPLE_RATE * 0.015)
        sig = (
            math.sin(2.0 * math.pi * freq * t) * 0.72
            + math.sin(2.0 * math.pi * freq * 2.0 * t) * 0.20 * math.exp(-4.0 * t)
            + math.sin(2.0 * math.pi * freq * 3.0 * t) * 0.08 * math.exp(-7.0 * t)
        )
        out[i] = sig * env * amp
    return out


def mix_into(dst: list[float], src: list[float], start_idx: int, wrap: bool = False) -> None:
    n = len(dst)
    for i, s in enumerate(src):
        idx = start_idx + i
        if wrap:
            idx %= n
        elif idx < 0 or idx >= n:
            continue
        dst[idx] += s


def generate_bgm_day() -> None:
    dur = 16.0
    n = int(SAMPLE_RATE * dur)
    buf = [0.0] * n
    # 4-bar cozy progression: Cmaj7 -> Fmaj7 -> G6 -> Am7 (4s each, 2s/chord-half)
    chords = [
        [261.63, 329.63, 392.00, 493.88],  # Cmaj7
        [174.61, 220.00, 261.63, 329.63],  # Fmaj7
        [196.00, 246.94, 293.66, 329.63],  # G6
        [220.00, 261.63, 329.63, 392.00],  # Am7
    ]
    melody = [
        (0.0, 523.25, 0.9), (1.0, 659.25, 0.9), (2.0, 587.33, 0.9), (3.0, 493.88, 0.9),
        (4.0, 440.00, 0.9), (5.0, 523.25, 0.9), (6.0, 659.25, 0.9), (7.0, 523.25, 0.9),
        (8.0, 587.33, 0.9), (9.0, 659.25, 0.9), (10.0, 783.99, 0.9), (11.0, 587.33, 0.9),
        (12.0, 523.25, 0.9), (13.0, 493.88, 0.9), (14.0, 440.00, 0.9), (15.0, 392.00, 0.95),
    ]
    for bar_idx, chord in enumerate(chords):
        bar_start = bar_idx * 4.0
        for step in range(4):
            t = bar_start + step * 1.0
            for j, f in enumerate(chord):
                note = epiano_note(f, 1.4, 0.11 if j > 0 else 0.14)
                mix_into(buf, note, int((t + j * 0.04) * SAMPLE_RATE), wrap=True)
    for t, f, d in melody:
        mix_into(buf, epiano_note(f, d, 0.18), int(t * SAMPLE_RATE), wrap=True)
    write_bgm("bgm_day.ogg", buf)


def generate_bgm_night() -> None:
    dur = 16.0
    n = int(SAMPLE_RATE * dur)
    buf = [0.0] * n
    # Gentle warm night pad + sparse lullaby bells
    chords = [
        [130.81, 196.00, 246.94],  # Cmaj7 low
        [110.00, 164.81, 220.00],  # Am
        [87.31, 130.81, 174.61],   # F
        [98.00, 146.83, 196.00],   # G
    ]
    for idx, ch in enumerate(chords):
        start_s = idx * 4.0
        for f in ch:
            mix_into(buf, epiano_note(f, 3.8, 0.10), int(start_s * SAMPLE_RATE), wrap=True)
    bells = [(1.5, 523.25), (3.2, 659.25), (5.5, 440.00), (7.5, 523.25), (10.0, 587.33), (13.5, 392.00)]
    for t, f in bells:
        mix_into(buf, epiano_note(f, 1.8, 0.12), int(t * SAMPLE_RATE), wrap=True)
    write_bgm("bgm_night.ogg", buf)


def generate_bgm_rain() -> None:
    dur = 8.0
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(42)
    # Soft low-passed rain noise
    raw = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    buf = [0.0] * n
    lp = 0.0
    alpha = 0.12
    for i in range(n):
        lp = lp + alpha * (raw[i] - lp)
        buf[i] = lp * 0.18
    # Crossfade edges for seamless loop
    xf = int(SAMPLE_RATE * 0.25)
    for i in range(xf):
        w = i / xf
        buf[i] = buf[i] * w + buf[n - xf + i] * (1.0 - w)
    # Add gentle droplet plinks
    for k in range(18):
        t = (k * 0.43) % dur
        f = rng.choice([784.0, 880.0, 1046.5, 1174.66])
        mix_into(buf, epiano_note(f, 0.18, 0.045), int(t * SAMPLE_RATE), wrap=True)
    write_bgm("bgm_rain.ogg", buf)


def generate_sfx() -> None:
    rng = random.Random(101)

    # 1. hoe_thud: earthy thud
    n = int(SAMPLE_RATE * 0.13)
    buf = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        f = 150.0 * math.exp(-16.0 * t) + 52.0
        phase += 2.0 * math.pi * f / SAMPLE_RATE
        env = math.exp(-24.0 * t)
        dirt = (rng.uniform(-1.0, 1.0) * 0.25) * math.exp(-45.0 * t)
        buf.append((math.sin(phase) * 0.75 + dirt) * env * 0.65)
    write_wav("sfx_hoe_thud.wav", buf)

    # 2. water_splash
    n = int(SAMPLE_RATE * 0.20)
    buf = []
    lp = 0.0
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        lp = lp + 0.28 * (rng.uniform(-1.0, 1.0) - lp)
        f = 360.0 + 340.0 * (t / 0.20)
        phase += 2.0 * math.pi * f / SAMPLE_RATE
        env = math.sin(math.pi * min(1.0, t / 0.20)) * math.exp(-8.0 * t)
        buf.append((lp * 0.55 + math.sin(phase) * 0.35) * env * 0.6)
    write_wav("sfx_water_splash.wav", buf)

    # 3. water_refill: 3 rising droplets + splash
    n = int(SAMPLE_RATE * 0.30)
    buf = [0.0] * n
    for idx, (st, f) in enumerate([(0.0, 440.0), (0.07, 587.33), (0.14, 783.99)]):
        mix_into(buf, epiano_note(f, 0.14, 0.35), int(st * SAMPLE_RATE))
    write_wav("sfx_water_refill.wav", buf)

    # 4. seed_plant
    n = int(SAMPLE_RATE * 0.10)
    buf = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        f = 420.0 + 260.0 * (t / 0.10)
        phase += 2.0 * math.pi * f / SAMPLE_RATE
        env = math.exp(-26.0 * t)
        buf.append(math.sin(phase) * env * 0.45)
    write_wav("sfx_seed_plant.wav", buf)

    # 5. harvest_pop
    n = int(SAMPLE_RATE * 0.18)
    buf = [0.0] * n
    mix_into(buf, epiano_note(587.33, 0.10, 0.40), 0)
    mix_into(buf, epiano_note(880.00, 0.14, 0.45), int(0.04 * SAMPLE_RATE))
    write_wav("sfx_harvest_pop.wav", buf)

    # 6. footstep_grass
    n = int(SAMPLE_RATE * 0.07)
    buf = []
    lp = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        lp = lp + 0.18 * (rng.uniform(-1.0, 1.0) - lp)
        env = math.sin(math.pi * (i / n)) * math.exp(-18.0 * t)
        buf.append(lp * env * 0.28)
    write_wav("sfx_footstep_grass.wav", buf)

    # 7. coin_chime
    n = int(SAMPLE_RATE * 0.24)
    buf = [0.0] * n
    mix_into(buf, epiano_note(987.77, 0.10, 0.40), 0)
    mix_into(buf, epiano_note(1318.51, 0.18, 0.45), int(0.06 * SAMPLE_RATE))
    write_wav("sfx_coin_chime.wav", buf)

    # 8. ui_click
    n = int(SAMPLE_RATE * 0.05)
    buf = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        f = 520.0 * math.exp(-22.0 * t) + 180.0
        phase += 2.0 * math.pi * f / SAMPLE_RATE
        env = math.exp(-55.0 * t)
        buf.append(math.sin(phase) * env * 0.45)
    write_wav("sfx_ui_click.wav", buf)

    # 9. morning_rooster (warm morning chime motif)
    n = int(SAMPLE_RATE * 0.45)
    buf = [0.0] * n
    for st, f, d in [(0.0, 523.25, 0.14), (0.10, 659.25, 0.14), (0.20, 783.99, 0.24)]:
        mix_into(buf, epiano_note(f, d, 0.36), int(st * SAMPLE_RATE))
    write_wav("sfx_morning_rooster.wav", buf)

    # 10. animal_happy (gentle warm chime)
    n = int(SAMPLE_RATE * 0.26)
    buf = [0.0] * n
    mix_into(buf, epiano_note(587.33, 0.12, 0.35), 0)
    mix_into(buf, epiano_note(783.99, 0.18, 0.38), int(0.07 * SAMPLE_RATE))
    write_wav("sfx_animal_happy.wav", buf)

    # 11. gift_love (warm ascending sparkle chime)
    n = int(SAMPLE_RATE * 0.38)
    buf = [0.0] * n
    for st, f, d in [(0.0, 659.25, 0.12), (0.08, 783.99, 0.14), (0.16, 1046.50, 0.20)]:
        mix_into(buf, epiano_note(f, d, 0.34), int(st * SAMPLE_RATE))
    write_wav("sfx_gift_love.wav", buf)

    # 12. deco_place (soft wooden placement thud)
    n = int(SAMPLE_RATE * 0.12)
    buf = []
    for i in range(n):
        t = i / SAMPLE_RATE
        f = 240.0 * math.exp(-18.0 * t) + 110.0
        env = math.exp(-26.0 * t)
        buf.append(math.sin(2.0 * math.pi * f * t) * env * 0.45)
    write_wav("sfx_deco_place.wav", buf)

    # 13. festival_fanfare (bright celebratory triad)
    n = int(SAMPLE_RATE * 0.60)
    buf = [0.0] * n
    for st, f, d in [(0.0, 523.25, 0.16), (0.11, 659.25, 0.16), (0.22, 783.99, 0.18), (0.33, 1046.50, 0.28)]:
        mix_into(buf, epiano_note(f, d, 0.38), int(st * SAMPLE_RATE))
    write_wav("sfx_festival_fanfare.wav", buf)

    # 14. cook_done (warm kitchen bell + sizzle)
    n = int(SAMPLE_RATE * 0.36)
    buf = [0.0] * n
    for st, f, d in [(0.0, 659.25, 0.12), (0.09, 987.77, 0.24)]:
        mix_into(buf, epiano_note(f, d, 0.38), int(st * SAMPLE_RATE))
    write_wav("sfx_cook_done.wav", buf)

    # 15. eat_food (soft cozy crunch + chime)
    n = int(SAMPLE_RATE * 0.24)
    buf = [0.0] * n
    for i in range(int(SAMPLE_RATE * 0.10)):
        t = i / SAMPLE_RATE
        buf[i] = rng.uniform(-1.0, 1.0) * math.exp(-32.0 * t) * 0.25
    mix_into(buf, epiano_note(523.25, 0.14, 0.30), int(0.08 * SAMPLE_RATE))
    write_wav("sfx_eat_food.wav", buf)

    # 16. mine_hit (crisp pickaxe clink on stone)
    n = int(SAMPLE_RATE * 0.14)
    buf = []
    for i in range(n):
        t = i / SAMPLE_RATE
        clink = math.sin(2.0 * math.pi * 1180.0 * t) * 0.45 + math.sin(2.0 * math.pi * 1760.0 * t) * 0.25
        thud = math.sin(2.0 * math.pi * 180.0 * t) * 0.35
        env = math.exp(-28.0 * t)
        buf.append((clink + thud) * env * 0.55)
    write_wav("sfx_mine_hit.wav", buf)

    # 17. gem_found (crystalline ascending sparkle)
    n = int(SAMPLE_RATE * 0.42)
    buf = [0.0] * n
    for st, f, d in [(0.0, 880.0, 0.14), (0.07, 1174.66, 0.16), (0.14, 1567.98, 0.24)]:
        mix_into(buf, epiano_note(f, d, 0.34), int(st * SAMPLE_RATE))
    write_wav("sfx_gem_found.wav", buf)


def generate_bgm_mine() -> None:
    dur = 16.0
    n = int(SAMPLE_RATE * dur)
    buf = [0.0] * n
    # Atmospheric cavern loop: Am9 -> Fmaj7 -> Dm9 -> Em7
    chords = [
        [110.00, 164.81, 246.94],
        [87.31, 130.81, 174.61],
        [73.42, 130.81, 164.81],
        [82.41, 146.83, 196.00],
    ]
    for idx, ch in enumerate(chords):
        start_s = idx * 4.0
        for f in ch:
            mix_into(buf, epiano_note(f, 3.8, 0.10), int(start_s * SAMPLE_RATE), wrap=True)
    echoes = [(0.8, 659.25), (2.4, 523.25), (4.8, 587.33), (6.6, 440.00), (9.2, 659.25), (12.8, 493.88)]
    for t, f in echoes:
        mix_into(buf, epiano_note(f, 1.5, 0.09), int(t * SAMPLE_RATE), wrap=True)
    write_bgm("bgm_mine.ogg", buf)


if __name__ == "__main__":
    generate_bgm_day()
    generate_bgm_night()
    generate_bgm_rain()
    generate_bgm_mine()
    generate_sfx()
    print("Generated audio assets in", OUT_DIR)
