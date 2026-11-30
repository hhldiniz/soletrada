#!/usr/bin/env python3
"""Synthesizes the game's sound effects into assets/sounds/*.wav.

Uses only the Python standard library. Run from the repository root:

    python3 tools/sounds/generate_sounds.py

Each sound is built from simple waveforms with an attack/decay envelope, so
it can be tuned by editing the recipes below and running the script again.
"""

import math
import random
import struct
import wave
from pathlib import Path

SAMPLE_RATE = 22050
OUTPUT_DIR = Path(__file__).resolve().parents[2] / "assets" / "sounds"

# Note frequencies (Hz).
C5, E5, G5 = 523.25, 659.25, 783.99
C6, E6, G6, C7 = 1046.50, 1318.51, 1567.98, 2093.00
G4 = 392.00


def silence(seconds):
    return [0.0] * int(seconds * SAMPLE_RATE)


def wave_value(shape, phase):
    """Value of a periodic waveform at a phase in cycles."""
    t = phase % 1.0
    if shape == "sine":
        return math.sin(2 * math.pi * t)
    if shape == "triangle":
        return 4 * abs(t - 0.5) - 1
    if shape == "square":
        return 1.0 if t < 0.5 else -1.0
    raise ValueError(shape)


def tone(freq, seconds, shape="sine", attack=0.005, release=None, end_freq=None, vibrato=0.0):
    """A note with an attack and an exponential decay over its length.

    end_freq glides the pitch; vibrato is the depth in semitones (at 6 Hz).
    """
    count = int(seconds * SAMPLE_RATE)
    release = seconds if release is None else release
    samples = []
    phase = 0.0
    for i in range(count):
        t = i / SAMPLE_RATE
        progress = i / max(count - 1, 1)
        f = freq if end_freq is None else freq * (end_freq / freq) ** progress
        if vibrato:
            f *= 2 ** (vibrato * math.sin(2 * math.pi * 6 * t) / 12)
        phase += f / SAMPLE_RATE
        envelope = min(1.0, t / attack) if attack > 0 else 1.0
        envelope *= math.exp(-5.0 * t / release)
        # Fade the last few milliseconds to avoid clicks.
        envelope *= min(1.0, (count - i) / (0.004 * SAMPLE_RATE))
        samples.append(wave_value(shape, phase) * envelope)
    return samples


def bell(freq, seconds):
    """A soft bell: a sine with a quieter octave above it."""
    return mix(tone(freq, seconds), scale(tone(freq * 2, seconds * 0.6), 0.3))


def noise(seconds, rng, attack=0.001):
    """A burst of noise that fades in quickly (no pop) and dies away."""
    count = int(seconds * SAMPLE_RATE)
    attack_samples = attack * SAMPLE_RATE
    return [
        rng.uniform(-1, 1) * min(1.0, i / attack_samples) * math.exp(-60 * i / SAMPLE_RATE)
        for i in range(count)
    ]


def mix(*tracks):
    length = max(len(track) for track in tracks)
    return [sum(track[i] for track in tracks if i < len(track)) for i in range(length)]


def scale(samples, gain):
    return [s * gain for s in samples]


def sequence(*parts):
    """Plays parts one after another; each part is (start_seconds, samples)."""
    end = max(int(start * SAMPLE_RATE) + len(samples) for start, samples in parts)
    out = [0.0] * end
    for start, samples in parts:
        offset = int(start * SAMPLE_RATE)
        for i, s in enumerate(samples):
            out[offset + i] += s
    return out


def normalize(samples, peak_db):
    peak = max(abs(s) for s in samples) or 1.0
    target = 10 ** (peak_db / 20)
    return [s * target / peak for s in samples]


def write_wav(name, samples):
    path = OUTPUT_DIR / f"{name}.wav"
    frames = b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32767)) for s in samples)
    with wave.open(str(path), "wb") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(SAMPLE_RATE)
        wav.writeframes(frames)
    print(f"{path.name}: {len(samples) / SAMPLE_RATE:.2f}s")


def build_sounds():
    rng = random.Random(42)  # Fixed seed: the same files every run.
    return {
        # Buttons.
        "click": normalize(mix(tone(1200, 0.04, release=0.015), scale(noise(0.01, rng), 0.3)), -9),
        # A letter is picked: a short pluck.
        "select": normalize(tone(880, 0.14, "triangle", release=0.06, end_freq=820), -6),
        # A turn starts: a quick rising sweep.
        "turn_start": normalize(tone(420, 0.2, "sine", attack=0.02, release=0.2, end_freq=950), -6),
        # The answer is confirmed: a two-note chime.
        "confirm": normalize(sequence((0.0, bell(C6, 0.18)), (0.09, bell(G6, 0.3))), -4),
        # Countdown in the last seconds, more urgent at the end.
        "tick": normalize(mix(tone(1500, 0.05, release=0.02), scale(noise(0.015, rng), 0.4)), -8),
        "tick_urgent": normalize(mix(tone(2000, 0.06, release=0.025), scale(noise(0.015, rng), 0.4)), -5),
        # Time's up: a soft descending buzzer.
        "time_up": normalize(
            mix(
                scale(tone(220, 0.5, "square", attack=0.01, release=0.5, end_freq=140), 0.35),
                tone(220, 0.5, "triangle", attack=0.01, release=0.5, end_freq=140),
            ),
            -4,
        ),
        # Every letter was used and they all come back: a sparkle.
        "refill": normalize(sequence(*[(i * 0.05, bell(f, 0.25)) for i, f in enumerate([C6, E6, G6, C7])]), -6),
        # Someone won the round: a short arpeggio.
        "round_win": normalize(
            sequence(
                (0.0, tone(C5, 0.16, "triangle")),
                (0.1, tone(E5, 0.16, "triangle")),
                (0.2, tone(G5, 0.16, "triangle")),
                (0.3, mix(tone(C6, 0.45, "triangle", release=0.45), scale(tone(C6 * 2, 0.3), 0.2))),
            ),
            -4,
        ),
        # Someone won the match: a fanfare ending on a held chord.
        "match_win": normalize(
            sequence(
                (0.0, tone(G4, 0.14, "triangle")),
                (0.12, tone(C5, 0.14, "triangle")),
                (0.24, tone(E5, 0.14, "triangle")),
                (0.36, tone(G5, 0.2, "triangle")),
                (
                    0.56,
                    mix(*[tone(f, 0.9, "triangle", attack=0.02, release=0.9, vibrato=0.15) for f in [C5, E5, G5, C6]]),
                ),
            ),
            -3,
        ),
        # A friend joined the online room: two quick rising blips.
        "join": normalize(sequence((0.0, tone(880, 0.08, release=0.05)), (0.07, tone(1320, 0.12, release=0.08))), -7),
    }


def main():
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    for name, samples in build_sounds().items():
        write_wav(name, samples)


if __name__ == "__main__":
    main()
