"""
100% Original Audio Synthesizer for Stage 2 Tavern Interior & Dialogue UI.
Generates:
- modules/tavern_interior/audio/tavern_bgm.wav  (Cozy warm acoustic lute/harp + soft strings loop)
- modules/tavern_interior/audio/sfx_bard_lute.wav (Cheerful bard chord flourish when Lorn plays)
- modules/dialogue/audio/sfx_type.wav           (Subtle warm wooden typewriter tick)
- modules/dialogue/audio/sfx_confirm.wav        (Gentle warm harp chime on dialogue confirm)
- modules/dialogue/audio/sfx_select.wav         (Crisp soft wooden pip on choice change)
"""
import os
import wave
import math
import numpy as np

SR = 22050
BASE_DIR = os.path.dirname(os.path.abspath(__file__))
TAVERN_AUDIO = os.path.join(BASE_DIR, "audio")
DIALOGUE_AUDIO = os.path.normpath(os.path.join(BASE_DIR, "..", "dialogue", "audio"))
os.makedirs(TAVERN_AUDIO, exist_ok=True)
os.makedirs(DIALOGUE_AUDIO, exist_ok=True)


def save_wav(path, samples):
    samples = np.clip(samples, -1.0, 1.0)
    pcm = (samples * 32767.0).astype(np.int16)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())
    print(f"Saved {os.path.basename(path)} ({len(samples)/SR:.2f}s)")


def midi_to_hz(m):
    return 440.0 * (2.0 ** ((m - 69) / 12.0))


def plucked_lute(freq, duration, amp=0.25):
    """Warm Karplus-Strong-inspired harmonic plucked lute tone."""
    n = int(SR * duration)
    t = np.arange(n) / SR
    # Harmonic sum with natural acoustic brightness decay
    sig = (
        1.00 * np.sin(2 * np.pi * freq * t) * np.exp(-3.0 * t)
        + 0.45 * np.sin(2 * np.pi * freq * 2.0 * t) * np.exp(-5.2 * t)
        + 0.22 * np.sin(2 * np.pi * freq * 3.0 * t) * np.exp(-7.5 * t)
        + 0.10 * np.sin(2 * np.pi * freq * 4.0 * t) * np.exp(-10.0 * t)
    )
    attack = np.minimum(1.0, t / 0.008)
    release = np.minimum(1.0, (duration - t) / 0.04)
    return sig * attack * np.maximum(0.0, release) * amp


def warm_pad(freq, duration, amp=0.07):
    """Soft acoustic cello/strings drone pad."""
    n = int(SR * duration)
    t = np.arange(n) / SR
    vibrato = 1.0 + 0.003 * np.sin(2 * np.pi * 4.5 * t)
    phase = 2 * np.pi * freq * np.cumsum(vibrato) / SR
    sig = (
        0.70 * np.sin(phase)
        + 0.22 * np.sin(2 * phase)
        + 0.08 * np.sin(3 * phase)
    )
    env = np.minimum(1.0, t / 0.35) * np.minimum(1.0, (duration - t) / 0.45)
    return sig * np.maximum(0.0, env) * amp


def gen_tavern_bgm():
    """Original 24-second seamless cozy medieval tavern waltz (3/4 feel, G major / E minor)."""
    bpm = 108.0
    beat = 60.0 / bpm  # ~0.555s
    bars = 16  # 48 beats ~ 26.67s
    total_sec = bars * 3 * beat
    buf = np.zeros(int(SR * total_sec) + SR, dtype=np.float64)

    # Original warm hearth progression (16 bars of 3/4)
    # G - D/F# - Em - C | G - Am - D - D | Em - Bm - C - G | Am - D - G - G
    chords = [
        (55, [62, 67, 71]),  # G
        (54, [62, 66, 69]),  # D/F#
        (52, [59, 64, 67]),  # Em
        (48, [60, 64, 67]),  # C
        (55, [62, 67, 71]),  # G
        (57, [60, 64, 69]),  # Am
        (50, [62, 66, 69]),  # D
        (50, [62, 66, 69]),  # D
        (52, [59, 64, 67]),  # Em
        (59, [62, 66, 71]),  # Bm
        (48, [60, 64, 67]),  # C
        (55, [62, 67, 71]),  # G
        (57, [60, 64, 69]),  # Am
        (50, [62, 66, 69]),  # D
        (55, [62, 67, 71]),  # G
        (55, [62, 67, 71]),  # G
    ]

    melody = [
        # (bar, beat_offset, midi, dur_beats)
        (0, 0.0, 74, 1.5), (0, 1.5, 76, 0.5), (0, 2.0, 79, 1.0),
        (1, 0.0, 78, 2.0), (1, 2.0, 74, 1.0),
        (2, 0.0, 76, 1.5), (2, 1.5, 74, 0.5), (2, 2.0, 71, 1.0),
        (3, 0.0, 72, 2.0), (3, 2.0, 71, 1.0),
        (4, 0.0, 67, 1.0), (4, 1.0, 71, 1.0), (4, 2.0, 74, 1.0),
        (5, 0.0, 72, 2.0), (5, 2.0, 69, 1.0),
        (6, 0.0, 74, 3.0),
        (7, 0.0, 74, 1.5), (7, 1.5, 72, 0.5), (7, 2.0, 71, 1.0),

        (8, 0.0, 76, 1.5), (8, 1.5, 79, 0.5), (8, 2.0, 81, 1.0),
        (9, 0.0, 78, 2.0), (9, 2.0, 74, 1.0),
        (10, 0.0, 76, 1.5), (10, 1.5, 74, 0.5), (10, 2.0, 72, 1.0),
        (11, 0.0, 71, 2.0), (11, 2.0, 67, 1.0),
        (12, 0.0, 69, 1.0), (12, 1.0, 72, 1.0), (12, 2.0, 76, 1.0),
        (13, 0.0, 74, 2.0), (13, 2.0, 72, 1.0),
        (14, 0.0, 71, 2.0), (14, 2.0, 67, 1.0),
        (15, 0.0, 67, 2.5),
    ]

    def add_tone(start_s, tone):
        idx = int(start_s * SR)
        end = min(len(buf), idx + len(tone))
        buf[idx:end] += tone[:end - idx]

    for b, (bass, notes) in enumerate(chords):
        t0 = b * 3 * beat
        # Warm strings pad on bass
        add_tone(t0, warm_pad(midi_to_hz(bass), 3 * beat * 1.05, amp=0.065))
        # Lute waltz arpeggio: beat 0 bass, beat 1 low+mid, beat 2 mid+high
        add_tone(t0, plucked_lute(midi_to_hz(bass), beat * 2.2, amp=0.17))
        add_tone(t0 + beat * 1.0, plucked_lute(midi_to_hz(notes[0]), beat * 1.5, amp=0.11))
        add_tone(t0 + beat * 1.02, plucked_lute(midi_to_hz(notes[1]), beat * 1.5, amp=0.10))
        add_tone(t0 + beat * 2.0, plucked_lute(midi_to_hz(notes[1]), beat * 1.3, amp=0.09))
        add_tone(t0 + beat * 2.02, plucked_lute(midi_to_hz(notes[2]), beat * 1.4, amp=0.10))

    for bar, boff, midi, db in melody:
        t0 = (bar * 3 + boff) * beat
        add_tone(t0, plucked_lute(midi_to_hz(midi), db * beat * 1.25, amp=0.22))

    # Wrap tail smoothly back into loop start for seamless looping
    loop_len = int(SR * total_sec)
    tail = buf[loop_len:]
    buf[:len(tail)] += tail
    out = buf[:loop_len]

    # Gentle low-pass smoothing for cozy warmth
    kernel = np.array([0.15, 0.70, 0.15])
    out = np.convolve(out, kernel, mode="same")
    peak = np.max(np.abs(out)) + 1e-6
    out = out / peak * 0.72
    save_wav(os.path.join(TAVERN_AUDIO, "tavern_bgm.wav"), out)


def gen_bard_flourish():
    """Short joyful lute flourish when asking Lorn to play a tune."""
    dur = 2.2
    buf = np.zeros(int(SR * dur), dtype=np.float64)
    notes = [
        (0.00, 67, 0.9),
        (0.11, 71, 0.9),
        (0.22, 74, 0.9),
        (0.34, 79, 1.1),
        (0.55, 78, 0.8),
        (0.72, 74, 0.9),
        (0.92, 76, 1.1),
        (1.18, 79, 1.0),
    ]
    for st, m, d in notes:
        tone = plucked_lute(midi_to_hz(m), d, amp=0.28)
        idx = int(st * SR)
        end = min(len(buf), idx + len(tone))
        buf[idx:end] += tone[:end - idx]
    buf = buf / (np.max(np.abs(buf)) + 1e-6) * 0.78
    save_wav(os.path.join(TAVERN_AUDIO, "sfx_bard_lute.wav"), buf)


def gen_dialogue_sfx():
    # 1. Gentle wooden typewriter tick (0.045s)
    n = int(SR * 0.045)
    t = np.arange(n) / SR
    tick = (
        0.7 * np.sin(2 * np.pi * 640 * t)
        + 0.3 * np.sin(2 * np.pi * 1280 * t)
    ) * np.exp(-95 * t) * 0.32
    save_wav(os.path.join(DIALOGUE_AUDIO, "sfx_type.wav"), tick)

    # 2. Warm harp confirm chime (0.28s)
    n2 = int(SR * 0.28)
    t2 = np.arange(n2) / SR
    confirm = (
        0.65 * np.sin(2 * np.pi * 587.33 * t2) * np.exp(-10 * t2)
        + 0.55 * np.sin(2 * np.pi * 880.0 * t2) * np.exp(-12 * t2)
    ) * np.minimum(1.0, t2 / 0.006) * 0.45
    save_wav(os.path.join(DIALOGUE_AUDIO, "sfx_confirm.wav"), confirm)

    # 3. Soft UI select pip (0.08s)
    n3 = int(SR * 0.08)
    t3 = np.arange(n3) / SR
    sel = np.sin(2 * np.pi * (520 + 260 * t3 / 0.08) * t3) * np.exp(-38 * t3) * 0.35
    save_wav(os.path.join(DIALOGUE_AUDIO, "sfx_select.wav"), sel)


def main():
    gen_tavern_bgm()
    gen_bard_flourish()
    gen_dialogue_sfx()
    print("All original tavern & dialogue audio generated successfully.")


if __name__ == "__main__":
    main()
