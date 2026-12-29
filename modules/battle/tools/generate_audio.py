"""Generate 100% original HD-2D JRPG Boss Battle BGM, Victory Fanfare, and Combat SFX (.wav)."""
import math
import os
import struct
import wave
import numpy as np

OUT_DIR = os.path.join("modules", "battle", "assets", "audio")
os.makedirs(OUT_DIR, exist_ok=True)
SR = 44100


def save_wav(filename: str, samples: np.ndarray, stereo: bool = False):
    path = os.path.join(OUT_DIR, filename)
    samples = np.clip(samples, -0.96, 0.96)
    pcm = (samples * 32767.0).astype(np.int16)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(2 if stereo else 1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())
    print(f"Wrote {path} ({len(samples)/SR:.2f}s)")


def midi_to_hz(midi: float) -> float:
    return 440.0 * (2.0 ** ((midi - 69.0) / 12.0))


def env_adsr(n: int, a: float, d: float, s: float, r: float) -> np.ndarray:
    na = max(1, int(a * SR))
    nd = max(1, int(d * SR))
    nr = max(1, int(r * SR))
    if na + nd + nr >= n:
        na = max(1, int(n * 0.1))
        nd = max(1, int(n * 0.2))
        nr = max(1, n - na - nd)
    ns = max(0, n - na - nd - nr)
    parts = [
        np.linspace(0.0, 1.0, na, endpoint=False),
        np.linspace(1.0, s, nd, endpoint=False),
        np.full(ns, s),
        np.linspace(s, 0.0, nr),
    ]
    return np.concatenate(parts)[:n]


def synth_strings(freq: float, dur: float, amp: float = 0.2) -> np.ndarray:
    n = int(dur * SR)
    t = np.arange(n) / SR
    vib = 1.0 + 0.004 * np.sin(2.0 * math.pi * 5.2 * t)
    sig = np.zeros(n)
    for detune, w in [(0.996, 0.35), (1.0, 0.45), (1.004, 0.35)]:
        phase = 2.0 * math.pi * freq * detune * np.cumsum(vib) / SR
        # Rich bowed sawtooth approximation (band-limited harmonics)
        voice = (
            np.sin(phase)
            + 0.52 * np.sin(2 * phase)
            + 0.34 * np.sin(3 * phase)
            + 0.22 * np.sin(4 * phase)
            + 0.12 * np.sin(5 * phase)
            + 0.06 * np.sin(6 * phase)
        )
        sig += w * voice
    sig *= env_adsr(n, 0.035, 0.12, 0.72, min(0.18, dur * 0.35))
    return sig * amp * 0.35


def synth_brass_lead(freq: float, dur: float, amp: float = 0.25) -> np.ndarray:
    n = int(dur * SR)
    t = np.arange(n) / SR
    vib = 1.0 + 0.005 * np.sin(2.0 * math.pi * 5.8 * t) * np.clip((t - 0.12) * 4.0, 0.0, 1.0)
    phase = 2.0 * math.pi * freq * np.cumsum(vib) / SR
    bright = np.exp(-t * 3.5) * 0.6 + 0.4
    sig = (
        np.sin(phase)
        + 0.7 * bright * np.sin(2 * phase)
        + 0.55 * bright * np.sin(3 * phase)
        + 0.35 * bright * np.sin(4 * phase)
        + 0.20 * bright * np.sin(5 * phase)
    )
    sig *= env_adsr(n, 0.02, 0.08, 0.78, min(0.12, dur * 0.3))
    return sig * amp * 0.32


def synth_harp(freq: float, dur: float, amp: float = 0.18) -> np.ndarray:
    n = int(dur * SR)
    t = np.arange(n) / SR
    phase = 2.0 * math.pi * freq * t
    sig = (
        np.sin(phase) * np.exp(-t * 4.0)
        + 0.45 * np.sin(2 * phase) * np.exp(-t * 6.5)
        + 0.2 * np.sin(3 * phase) * np.exp(-t * 9.0)
    )
    sig *= np.minimum(1.0, t / 0.004)
    return sig * amp


def synth_timpani(freq: float, dur: float, amp: float = 0.38) -> np.ndarray:
    n = int(dur * SR)
    t = np.arange(n) / SR
    f_sweep = freq * (1.0 + 0.45 * np.exp(-t * 28.0))
    phase = 2.0 * math.pi * np.cumsum(f_sweep) / SR
    body = np.sin(phase) + 0.35 * np.sin(1.58 * phase)
    rng = np.random.default_rng(int(freq * 100))
    hit = rng.uniform(-1, 1, n) * np.exp(-t * 60.0) * 0.3
    return (body * np.exp(-t * 6.5) + hit) * amp


def synth_snare(dur: float, amp: float = 0.18, seed: int = 7) -> np.ndarray:
    n = int(dur * SR)
    t = np.arange(n) / SR
    rng = np.random.default_rng(seed)
    noise = rng.uniform(-1, 1, n) * np.exp(-t * 24.0)
    tone = np.sin(2 * math.pi * 190 * t) * np.exp(-t * 32.0) * 0.5
    return (noise + tone) * amp


def mix_into(buf: np.ndarray, clip: np.ndarray, start_s: float, pan: float = 0.0):
    i0 = int(start_s * SR)
    i1 = min(len(buf), i0 + len(clip))
    if i0 >= len(buf) or i1 <= i0:
        return
    seg = clip[: i1 - i0]
    if buf.ndim == 2:
        l_gain = math.cos((pan + 1.0) * math.pi * 0.25)
        r_gain = math.sin((pan + 1.0) * math.pi * 0.25)
        buf[i0:i1, 0] += seg * l_gain
        buf[i0:i1, 1] += seg * r_gain
    else:
        buf[i0:i1] += seg


def add_simple_reverb(stereo: np.ndarray, wet: float = 0.22) -> np.ndarray:
    out = stereo.copy()
    for delay_ms, gain in [(37, 0.42), (67, 0.28), (113, 0.18)]:
        d = int(delay_ms * SR / 1000)
        if d < len(stereo):
            out[d:, 0] += stereo[:-d, 1] * gain * wet
            out[d:, 1] += stereo[:-d, 0] * gain * wet
    return out


def generate_boss_bgm():
    """136 BPM D-minor dramatic HD-2D JRPG Boss Battle loop (16 bars = ~28.23s)."""
    bpm = 136.0
    beat = 60.0 / bpm
    bars = 16
    total_dur = bars * 4 * beat
    n = int(total_dur * SR)
    buf = np.zeros((n, 2), dtype=np.float64)

    # Chord progression per bar (root MIDI, chord intervals)
    # Dm - Bb - C - A7 | Dm - Gm - Bb - A7 | F - C - Dm - A | Bb - Gm - A7 - A7
    prog = [
        (50, [0, 3, 7]), (46, [0, 4, 7]), (48, [0, 4, 7]), (45, [0, 4, 7, 10]),
        (50, [0, 3, 7]), (43, [0, 3, 7]), (46, [0, 4, 7]), (45, [0, 4, 7, 10]),
        (53, [0, 4, 7]), (48, [0, 4, 7]), (50, [0, 3, 7]), (45, [0, 4, 7]),
        (46, [0, 4, 7]), (43, [0, 3, 7]), (45, [0, 4, 7]), (45, [0, 4, 7, 10]),
    ]

    # 1. Driving 16th/8th string ostinato + bass + percussion
    for bar_idx, (root, chord) in enumerate(prog):
        bar_t = bar_idx * 4 * beat
        # Deep bass sustain + octave pulse
        bass_f = midi_to_hz(root - 12)
        mix_into(buf, synth_strings(bass_f, 4 * beat * 0.96, 0.32), bar_t, pan=0.0)
        # Sustained pad triad
        for iv in chord:
            mix_into(buf, synth_strings(midi_to_hz(root + iv), 4 * beat * 0.95, 0.14), bar_t, pan=-0.25)

        # Driving 8th-note harp/spiccato arpeggio
        arp_notes = [root + chord[0], root + chord[1], root + chord[2], root + chord[0] + 12]
        for step in range(8):
            st = bar_t + step * 0.5 * beat
            note = arp_notes[step % len(arp_notes)]
            mix_into(buf, synth_harp(midi_to_hz(note + 12), 0.38 * beat, 0.15), st, pan=0.32 if step % 2 else -0.32)

        # Timpani & epic percussion
        for b_off, vel in [(0.0, 0.36), (1.5, 0.22), (2.0, 0.30), (3.5, 0.26)]:
            mix_into(buf, synth_timpani(midi_to_hz(root - 12), 0.45, vel), bar_t + b_off * beat, pan=-0.12)
        for b_off in [1.0, 3.0]:
            mix_into(buf, synth_snare(0.18, 0.14, seed=bar_idx * 10 + int(b_off)), bar_t + b_off * beat, pan=0.18)
        if bar_idx in (3, 7, 11, 15):
            for fill in [3.25, 3.5, 3.75]:
                mix_into(buf, synth_snare(0.12, 0.15, seed=int(fill * 100)), bar_t + fill * beat, pan=0.1)

    # 2. Heroic dramatic lead melody (MIDI note, start_beat, dur_beats)
    melody = [
        # Phrase A (bars 0-3)
        (69, 0.0, 1.5), (70, 1.5, 0.5), (72, 2.0, 1.0), (69, 3.0, 1.0),
        (65, 4.0, 1.5), (67, 5.5, 0.5), (69, 6.0, 2.0),
        (67, 8.0, 1.0), (69, 9.0, 1.0), (72, 10.0, 1.0), (70, 11.0, 1.0),
        (69, 12.0, 2.5), (67, 14.5, 0.5), (65, 15.0, 0.5), (64, 15.5, 0.5),
        # Phrase A' (bars 4-7)
        (69, 16.0, 1.5), (74, 17.5, 0.5), (76, 18.0, 1.0), (74, 19.0, 1.0),
        (72, 20.0, 1.0), (70, 21.0, 1.0), (69, 22.0, 2.0),
        (70, 24.0, 1.5), (69, 25.5, 0.5), (67, 26.0, 1.0), (65, 27.0, 1.0),
        (64, 28.0, 3.0), (67, 31.0, 1.0),
        # Phrase B - Soaring Bridge (bars 8-11)
        (72, 32.0, 1.5), (74, 33.5, 0.5), (77, 34.0, 2.0),
        (76, 36.0, 1.5), (74, 37.5, 0.5), (72, 38.0, 2.0),
        (74, 40.0, 1.5), (72, 41.5, 0.5), (69, 42.0, 1.0), (74, 43.0, 1.0),
        (73, 44.0, 3.0), (76, 47.0, 1.0),
        # Phrase C - Climax & Turnaround (bars 12-15)
        (77, 48.0, 1.5), (76, 49.5, 0.5), (74, 50.0, 1.0), (70, 51.0, 1.0),
        (72, 52.0, 1.0), (74, 53.0, 1.0), (76, 54.0, 1.0), (79, 55.0, 1.0),
        (76, 56.0, 2.0), (73, 58.0, 2.0),
        (76, 60.0, 1.5), (74, 61.5, 0.5), (73, 62.0, 1.0), (69, 63.0, 1.0),
    ]
    for midi_n, sb, db in melody:
        mix_into(buf, synth_brass_lead(midi_to_hz(midi_n), db * beat * 0.94, 0.36), sb * beat, pan=0.05)
        # Octave string doubling on bridge/climax
        if sb >= 32.0:
            mix_into(buf, synth_strings(midi_to_hz(midi_n - 12), db * beat * 0.95, 0.16), sb * beat, pan=-0.1)

    buf = add_simple_reverb(buf, wet=0.22)
    peak = np.max(np.abs(buf))
    if peak > 0:
        buf = buf / peak * 0.82
    save_wav("bgm_boss_battle.wav", buf, stereo=True)


def generate_victory_bgm():
    """Triumphant HD-2D Victory Fanfare (~11s, D major)."""
    bpm = 128.0
    beat = 60.0 / bpm
    total_dur = 24 * beat
    n = int(total_dur * SR)
    buf = np.zeros((n, 2), dtype=np.float64)

    # Opening classic JRPG fanfare triplet! D5-D5-D5 -> D5 -> Bb4 -> C5 -> D5 -> C5 -> D5!
    fanfare = [
        (74, 0.0, 0.33), (74, 0.33, 0.33), (74, 0.66, 0.34),
        (74, 1.0, 1.0),
        (70, 2.0, 1.0), (72, 3.0, 1.0),
        (74, 4.0, 0.7), (72, 4.75, 0.25), (74, 5.0, 3.0),
        # Warm celebratory resolution melody
        (78, 8.0, 1.5), (76, 9.5, 0.5), (74, 10.0, 1.0), (71, 11.0, 1.0),
        (73, 12.0, 1.5), (74, 13.5, 0.5), (76, 14.0, 2.0),
        (78, 16.0, 1.0), (81, 17.0, 1.5), (79, 18.5, 0.5), (78, 19.0, 1.0),
        (74, 20.0, 3.8),
    ]
    for midi_n, sb, db in fanfare:
        mix_into(buf, synth_brass_lead(midi_to_hz(midi_n), db * beat * 0.94, 0.38), sb * beat, pan=0.05)

    # Chords & sparkling harp arpeggios
    chords = [
        (0.0, 2.0, [50, 57, 62, 66]),
        (2.0, 1.0, [46, 53, 58, 62]),
        (3.0, 1.0, [48, 55, 60, 64]),
        (4.0, 4.0, [50, 57, 62, 66]),
        (8.0, 4.0, [55, 59, 62, 67]),
        (12.0, 4.0, [57, 61, 64, 69]),
        (16.0, 4.0, [55, 59, 62, 67]),
        (20.0, 4.0, [50, 57, 62, 66]),
    ]
    for sb, db, notes in chords:
        for idx, mn in enumerate(notes):
            mix_into(buf, synth_strings(midi_to_hz(mn), db * beat * 0.96, 0.16), sb * beat, pan=-0.2 + 0.13 * idx)
            mix_into(buf, synth_harp(midi_to_hz(mn + 12), 1.2, 0.16), (sb + idx * 0.12) * beat, pan=0.25)
        mix_into(buf, synth_timpani(midi_to_hz(notes[0] - 12), 0.6, 0.32), sb * beat)

    buf = add_simple_reverb(buf, wet=0.28)
    peak = np.max(np.abs(buf))
    if peak > 0:
        buf = buf / peak * 0.84
    save_wav("bgm_victory.wav", buf, stereo=True)


def generate_sfx():
    rng = np.random.default_rng(42)

    # 1. UI move
    t = np.arange(int(0.06 * SR)) / SR
    s = (np.sin(2 * math.pi * 880 * t) + 0.4 * np.sin(2 * math.pi * 1320 * t)) * np.exp(-t * 65) * 0.45
    save_wav("sfx_ui_move.wav", s)

    # 2. UI confirm
    t = np.arange(int(0.16 * SR)) / SR
    s = (
        np.sin(2 * math.pi * 784 * t) * np.exp(-t * 25)
        + np.sin(2 * math.pi * 1175 * np.maximum(0, t - 0.04)) * (t >= 0.04) * np.exp(-np.maximum(0, t - 0.04) * 20)
    ) * 0.45
    save_wav("sfx_ui_confirm.wav", s)

    # 3. Sword slash
    t = np.arange(int(0.28 * SR)) / SR
    f = 1800 * np.exp(-t * 14) + 180
    whoosh = rng.uniform(-1, 1, len(t)) * np.sin(math.pi * np.minimum(1.0, t / 0.12)) * np.exp(-t * 14)
    blade = np.sin(2 * math.pi * np.cumsum(f) / SR) * np.exp(-t * 18) * 0.5
    impact = np.sin(2 * math.pi * 110 * t) * np.exp(-t * 25) * 0.65
    save_wav("sfx_sword_slash.wav", (whoosh * 0.45 + blade + impact) * 0.7)

    # 4. Flame slash (searing swoosh + crackling fire boom)
    t = np.arange(int(0.65 * SR)) / SR
    noise = rng.uniform(-1, 1, len(t))
    # Low-pass-ish rumble via moving average
    rumble = np.convolve(noise, np.ones(18) / 18.0, mode="same") * np.exp(-t * 4.5) * 0.9
    crackle = noise * (np.sin(2 * math.pi * 45 * t) * 0.5 + 0.5) * np.exp(-t * 6.0) * 0.35
    boom = np.sin(2 * math.pi * (140 * np.exp(-t * 8) + 45) * t) * np.exp(-t * 7.5) * 0.8
    slash = np.sin(2 * math.pi * (1400 * np.exp(-t * 16) + 220) * t) * np.exp(-t * 15) * 0.4
    save_wav("sfx_flame_slash.wav", (rumble + crackle + boom + slash) * 0.75)

    # 5. Dawn Combo (3 rapid golden strikes)
    n = int(0.72 * SR)
    buf = np.zeros(n)
    for k, off in enumerate([0.0, 0.15, 0.30]):
        dur = 0.24 if k < 2 else 0.38
        tt = np.arange(int(dur * SR)) / SR
        pitch = 900 + k * 280
        ring = (
            np.sin(2 * math.pi * pitch * tt) * 0.45
            + np.sin(2 * math.pi * pitch * 1.5 * tt) * 0.25
        ) * np.exp(-tt * 14)
        hit = rng.uniform(-1, 1, len(tt)) * np.exp(-tt * 24) * 0.35
        thump = np.sin(2 * math.pi * (130 - k * 15) * tt) * np.exp(-tt * 22) * 0.55
        mix_into(buf, (ring + hit + thump) * (0.68 if k < 2 else 0.9), off)
    save_wav("sfx_dawn_combo.wav", buf)

    # 6. Starlight Heal (ascending crystalline chimes)
    n = int(0.85 * SR)
    buf = np.zeros(n)
    for i, mn in enumerate([69, 73, 76, 81, 85, 88]):
        mix_into(buf, synth_harp(midi_to_hz(mn), 0.55, 0.32), i * 0.065)
    save_wav("sfx_heal.wav", buf)

    # 7. Holy Barrier (resonant golden bell dome)
    t = np.arange(int(0.65 * SR)) / SR
    s = (
        np.sin(2 * math.pi * 523.25 * t) * 0.4
        + np.sin(2 * math.pi * 783.99 * t) * 0.35
        + np.sin(2 * math.pi * 1046.5 * t) * 0.25
        + np.sin(2 * math.pi * 1568.0 * t) * 0.15 * np.exp(-t * 8)
    ) * np.exp(-t * 4.5) * np.minimum(1.0, t / 0.015)
    save_wav("sfx_barrier.wav", s * 0.75)

    # 8. Defend (solid shield guard clink)
    t = np.arange(int(0.25 * SR)) / SR
    s = (
        np.sin(2 * math.pi * 420 * t) * 0.4
        + np.sin(2 * math.pi * 860 * t) * 0.35
        + np.sin(2 * math.pi * 1290 * t) * 0.2
    ) * np.exp(-t * 18)
    save_wav("sfx_defend.wav", s * 0.7)

    # 9. Boss Hit
    t = np.arange(int(0.28 * SR)) / SR
    s = np.sin(2 * math.pi * (150 * np.exp(-t * 14) + 55) * t) * np.exp(-t * 15) * 0.75
    s += rng.uniform(-1, 1, len(t)) * np.exp(-t * 25) * 0.3
    save_wav("sfx_boss_hit.wav", s)

    # 10. Shield Break (glass/stone shatter + massive sub drop!)
    t = np.arange(int(0.85 * SR)) / SR
    shatter = np.zeros(len(t))
    for i in range(9):
        freq = 1400 + i * 310
        delay = int(i * 0.022 * SR)
        if delay < len(t):
            tt = np.arange(len(t) - delay) / SR
            shatter[delay:] += np.sin(2 * math.pi * freq * tt) * np.exp(-tt * 16) * 0.18
    sub = np.sin(2 * math.pi * (120 * np.exp(-t * 5) + 38) * t) * np.exp(-t * 3.8) * 0.85
    crunch = rng.uniform(-1, 1, len(t)) * np.exp(-t * 12) * 0.45
    save_wav("sfx_shield_break.wav", (shatter + sub + crunch) * 0.75)

    # 11. Boss Charge (ominous rising power drone)
    t = np.arange(int(0.80 * SR)) / SR
    f = 95 + 180 * (t / 0.80) ** 1.6
    phase = 2 * math.pi * np.cumsum(f) / SR
    s = (np.sin(phase) + 0.5 * np.sin(2 * phase) + 0.3 * np.sin(3 * phase)) * np.sin(math.pi * t / 0.80) * 0.45
    save_wav("sfx_boss_charge.wav", s)

    # 12. Boss Attack (heavy vine whip + ground slam)
    t = np.arange(int(0.45 * SR)) / SR
    whip = rng.uniform(-1, 1, len(t)) * np.exp(-t * 10) * 0.45
    slam = np.sin(2 * math.pi * (160 * np.exp(-t * 12) + 42) * t) * np.exp(-t * 9) * 0.85
    save_wav("sfx_boss_attack.wav", (whip + slam) * 0.75)

    # 13. Boss Ultimate (Spore Storm)
    t = np.arange(int(1.05 * SR)) / SR
    noise = rng.uniform(-1, 1, len(t))
    storm = np.convolve(noise, np.ones(12) / 12.0, mode="same") * np.sin(math.pi * t / 1.05) * 0.7
    boom = np.sin(2 * math.pi * (110 * np.exp(-t * 4) + 34) * t) * np.exp(-t * 3.2) * 0.9
    eerie = np.sin(2 * math.pi * (320 + 60 * np.sin(2 * math.pi * 8 * t)) * t) * np.exp(-t * 2.5) * 0.25
    save_wav("sfx_boss_ultimate.wav", (storm + boom + eerie) * 0.75)

    # 14. Boss Defeat (crumble + spirit ascend)
    t = np.arange(int(1.3 * SR)) / SR
    crumble = np.convolve(rng.uniform(-1, 1, len(t)), np.ones(16) / 16.0, mode="same") * np.exp(-t * 2.4) * 0.65
    ascend = np.sin(2 * math.pi * np.cumsum(260 + 520 * t) / SR) * np.exp(-t * 2.2) * 0.35
    sub = np.sin(2 * math.pi * 55 * t) * np.exp(-t * 2.6) * 0.6
    save_wav("sfx_boss_defeat.wav", (crumble + ascend + sub) * 0.75)


if __name__ == "__main__":
    generate_boss_bgm()
    generate_victory_bgm()
    generate_sfx()
