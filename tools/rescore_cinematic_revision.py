"""Replace the rejected stock palette with recuts of the game's existing cinematic themes."""
from pathlib import Path
import json,subprocess
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
RATE=44100
references={
 'opening':'assets/audio/intro/vikram_betal_intro.ogg',
 'reveal':'assets/audio/intro/betal_tree_reveal.ogg',
 'duty':'assets/audio/pabuji/pabuji_wedding_and_duty.ogg',
 'resolve':'assets/audio/marvi/marvi_captivity_and_resolve.ogg'}
audio={}
for name,path in references.items():
 raw=subprocess.check_output(['ffmpeg','-v','error','-i',str(ROOT/path),'-f','f32le','-ar',str(RATE),'-ac','2','-'])
 a=np.frombuffer(raw,dtype='<f4').reshape(-1,2).copy()
 a*=10**(-19/20)/max(1e-6,float(np.sqrt(np.mean(a*a))))
 audio[name]=a

# Each tuple is (existing theme, source offset, musical gain).
cuts={
 'nachiketa_intro':[('opening',0,.9),('duty',3,1),('reveal',2,.85),('reveal',10,1.25),('opening',29,1.15)],
 'nachiketa_mid':[('reveal',0,.85),('opening',15,1.15),('duty',11,1),('reveal',12,1.1),('resolve',20,1.2)],
 'betal_reveal':[('reveal',0,.95),('reveal',6,1.05),('opening',18,1.2),('resolve',25,1.2)],
 'bow_trap':[('reveal',0,1.05),('reveal',3,.7),('opening',19,1.25)],
 'boss_defeat':[('opening',30,1.25),('resolve',5,1),('duty',14,1.15),('resolve',26,1.2)],
 'credits':[('resolve',7,1.05)]}
data={n:json.loads((ROOT/'data'/(n+'.json')).read_text(encoding='utf-8')) for n in cuts}

def schedule(d,offset=0):
 at=offset
 for i,s in enumerate(d['scenes']):
  s['score_time']=round(at,4)
  at+=float(s.get('advance_at',s.get('finish_at',s['duration'])))
  if i+1<len(d['scenes']):
   e=d['scenes'][i+1].get('enter',{})
   if e.get('mode','dip')=='dip':at+=float(e.get('duration',.25))
 return at

# Remove credits for the four rejected tracks, retaining all existing story credits.
roll=data['credits']['scenes'][0]
roll['credits']['blocks']=[b for b in roll['credits']['blocks'] if not b.get('id','').startswith('music_credit')]
roll['duration']=38
roll['cues'][0]['t']=37.5
for d in data.values():schedule(d)
carry=schedule(data['boss_defeat'])+.6
schedule(data['credits'],carry)
lengths={n:schedule(d)+.65 for n,d in data.items() if n not in ['boss_defeat','credits']}
lengths['ending_and_credits']=carry+38+.65
mixes={n:np.zeros((round(t*RATE),2),np.float32) for n,t in lengths.items()}
record=[]
for name,d in data.items():
 mix=mixes['ending_and_credits' if name in ['boss_defeat','credits'] else name]
 for index,s in enumerate(d['scenes']):
  theme,source,gain=cuts[name][index]
  duration=float(s.get('advance_at',s.get('finish_at',s['duration'])))
  tail=.7 if name=='boss_defeat' and index==len(d['scenes'])-1 else .4
  span=duration+tail
  pcm=audio[theme]
  # Crossfade repeated phrases where a long credit roll exceeds the source.
  count=round(span*RATE)
  chunk=np.zeros((count,2),np.float32)
  written=0
  offset=round(source*RATE)
  while written<count:
   amount=min(count-written,len(pcm)-offset)
   chunk[written:written+amount]=pcm[offset:offset+amount]
   written+=amount
   if written<count:
    overlap=min(round(.35*RATE),written)
    written-=overlap
    offset=round(7*RATE)
    amount=min(count-written,len(pcm)-offset)
    incoming=pcm[offset:offset+amount].copy()
    ramp=np.linspace(0,1,min(overlap,amount))[:,None]
    chunk[written:written+len(ramp)]*=1-ramp
    incoming[:len(ramp)]*=ramp
    chunk[written:written+amount]+=incoming
    written+=amount
    offset=round(7*RATE)
  t=np.arange(count)/RATE
  envelope=np.ones(count)*gain
  # Retain presence beneath dialogue; use brief dramatic drops rather than long thin beds.
  if name=='nachiketa_intro' and s['id']=='N3':
   envelope*=np.interp(t,[0,4.8,5.5,5.8,6.5,duration],[.8,1,.45,1.5,1.1,1])
  if name=='nachiketa_mid' and s['id']=='M3':
   envelope*=np.interp(t,[0,2.7,3.1,4.7,7.7,8.1,duration],[1,.5,.9,1.15,.5,1.2,1])
  if name=='bow_trap' and s['id']=='B3':
   envelope*=np.interp(t,[0,5.2,7.2,7.4,7.7,8.6,8.7,11.4,duration],[.85,1,.7,.15,.6,1,1.45,1.6,1.5])
  if name=='boss_defeat' and s['id']=='B1':
   envelope*=np.interp(t,[0,1,5.5,6,8.2,9.5,duration],[1.4,1.1,1.2,.9,.15,.35,.4])
  if name=='boss_defeat' and s['id']=='B2':
   envelope*=np.interp(t,[0,3.8,4.7,5.4,duration],[.8,.9,1.4,1.05,1.15])
  if name=='boss_defeat' and s['id']=='B4':
   envelope*=np.interp(t,[0,4.8,6.2,9.2,duration],[1,1.1,1.5,1.2,1.1])
  edge=min(round(.25*RATE),count//2)
  envelope[:edge]*=np.linspace(0,1,edge)
  envelope[-edge:]*=np.linspace(1,0,edge)
  chunk*=envelope[:,None]
  start=round(float(s['score_time'])*RATE)
  n=min(len(chunk),len(mix)-start)
  mix[start:start+n]+=chunk[:n]
  record.append(dict(sequence=name,scene=s['id'],reference=references[theme],source_seconds=source,timeline_seconds=s['score_time'],gain=gain))

for name,mix in mixes.items():
 peak=float(np.max(np.abs(mix)))
 if peak>.89:mix*=.89/peak
 fade=round(.65*RATE)
 mix[-fade:]*=np.linspace(1,0,fade)[:,None]
 dest=ROOT/'assets/audio/licensed'/(name+'.ogg')
 subprocess.run(['ffmpeg','-y','-v','error','-f','f32le','-ar',str(RATE),'-ac','2','-i','-','-c:a','libvorbis','-q:a','5',str(dest)],input=mix.astype('<f4').tobytes(),check=True)
 print('Replaced',name)
for name,d in data.items():
 (ROOT/'data'/(name+'.json')).write_text(json.dumps(d,indent=2)+'\n',encoding='utf-8')
(ROOT/'data/music_edits.json').write_text(json.dumps({'revision':'cinematic reference recut','references':references,'segments':record},indent=2)+'\n',encoding='utf-8')
