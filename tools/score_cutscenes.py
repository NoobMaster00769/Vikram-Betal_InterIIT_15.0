"""Render the approved licensed soundtrack edits; retain sources in output/music_sources.

Requires ffmpeg and numpy. Run from any directory with `python tools/score_cutscenes.py`.
The edit list and scene envelopes are written to data/music_edits.json for review.
"""
from pathlib import Path
import json
import subprocess
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
RATE = 44100
SOURCES = ROOT/'output/music_sources'
DEST = ROOT/'assets/audio/licensed'
DEST.mkdir(parents=True,exist_ok=True)
sources = {}
for name in ['dhaka','mystical_tale','indian_cinematic','hope_mantra']:
    raw = subprocess.check_output(['ffmpeg','-v','error','-i',str(SOURCES/(name+'.mp3')),'-f','f32le','-ar',str(RATE),'-ac','2','-'])
    pcm = np.frombuffer(raw,dtype='<f4').reshape(-1,2).copy()
    rms = np.sqrt(np.mean(pcm**2))
    pcm *= 10**(-22/20)/max(rms,1e-6)
    sources[name] = pcm

def load(name):
    return json.loads((ROOT/'data'/(name+'.json')).read_text(encoding='utf-8'))

def save(name,data):
    (ROOT/'data'/(name+'.json')).write_text(json.dumps(data,indent=2,ensure_ascii=True)+'\n',encoding='utf-8')

def schedule(data,offset=0):
    at=offset
    for i,scene in enumerate(data['scenes']):
        scene['score_time']=round(at,4)
        at+=float(scene.get('advance_at',scene.get('finish_at',scene['duration'])))
        if i+1<len(data['scenes']):
            enter=data['scenes'][i+1].get('enter',{})
            if enter.get('mode','dip')=='dip': at+=float(enter.get('duration',.25))
    return at

def segment(track,scene,source,start=0,end=None,gain=1,fade=.2,**extra):
    return dict(track=track,scene=scene,source=source,start=start,end=end,gain=gain,fade=fade,**extra)

edits={
 'nachiketa_intro':[
  segment('mystical_tale','N0',0,gain=.38),
  segment('mystical_tale','N1',6.5,gain=.72),
  segment('mystical_tale','N2',62,gain=.38),
  segment('mystical_tale','N3',30.2,gain=.8),
  segment('dhaka','N3',134,start=4.8,gain=.6,fade=.7),
  segment('dhaka','N4',80.2,gain=1.05,fade=.7)],
 'nachiketa_mid':[
  segment('dhaka','M0',0,gain=.75),
  segment('dhaka','M1',36.9,gain=1.25,fade=.08),
  segment('dhaka','M2',49.8,gain=1.05),
  segment('dhaka','M3',75,gain=.85),
  segment('dhaka','M4',183.1,gain=1.25,fade=.08)],
 'betal_reveal':[
  segment('dhaka','R0',0,gain=.75),
  segment('dhaka','R1',36.9,gain=1.1),
  segment('dhaka','R2',137.1,gain=1.25),
  segment('dhaka','R3',202.4,gain=1.1)],
 'bow_trap':[
  segment('dhaka','B1',7,gain=.85),
  segment('dhaka','B2',227,gain=.42),
  segment('dhaka','B3',75,gain=.8,end=8.7),
  # Source attack 45.0 lands on the ascetic's 8.7-second rise.
  segment('indian_cinematic','B3',45,start=8.7,gain=1.45,fade=.025)],
 'boss_defeat':[
  segment('indian_cinematic','B1',57,start=0,end=2.4,gain=.95,fade=.04),
  segment('dhaka','B1',219.6,start=1.5,end=10,gain=.8,fade=1.1),
  # Quiet source 70.3 grows into source attack 75.0 at release 4.7.
  segment('hope_mantra','B2',70.3,gain=.9,fade=.5),
  # Attacks 81.2 and 95.9 align with tale 2.6 and title 6.2.
  segment('hope_mantra','B3',78.6,gain=1.1,fade=.12),
  segment('hope_mantra','B4',89.7,gain=1.05,fade=.12)],
 'credits':[
  segment('hope_mantra','C1',102.3,start=0,end=10.2,gain=1.05,fade=.15),
  segment('hope_mantra','C1',49.9,start=9.3,gain=1.05,fade=.9)]}

# Musical gain envelopes are authored in shot-local seconds, after source normalization.
envelopes={
 'nachiketa_intro':{'N0':[[0,.3],[.8,.6],[3.2,.6]],'N3':[[0,.5],[4.3,.7],[5.55,.22],[5.8,1.3],[6.5,.65],[8,.35]],'N4':[[0,.7],[1,.85],[5.8,.9],[7,.3]]},
 'nachiketa_mid':{'M0':[[0,.45],[4.8,.7],[6,.75]],'M1':[[0,.7],[.5,1.1],[1.8,.7],[7,.7]],'M3':[[0,.65],[2.75,.15],[3.35,.5],[4.7,.7],[7.75,.15],[8.2,.7],[11.2,.7]],'M4':[[0,.7],[.6,1],[8.5,.85],[10.4,.5],[13.4,.2]]},
 'betal_reveal':{'R1':[[0,.6],[3.1,.3],[3.6,.95],[7,.95]],'R2':[[0,.7],[3.6,.8],[6.5,.4],[6.8,1.05],[9.5,1],[12,.75]],'R3':[[0,.6],[6,.65],[6.4,1],[8.5,1],[9.6,.5]]},
 'bow_trap':{'B1':[[0,.65],[5.2,.5],[6.4,1],[7.3,.65],[9.6,.9],[10.2,.65],[14,.6]],'B2':[[0,.5],[.5,.3],[5.5,.4]],'B3':[[0,.65],[5.2,.45],[7.25,.08],[7.4,.03],[7.8,.2],[8.6,.45],[8.7,1.15],[9.3,.7],[10.8,.65],[11.4,1.25],[12.6,1.25]]},
 'boss_defeat':{'B1':[[0,1],[2.2,.65],[5.5,.8],[6,.5],[8.2,.03],[10,.02],[12,.02]],'B2':[[0,.45],[3.8,.55],[4.7,1.1],[5.4,.75],[8,.85]],'B3':[[0,.75],[2.6,1.05],[3.6,.85],[4.2,1.05],[5.2,.85],[5.8,1.1],[7,.9],[8,.65],[10,1],[11,1]],'B4':[[0,.85],[.5,.65],[3.5,.65],[5.6,.85],[6.2,1.2],[9.2,1],[12,1]]},
 'credits':{'C1':[[0,1],[43,1],[48,.05]]}}

data={name:load(name) for name in edits}
# Include music credit blocks without inventing contributor identities.
roll=data['credits']['scenes'][0]
roll['duration']=48
blocks=roll['credits']['blocks']
blocks[:]=[b for b in blocks if not b.get('id','').startswith('music_credit')]
blocks[4:4]=[
 {'id':'music_credit_pixabay','text':'MUSIC\nMystical Tale / Hope Mantra\nSonican (Dvir Silverstone)\nIndian Cinematic - Stereo_Color\nMusic via Pixabay','font_size':32,'height':260,'gap':90},
 {'id':'music_credit_dhaka','text':'Dhaka - Kevin MacLeod\nincompetech.com\nCC BY 4.0 - creativecommons.org/licenses/by/4.0/\nMusic edited and mixed for Kath\u0101 Reborn','font_size':28,'height':210,'gap':110}]
roll['cues'][0]['t']=47.5
for name in data: schedule(data[name])
ending_end=schedule(data['boss_defeat'])+.6
schedule(data['credits'],ending_end)
lengths={name:schedule(data[name])+.65 for name in data if name not in ['boss_defeat','credits']}
lengths['ending_and_credits']=ending_end+48+.65
mixes={name:np.zeros((round(length*RATE),2),np.float32) for name,length in lengths.items()}
report=[]
for name,segments in edits.items():
    mix=mixes['ending_and_credits' if name in ['boss_defeat','credits'] else name]
    for edit in segments:
        scene=next(s for s in data[name]['scenes'] if s['id']==edit['scene'])
        duration=float(scene.get('advance_at',scene.get('finish_at',scene['duration'])))
        end=duration if edit['end'] is None else float(edit['end'])
        # Leave a tail through scene dips; adjacent phrases use short crossfades.
        scene_index=data[name]['scenes'].index(scene)
        dip=0.0
        if scene_index+1<len(data[name]['scenes']):
            enter=data[name]['scenes'][scene_index+1].get('enter',{})
            if enter.get('mode','dip')=='dip': dip=float(enter.get('duration',.25))
        if name=='boss_defeat' and scene_index==len(data[name]['scenes'])-1: dip=.6
        span=max(.01,end-float(edit['start']))+dip+.18
        start=float(scene['score_time'])+float(edit['start'])
        source=sources[edit['track']]
        a=round(float(edit['source'])*RATE)
        count=min(round(span*RATE),len(source)-a,len(mix)-round(start*RATE))
        clip=source[a:a+count].copy()
        local=np.arange(count)/RATE+float(edit['start'])
        envelope=envelopes.get(name,{}).get(scene['id'],[[0,1],[duration,1]])
        gain=np.interp(local,[p[0] for p in envelope],[p[1] for p in envelope])
        fade=min(round(float(edit['fade'])*RATE),count//2)
        if fade:
            gain[:fade]*=np.linspace(0,1,fade)
            # Keep music through the ending -> credits boundary with a crossfade.
            gain[-fade:]*=np.linspace(1,0,fade)
        clip*=gain[:,None]*float(edit['gain'])
        offset=round(start*RATE)
        mix[offset:offset+count]+=clip
        report.append(dict(sequence=name,scene=scene['id'],track=edit['track'],source_seconds=edit['source'],timeline_seconds=round(start,4),duration=round(count/RATE,4),gain=edit['gain']))

for name,mix in mixes.items():
    # Gentle safety limiting, then a short click-free fade at sequence boundaries.
    peak=float(np.max(np.abs(mix)))
    if peak>.78: mix*=.78/peak
    fade=min(round(.12*RATE),len(mix)//2)
    mix[:fade]*=np.linspace(0,1,fade)[:,None]
    tail=round(.65*RATE)
    mix[-tail:]*=np.linspace(1,0,tail)[:,None]
    out=DEST/(name+'.ogg')
    subprocess.run(['ffmpeg','-y','-v','error','-f','f32le','-ar',str(RATE),'-ac','2','-i','-','-c:a','libvorbis','-q:a','5',str(out)],input=mix.astype('<f4').tobytes(),check=True)
    print('Rendered',out.name,round(len(mix)/RATE,3),'seconds; peak',round(20*np.log10(np.max(np.abs(mix))+1e-9),2),'dBFS')

for name,d in data.items():
    filename='ending_and_credits' if name in ['boss_defeat','credits'] else name
    d['settings']['score']={'path':'res://assets/audio/licensed/'+filename+'.ogg','volume_db':0,'fade_in':.35,'bus':'Master'}
    if name=='boss_defeat': d['settings']['score']['continue_to']='credits'
    # Retain SFX and ambience, but stop stacking unedited placeholder music tracks.
    for scene in d['scenes']:
        for cue in scene.get('audio',[]):
            if cue.get('name') in ['dawn_music','credits_music','ritual_hum']:
                cue['path']=None
            if cue.get('name') in ['ritual_drone','drone','dark_chant','ritual_drums','heartbeat'] and cue.get('action','play')=='play':
                cue['volume_db']=min(float(cue.get('volume_db',-10)),-24)
    save(name,d)
(ROOT/'data/music_edits.json').write_text(json.dumps({'normalization_rms_db':-22,'segments':report,'envelopes':envelopes},indent=2)+'\n',encoding='utf-8')
