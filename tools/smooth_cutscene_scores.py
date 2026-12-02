"""Build continuous, even cutscene beds from existing project themes.

Run: python tools/smooth_cutscene_scores.py (ffmpeg and numpy required).
Original music stays untouched. Replacement track suggestions are in docs/music.
"""
from pathlib import Path
import json
import re
import subprocess
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
RATE = 44100
DEST = ROOT / 'assets/audio/mixed'
DEST.mkdir(parents=True, exist_ok=True)
PALETTE = {
    'intro_opening': 'intro/cremation_opening',
    'intro_sequence': 'intro/vikram_betal_intro',
    'betal_tree_encounter': 'intro/betal_tree_reveal',
    'pabuji_intro': 'pabuji/pabuji_wedding_and_duty',
    'marvi_intro': 'marvi/marvi_captivity_and_resolve',
    'nachiketa_intro': 'pabuji/pabuji_wedding_and_duty',
    'nachiketa_mid': 'marvi/marvi_captivity_and_resolve',
    'betal_reveal': 'intro/betal_tree_reveal',
    'bow_trap': 'intro/betal_tree_reveal',
    'boss_defeat': 'marvi/marvi_captivity_and_resolve',
    'credits': 'marvi/marvi_captivity_and_resolve',
}


def shot_length(scene, settings):
    """Match SubtitlePlayer.playback_rate, including the last caption's hold."""
    end = min(float(scene['duration']), float(scene.get('advance_at', float('inf'))),
              float(scene.get('finish_at', float('inf'))))
    lines = scene.get('subtitles', [])
    sub = settings.get('subtitles', {})
    rate = 1.0
    for i, line in enumerate(lines):
        text = line.get('text', '').strip()
        if not text:
            continue
        reveal = max(1, float(line.get('characters_per_second', sub.get('characters_per_second', 38))))
        reading = max(1.5, .6 + len(text.split()) / 3, len(text) / reveal + .7) + float(sub.get('fade', .3))
        next_at = float(lines[i+1].get('t', end)) if i+1 < len(lines) else end
        rate = min(rate, max(.01, next_at-float(line.get('t', 0))) / reading)
    return end / rate


def schedule(data, offset=0):
    at = offset
    for i, scene in enumerate(data['scenes']):
        scene['score_time'] = round(at, 4)
        at += shot_length(scene, data['settings'])
        if i+1 < len(data['scenes']):
            enter = data['scenes'][i+1].get('enter', {})
            # Plain IntroSequence uses the settings transition; story renderers use enter.
            if data.get('renderer_type') or data.get('id') in ('pabuji_intro', 'marvi_intro'):
                if enter.get('mode', 'dip') == 'dip':
                    at += float(enter.get('duration', .25))
            else:
                at += float(data['settings'].get('transition_seconds', .3))
    return at


def source_audio(theme):
    path = ROOT / ('assets/audio/' + theme + '.ogg')
    raw = subprocess.check_output(['ffmpeg', '-v', 'error', '-i', str(path), '-af',
        'highpass=f=45,acompressor=threshold=0.1:ratio=2:attack=80:release=800:makeup=1',
        '-f', 'f32le', '-ar', str(RATE), '-ac', '2', '-'])
    audio = np.frombuffer(raw, dtype='<f4').reshape(-1, 2).copy()
    # Slow level riding: preserve phrasing while controlling source swells.
    hop = RATE // 4
    starts = np.arange(0, len(audio), hop)
    rms = np.array([np.sqrt(np.mean(audio[s:s+hop]**2)) for s in starts])
    rms = np.convolve(np.pad(rms, (4, 4), mode='edge'), np.ones(9)/9, mode='valid')
    gain = np.clip(10**(-24/20) / np.maximum(rms, .005), .35, 3.0)
    audio *= np.interp(np.arange(len(audio)), starts, gain)[:, None]
    return audio


def extend(audio, duration):
    count = int(np.ceil(duration * RATE))
    overlap = min(3*RATE, len(audio)//4)
    # Repeat only when necessary, with a three-second overlap instead of a hard loop.
    result = audio.copy()
    while len(result) < count:
        ramp = np.linspace(0, 1, overlap, dtype=np.float32)[:, None]
        result[-overlap:] = result[-overlap:] * (1-ramp) + audio[:overlap] * ramp
        result = np.concatenate((result, audio[overlap:]))
    return result[:count]


def main():
    original = {name: (ROOT/'data'/f'{name}.json').read_text(encoding='utf-8') for name in PALETTE}
    data = {name: json.loads(raw) for name, raw in original.items()}
    ends = {name: schedule(d) for name, d in data.items()}
    carry = ends['boss_defeat'] + .6
    ends['credits'] = schedule(data['credits'], carry)
    report = []
    cache = {}
    for name, theme in PALETTE.items():
        if name == 'credits':
            continue
        if theme not in cache:
            cache[theme] = source_audio(theme)
        filename = 'ending_and_credits' if name == 'boss_defeat' else name
        end = ends['credits'] if name == 'boss_defeat' else ends[name]
        # Guard room covers transition frames and future caption timing adjustments.
        mix = extend(cache[theme], end + 12)
        mix *= min(1, 10**(-3/20) / max(1e-6, float(np.max(np.abs(mix)))))
        fade = min(2*RATE, len(mix)//2)
        mix[:fade] *= np.linspace(0, 1, fade)[:, None]
        mix[-fade:] *= np.linspace(1, 0, fade)[:, None]
        out = DEST / f'{filename}.ogg'
        subprocess.run(['ffmpeg', '-y', '-v', 'error', '-f', 'f32le', '-ar', str(RATE),
            '-ac', '2', '-i', '-', '-c:a', 'libvorbis', '-q:a', '5', str(out)],
            input=mix.astype('<f4').tobytes(), check=True)
        report.append(dict(sequence=name, reference=f'assets/audio/{theme}.ogg',
                           duration=round(len(mix)/RATE, 3), continuous=True))
        print('Rendered', filename, round(len(mix)/RATE, 2), 'seconds', flush=True)
    for name, d in data.items():
        score = d['settings']['score']
        score.update(path=f"res://assets/audio/mixed/{'ending_and_credits' if name in ('boss_defeat', 'credits') else name}.ogg",
                     volume_db=-1.0, fade_in=1.5, fade_out=1.8, crossfade=1.2)
        for scene in d['scenes']:
            for cue in scene.get('audio', []):
                if cue.get('name') in ('drone', 'ritual_drone', 'dark_chant', 'ritual_drums', 'heartbeat'):
                    cue['volume_db'] = min(float(cue.get('volume_db', -10)), -30)
        if name in ('intro_opening', 'intro_sequence', 'betal_tree_encounter'):
            # These editor-authored definitions use mixed indentation; retain it.
            raw = re.sub(r'("score":\s*)\{[^{}]*\}', lambda m: m[1]+json.dumps(score, indent=2), original[name], count=1)
            markers = iter(s['score_time'] for s in d['scenes'])
            raw = re.sub(r'("score_time":\s*)[\d.]+', lambda m: m[1]+str(next(markers)), raw)
        else:
            raw = json.dumps(d, indent=2, ensure_ascii=True)+'\n'
        (ROOT/'data'/f'{name}.json').write_text(raw, encoding='utf-8')
    (ROOT/'data/music_edits.json').write_text(json.dumps(dict(
        revision='continuous balanced beds', target_rms_db=-24, peak_ceiling_db=-3,
        loop_crossfade_seconds=3, segments=report), indent=2)+'\n', encoding='utf-8')


if __name__ == '__main__':
    main()
