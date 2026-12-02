"""Measure the decoded runtime scores, including loudness, peaks and coverage."""
from pathlib import Path
import json
import subprocess
import sys
sys.dont_write_bytecode = True
from smooth_cutscene_scores import PALETTE, shot_length

ROOT = Path(__file__).resolve().parents[1]


def main():
    report = []
    failures = []
    for path in sorted((ROOT/'assets/audio/mixed').glob('*.ogg')):
        run = subprocess.run(['ffmpeg', '-hide_banner', '-i', str(path), '-af',
            'loudnorm=I=-24:TP=-3:LRA=6:print_format=json', '-f', 'null', '-'],
            capture_output=True, text=True, check=True)
        stats, _ = json.JSONDecoder().raw_decode(run.stderr[run.stderr.rfind('{'):])
        duration = float(subprocess.check_output(['ffprobe','-v','error','-show_entries',
            'format=duration','-of','default=noprint_wrappers=1:nokey=1',str(path)]))
        item = dict(track=path.stem, lufs=float(stats['input_i']), true_peak_db=float(stats['input_tp']),
                    loudness_range=float(stats['input_lra']), duration=round(duration, 3))
        report.append(item)
        if abs(item['lufs']+24) > 1.5 or item['true_peak_db'] > -2.5:
            failures.append(path.stem + ': loudness or peak outside mix targets')
        print(json.dumps(item), flush=True)
    by_name = {r['track']:r for r in report}
    for name in PALETTE:
        data = json.loads((ROOT/'data'/f'{name}.json').read_text(encoding='utf-8'))
        track = Path(data['settings']['score']['path']).stem
        for scene in data['scenes']:
            required = scene['score_time'] + shot_length(scene, data['settings']) + 1.8
            if by_name[track]['duration'] < required:
                failures.append(f'{name}/{scene["id"]}: music ends before the visual fade')
    (ROOT/'output/music_smooth_levels.json').write_text(json.dumps(dict(tracks=report,failures=failures),indent=2)+'\n')
    for failure in failures:
        print('FAIL:', failure)
    print('MIX CHECKS:', len(failures), 'failure(s)')
    raise SystemExit(bool(failures))


if __name__ == '__main__':
    main()
