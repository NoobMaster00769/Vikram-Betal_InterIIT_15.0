"""Deterministic, original synthesized instrument-inspired cues. No external samples.
Run from any directory: python scripts/minigames/generate_echo_audio.py
These are game timbres rather than recordings of acoustic instruments.
"""
from pathlib import Path
import math
import random
import struct
import wave

OUT = Path(__file__).resolve().parents[2] / 'assets/minigames/echoes/audio'
RATE = 44100

def render(name, frequency, kind, duration):
    rng = random.Random(47)
    samples = []
    for i in range(int(RATE * duration)):
        t = i / RATE
        attack = min(1, t / (0.025 if kind == 'flute' else 0.004))
        release = min(1, (duration - t) / 0.065)
        phase = 2 * math.pi * frequency * t
        if kind == 'flute':
            vibrato = 0.015 * math.sin(2 * math.pi * 5 * t)
            value = (math.sin(phase + vibrato) + 0.16 * math.sin(2 * phase)
                     + 0.045 * rng.uniform(-1, 1)) * math.exp(-t * 1.7)
        elif kind == 'string':
            value = sum(math.sin(phase * h * (1 + h * 0.00015))
                        * math.exp(-t * (3 + h * 1.5)) / h for h in range(1, 9))
        elif kind == 'drum':
            value = (math.sin(phase + 5 * (1 - math.exp(-t * 35))) * math.exp(-t * 10)
                     + 0.33 * math.sin(phase * 2.76) * math.exp(-t * 18)
                     + 0.12 * rng.uniform(-1, 1) * math.exp(-t * 65))
        else:
            value = math.sin(phase) * math.exp(-t * 55)
        samples.append(value * attack * release)
    peak = max(abs(x) for x in samples)
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / (name + '.wav')), 'wb') as out:
        out.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
        out.writeframes(b''.join(struct.pack('<h', int(x / peak * 18000)) for x in samples))

if __name__ == '__main__':
    for args in [('sa', 261.63, 'flute', .55), ('re', 293.66, 'flute', .55),
                 ('ga', 329.63, 'string', .65), ('pa', 392, 'string', .65),
                 ('dhin', 155, 'drum', .4), ('na', 310, 'drum', .3),
                 ('tick', 880, 'tick', .1)]:
        render(*args)
