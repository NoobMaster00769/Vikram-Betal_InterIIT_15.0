"""Decode licensed sources and identify musical energy/attack landmarks for the edit."""
from pathlib import Path
import json
import subprocess
import numpy as np
from scipy.signal import find_peaks

ROOT = Path(__file__).resolve().parents[1]
RATE = 22050
report = {}
for path in sorted((ROOT / 'output/music_sources').glob('*.mp3')):
    pcm = subprocess.check_output(['ffmpeg', '-v', 'error', '-i', str(path), '-f', 'f32le', '-ar', str(RATE), '-ac', '1', '-'])
    audio = np.frombuffer(pcm, dtype='<f4')
    hop = RATE // 10
    frames = audio[:len(audio)//hop*hop].reshape(-1, hop)
    rms = np.sqrt(np.mean(frames**2, axis=1))
    attacks = np.maximum(0, np.diff(rms, prepend=rms[0]))
    peaks, _ = find_peaks(attacks, distance=hop and 15)
    strongest = sorted(peaks, key=lambda i: attacks[i], reverse=True)[:16]
    # One-second RMS shows the contrast between sparse and full arrangements.
    seconds = audio[:len(audio)//RATE*RATE].reshape(-1,RATE)
    energy = np.sqrt(np.mean(seconds**2,axis=1))
    entry = {'duration': round(len(audio)/RATE,3), 'rms_db': round(float(20*np.log10(np.sqrt(np.mean(audio**2))+1e-9)),2),
             'attacks': sorted([round(int(i)*hop/RATE,3) for i in strongest]),
             'quiet_seconds': sorted(np.argsort(energy)[3:13].tolist()),
             'loud_seconds': sorted(np.argsort(energy)[-10:].tolist())}
    report[path.stem] = entry
    print(path.stem, json.dumps(entry))
(ROOT/'output/music_sources/analysis.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
