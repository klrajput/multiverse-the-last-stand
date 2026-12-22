#!/usr/bin/env python3
"""Self-made CC0 SFX generator for Multiverse: The Last Stand (T04).
Pure Python (no dependencies). Writes mono 16-bit WAV files to assets/audio/."""
import math
import os
import random
import struct
import wave

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")


def write_wav(name, samples):
    peak = max(1e-9, max(abs(s) for s in samples))
    scale = 0.85 / peak
    frames = b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s * scale)) * 32767)) for s in samples)
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(SR)
        wav.writeframes(frames)
    print("wrote", path, "samples:", len(samples))


def envelope(t, duration, attack=0.004, decay=6.0):
    a = min(1.0, t / attack) if attack > 0 else 1.0
    return a * math.exp(-decay * t / duration)


def sweep(f_start, f_end, t, duration):
    k = min(1.0, t / duration)
    return f_start + (f_end - f_start) * k


def synth_hit_light():
    random.seed(11)
    dur = 0.14
    out = []
    for i in range(int(SR * dur)):
        t = i / SR
        e = envelope(t, dur, 0.002, 8.0)
        f = sweep(230.0, 60.0, t, dur)
        noise = random.random() * 2.0 - 1.0
        out.append(e * (0.65 * math.sin(2 * math.pi * f * t) + 0.45 * noise))
    write_wav("hit_light.wav", out)


def synth_hit_heavy():
    random.seed(12)
    dur = 0.27
    out = []
    for i in range(int(SR * dur)):
        t = i / SR
        e = envelope(t, dur, 0.002, 6.0)
        f = sweep(140.0, 38.0, t, dur)
        noise = random.random() * 2.0 - 1.0
        sub = math.sin(2 * math.pi * f * t)
        out.append(e * (0.75 * sub + 0.35 * sub * sub + 0.35 * noise))
    write_wav("hit_heavy.wav", out)


def synth_arc_bolt():
    random.seed(13)
    dur = 0.18
    out = []
    for i in range(int(SR * dur)):
        t = i / SR
        e = envelope(t, dur, 0.002, 7.0)
        f = sweep(1500.0, 260.0, t, dur)
        phase = 2 * math.pi * f * t
        sq = 1.0 if math.sin(phase) >= 0 else -1.0
        noise = random.random() * 2.0 - 1.0
        out.append(e * (0.45 * sq + 0.35 * math.sin(phase * 2.1) + 0.3 * noise))
    write_wav("arc_bolt.wav", out)


def synth_chain_lightning():
    random.seed(14)
    dur = 0.42
    out = []
    zaps = [(0.0, 0.14), (0.12, 0.14), (0.25, 0.16)]
    for i in range(int(SR * dur)):
        t = i / SR
        value = 0.0
        for start, length in zaps:
            if start <= t < start + length:
                lt = t - start
                e = envelope(lt, length, 0.002, 7.0)
                f = sweep(1200.0, 320.0, lt, length)
                phase = 2 * math.pi * f * lt
                noise = random.random() * 2.0 - 1.0
                gate = 1.0 if (int(lt * SR) // 60) % 2 == 0 else 0.35
                value += e * gate * (0.5 * math.sin(phase) + 0.4 * noise)
        buzz = 0.12 * math.sin(2 * math.pi * 60.0 * t) * envelope(t, dur, 0.01, 3.0)
        out.append(value + buzz)
    write_wav("chain_lightning.wav", out)


def synth_static_dash():
    random.seed(15)
    dur = 0.3
    out = []
    prev = 0.0
    for i in range(int(SR * dur)):
        t = i / SR
        e = envelope(t, dur, 0.03, 4.5)
        f = sweep(170.0, 1300.0, t, dur)
        noise = random.random() * 2.0 - 1.0
        prev = prev * 0.75 + noise * 0.25
        out.append(e * (0.5 * math.sin(2 * math.pi * f * t) + 0.7 * prev))
    write_wav("static_dash.wav", out)


def synth_ultimate_storm():
    random.seed(16)
    dur = 1.1
    out = []
    low = 0.0
    for i in range(int(SR * dur)):
        t = i / SR
        e = envelope(t, dur, 0.05, 2.8)
        swell = envelope(t, dur, 0.18, 1.6) if t < 0.5 else 0.0
        noise = random.random() * 2.0 - 1.0
        low = low * 0.985 + noise * 0.015
        rumble = math.sin(2 * math.pi * 52.0 * t) + 0.6 * math.sin(2 * math.pi * 78.0 * t)
        crackle = 0.0
        for start in (0.08, 0.34, 0.62):
            if start <= t < start + 0.09:
                lt = t - start
                crackle += envelope(lt, 0.09, 0.001, 12.0) * (random.random() * 2.0 - 1.0) * 0.9
        out.append(e * 0.55 * rumble + swell * 0.0 + e * 0.7 * low * 4.0 + crackle)
    write_wav("ultimate_storm.wav", out)


def synth_dummy_death():
    random.seed(17)
    dur = 0.4
    out = []
    for i in range(int(SR * dur)):
        t = i / SR
        e = envelope(t, dur, 0.003, 5.5)
        f = sweep(440.0, 70.0, t, dur)
        phase = 2 * math.pi * f * t
        saw = 2.0 * ((phase / (2 * math.pi)) % 1.0) - 1.0
        pop = (random.random() * 2.0 - 1.0) if t < 0.03 else 0.0
        out.append(e * (0.6 * saw + 0.5 * pop))
    write_wav("dummy_death.wav", out)


def synth_dummy_respawn():
    random.seed(18)
    dur = 0.4
    out = []
    for i in range(int(SR * dur)):
        t = i / SR
        e = envelope(t, dur, 0.02, 4.0)
        f = sweep(190.0, 620.0, t, dur)
        tremolo = 0.7 + 0.3 * math.sin(2 * math.pi * 14.0 * t)
        out.append(e * tremolo * (0.7 * math.sin(2 * math.pi * f * t) + 0.2 * math.sin(2 * math.pi * f * 2.0 * t)))
    write_wav("dummy_respawn.wav", out)


def synth_jump():
    random.seed(19)
    dur = 0.16
    out = []
    for i in range(int(SR * dur)):
        t = i / SR
        e = envelope(t, dur, 0.003, 5.0)
        f = sweep(280.0, 780.0, t, dur)
        out.append(e * (0.85 * math.sin(2 * math.pi * f * t)))
    write_wav("jump.wav", out)


def synth_dodge():
    random.seed(20)
    dur = 0.18
    out = []
    prev = 0.0
    for i in range(int(SR * dur)):
        t = i / SR
        e = envelope(t, dur, 0.012, 6.0)
        noise = random.random() * 2.0 - 1.0
        prev = prev * 0.6 + noise * 0.4
        out.append(e * (0.85 * prev + 0.2 * math.sin(2 * math.pi * 500.0 * t)))
    write_wav("dodge.wav", out)




def synth_ultimate_charge():
    random.seed(21)
    dur = 1.0
    out = []
    prev = 0.0
    for i in range(int(SR * dur)):
        t = i / SR
        e = envelope(t, dur, 0.05, 2.2)
        f = sweep(70.0, 220.0, t, dur)
        phase = 2 * math.pi * f * t
        saw = 2.0 * ((phase / (2 * math.pi)) % 1.0) - 1.0
        noise = random.random() * 2.0 - 1.0
        prev = prev * 0.9 + noise * 0.1
        clank = 0.0
        for start in (0.12, 0.4, 0.68):
            if start <= t < start + 0.06:
                clank += envelope(t - start, 0.06, 0.001, 12.0) * (random.random() * 2.0 - 1.0) * 0.9
        out.append(e * (0.55 * saw + 0.5 * math.sin(phase * 0.5) + 0.25 * prev) + clank)
    write_wav("ultimate_charge.wav", out)


def synth_ultimate_shadow():
    random.seed(22)
    dur = 1.1
    out = []
    for i in range(int(SR * dur)):
        t = i / SR
        e = envelope(t, dur, 0.06, 2.4)
        f = sweep(520.0, 110.0, t, dur)
        shimmer = 0.5 + 0.5 * math.sin(2 * math.pi * 9.0 * t)
        whisper = (random.random() * 2.0 - 1.0) * 0.25 * shimmer
        out.append(e * (0.55 * math.sin(2 * math.pi * f * t) + 0.3 * math.sin(2 * math.pi * f * 1.5 * t) + whisper))
    write_wav("ultimate_shadow.wav", out)


if __name__ == "__main__":
    synth_hit_light()
    synth_hit_heavy()
    synth_arc_bolt()
    synth_chain_lightning()
    synth_static_dash()
    synth_ultimate_storm()
    synth_dummy_death()
    synth_dummy_respawn()
    synth_jump()
    synth_dodge()
    synth_ultimate_charge()
    synth_ultimate_shadow()
