# Puts the sounds tools/emulate/footsteps.luau listed onto its film, each as the game plays it.
#   python3 -I tools/audio/stepmix.py <recordings folder> <scene.json> <film.mp4> <out.mp4> [louder, dB]
import json, subprocess, sys, os
import numpy as np
SR=48000; src,scene,film,out=sys.argv[1:5]; up=10**(float(sys.argv[5] if len(sys.argv)>5 else 0)/20)
S=json.load(open(scene)); root=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../..')
steps=next(e for e in json.load(open(os.path.join(root,'audio/list.json'))) if e['file']=='sprites/steps.mp3')['regions']
name={round(r['start'],3):(k,r['length']) for k,r in steps.items()}
raw=subprocess.run(['ffmpeg','-v','error','-i',os.path.join(root,'audio/sprites/steps.mp3'),'-f','f32le','-ac','1','-ar',str(SR),'-'],capture_output=True,check=True).stdout
pcm=np.frombuffer(raw,np.float32); mix=np.zeros(int((len(S['frames'])/S['fps']+.6)*SR))
for s in S['sounds']:
    k,length=name[round(s['start'],3)]; a=pcm[int(s['start']*SR):int((s['start']+length)*SR)]
    x=np.interp(np.arange(0,len(a)-1,s['speed']),np.arange(len(a)),a)*s['volume']; i=int(s['t']*SR); mix[i:i+len(x)]+=x[:len(mix)-i]
    print('%.2f %s %.2f'%(s['t'],k,s['volume']))
mix*=up; print('peak %.3f'%abs(mix).max())
subprocess.run(['ffmpeg','-v','error','-y','-i',film,'-f','f32le','-ac','1','-ar',str(SR),'-i','-','-c:v','copy','-c:a','aac','-b:a','192k','-shortest',out],input=mix.astype(np.float32).tobytes(),check=True)
