"""Verify audible contrast at the authored story beats in the rendered Ogg files."""
from pathlib import Path
import json
import subprocess
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
RATE=22050
tracks={}
for name in ['nachiketa_intro','nachiketa_mid','betal_reveal','bow_trap','ending_and_credits']:
    pcm=subprocess.check_output(['ffmpeg','-v','error','-i',str(ROOT/'assets/audio/licensed'/(name+'.ogg')),'-f','f32le','-ar',str(RATE),'-ac','1','-'])
    tracks[name]=np.frombuffer(pcm,dtype='<f4')

def marker(sequence,scene):
    d=json.loads((ROOT/'data'/(sequence+'.json')).read_text(encoding='utf-8'))
    return next(s['score_time'] for s in d['scenes'] if s['id']==scene)

def energy(track,time,width=.35):
    a=tracks[track][int(time*RATE):int((time+width)*RATE)]
    return float(20*np.log10(np.sqrt(np.mean(a*a))+1e-9))

checks=[
 ('Ascetic rise above Betal whisper','bow_trap',marker('bow_trap','B3')+8.7,marker('bow_trap','B2')+1),
 ('Ward impact drops below buildup','bow_trap',marker('bow_trap','B3')+6.8,marker('bow_trap','B3')+7.35),
 ('Release grows out of quiet anticipation','ending_and_credits',marker('boss_defeat','B2')+4.7,marker('boss_defeat','B2')+.4),
 ('Ash collapse resolves into silence','ending_and_credits',marker('boss_defeat','B1')+5,marker('boss_defeat','B1')+9),
 ('Dawn title swells above dialogue','ending_and_credits',marker('boss_defeat','B4')+6.2,marker('boss_defeat','B4')+3.5),
 ('Father anger accents the warning','nachiketa_intro',marker('nachiketa_intro','N3')+5.8,marker('nachiketa_intro','N3')+5.4),
]
report=[]
for label,track,high,low in checks:
    louder=energy(track,high)
    quieter=energy(track,low)
    ok=louder-quieter>2
    report.append({'beat':label,'high_db':round(louder,2),'low_db':round(quieter,2),'contrast_db':round(louder-quieter,2),'passed':ok})
    print(('PASS' if ok else 'FAIL')+': '+label+f' ({louder-quieter:.1f} dB contrast)')
(ROOT/'output/music_alignment.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
raise SystemExit(0 if all(r['passed'] for r in report) else 1)
