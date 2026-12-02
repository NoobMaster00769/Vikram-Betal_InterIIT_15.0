"""Build the approved replacement soundtrack with continuous, even cutscene beds.

Run: python tools/smooth_cutscene_scores.py (ffmpeg and numpy required).
Original downloads stay in output/music_sources/incompetech (not exported).
Track provenance is in docs/music/replacement_source_manifest.json.
"""
from pathlib import Path
import json
import hashlib
import re
import subprocess
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
RATE = 44100
DEST = ROOT / 'assets/audio/mixed'
DEST.mkdir(parents=True, exist_ok=True)
PALETTE = {
    'intro_opening': 'Ritual',
    'intro_sequence': 'Ritual',
    'betal_tree_encounter': 'Night of Chaos',
    'nachiketa_intro': 'Thunderbird',
    'nachiketa_mid': 'Long Note Two',
    'marvi_intro': 'Sovereign',
    'pabuji_intro': 'Eastern Thought',
    'betal_reveal': 'Lightless Dawn',
    'bow_trap': 'Intrepid',
    'boss_defeat': 'At Rest',
    'credits': 'At Rest',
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
                if data['scenes'][i+1].get('transition', 'dip') != 'hard':
                    at += float(data['settings'].get('transition_seconds', .3))
    return at


def source_audio(theme):
    path = ROOT / 'output/music_sources/incompetech' / (theme.lower().replace(' ', '_')+'.mp3')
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
    # Remove download padding before a phrase starts; keep a short natural lead-in.
    active = np.flatnonzero(rms > .001)
    if len(active):
        first = max(0, int(starts[active[0]])-RATE//4)
        last = min(len(audio), int(starts[active[-1]])+hop+RATE//4)
        audio = audio[first:last]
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
    manifest = json.loads((ROOT/'docs/music/replacement_source_manifest.json').read_text(encoding='utf-8'))
    sources = {s['title']: s for s in manifest}
    for source in manifest:
        path = ROOT/source['path']
        if hashlib.sha256(path.read_bytes()).hexdigest() != source['sha256']:
            raise ValueError('Source download hash mismatch: '+source['title'])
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
        if name == 'intro_sequence':
            # One deliberate theme change at the tree, never a new song per shot.
            if 'Night of Chaos' not in cache:
                cache['Night of Chaos'] = source_audio('Night of Chaos')
            at = next(s['score_time'] for s in data[name]['scenes'] if s['id'] == 'S4')
            start = max(0, round((at-1.5)*RATE))
            incoming = extend(cache['Night of Chaos'], (len(mix)-start)/RATE)
            blend = min(3*RATE, len(incoming))
            ramp = np.linspace(0, 1, blend)[:, None]
            mix[start:start+blend] = mix[start:start+blend]*(1-ramp)+incoming[:blend]*ramp
            mix[start+blend:] = incoming[blend:len(mix)-start]
        mix *= min(1, 10**(-3/20) / max(1e-6, float(np.max(np.abs(mix)))))
        fade = min(2*RATE, len(mix)//2)
        mix[:fade] *= np.linspace(0, 1, fade)[:, None]
        mix[-fade:] *= np.linspace(1, 0, fade)[:, None]
        out = DEST / f'{filename}.ogg'
        subprocess.run(['ffmpeg', '-y', '-v', 'error', '-f', 'f32le', '-ar', str(RATE),
            '-ac', '2', '-i', '-', '-af', 'loudnorm=I=-24:TP=-3:LRA=6', '-ar', str(RATE), '-c:a', 'libvorbis', '-q:a', '5', str(out)],
            input=mix.astype('<f4').tobytes(), check=True)
        report.append(dict(sequence=name, title=theme, source_url=sources[theme]['source_url'],
                           duration=round(len(mix)/RATE, 3), continuous=True))
        print('Rendered', filename, round(len(mix)/RATE, 2), 'seconds', flush=True)
    for name, d in data.items():
        score = d['settings']['score']
        score.update(path=f"res://assets/audio/mixed/{'ending_and_credits' if name in ('boss_defeat', 'credits') else name}.ogg",
                     volume_db=-1.0, fade_in=1.5, fade_out=1.8, crossfade=1.2)
        source = sources[PALETTE[name]]
        score.update({key: source[key] for key in ('title', 'artist', 'source_url', 'license_url')})
        score['source_tracks'] = ['Ritual', 'Night of Chaos'] if name == 'intro_sequence' else [source['title']]
        for scene in d['scenes']:
            for cue in scene.get('audio', []):
                if cue.get('name') in ('drone', 'ritual_drone', 'dark_chant', 'ritual_drums', 'heartbeat'):
                    cue['volume_db'] = min(float(cue.get('volume_db', -10)), -30)
        if name in ('intro_opening', 'intro_sequence', 'betal_tree_encounter'):
            # These editor-authored definitions use mixed indentation; retain it.
            padding = re.search(r'(?m)^([\t ]*)"score":', original[name])[1]
            raw = re.sub(r'("score":\s*)\{[^{}]*\}', lambda m: m[1]+json.dumps(score, indent=2).replace('\n','\n'+padding), original[name], count=1)
            markers = iter(s['score_time'] for s in d['scenes'])
            raw = re.sub(r'("score_time":\s*)[\d.]+', lambda m: m[1]+str(next(markers)), raw)
        else:
            raw = json.dumps(d, indent=2, ensure_ascii=True)+'\n'
        (ROOT/'data'/f'{name}.json').write_text(raw, encoding='utf-8')
    (ROOT/'data/music_edits.json').write_text(json.dumps(dict(
        revision='approved Kevin MacLeod replacement soundtrack', target_lufs=-24, true_peak_target_db=-3,
        story_order=['nachiketa', 'marvi', 'pabuji'], loop_crossfade_seconds=3, segments=report), indent=2)+'\n', encoding='utf-8')


if __name__ == '__main__':
    main()
