# Writes the exhaust's crackles (client/Exhaust): original, made here from a falling sine and a little
# filtered air, no samples. Soft and round (Kegan: every sound soft, warm, no harsh highs, no clicks): a
# muffled "pup" from under the back of the car, never a bang.
#
#   python3 -I tools/audio/exhaustfx.py <recordings folder>     (needs numpy, ffmpeg)
#
# writes <folder>/exhaust/<name>.mp3; then `node tools/audio/build.mjs <folder> --exhaust` packs them.
#   exhaust-pop-1 .. 6    one crackle each, a little different, as you lift off
#   exhaust-shift-1, 2    the deeper one of a flat-out gear change
import os, subprocess, sys
import numpy as np

SR=48000; rng=np.random.default_rng(69)
T=lambda s: np.arange(int(s*SR))/SR
def band(x,lo,hi):   # zero-phase, log-smooth
    X=np.fft.rfft(x,2*len(x)); f=np.fft.rfftfreq(2*len(x),1/SR)+1
    return np.fft.irfft(X/(1+(f/hi)**4)/(1+(lo/f)**4))[:len(x)]
rise=lambda t,a: np.where(t<a,.5-.5*np.cos(np.pi*np.minimum(t,a)/a),1)
def pop(f0,f1,d,air,hi,s=.42):
    t=T(s); f=f1+(f0-f1)*np.exp(-t/.018)
    body=np.sin(2*np.pi*np.cumsum(f)/SR)*np.exp(-t/d)*rise(t,.004)
    second=.35*np.sin(2*np.pi*np.cumsum(f*1.98)/SR+.7)*np.exp(-t/(d*.55))*rise(t,.004)
    puff=band(rng.standard_normal(len(t)),180,hi); puff/=abs(puff).max()
    puff*=np.exp(-t/(d*.6))*rise(t,.005)
    return body+second+air*puff
def pipe(x,ms,g):    # the pipe's own hollow ring: a few quiet, darker repeats
    out=x.copy()
    for k in range(1,5):
        n=int(ms*k*SR/1000); out[n:]+=x[:-n]*(-g)**k
    return out
def room(x,mix,rt):
    out=[]
    for _ in range(2):
        n=int(rt*SR); t=np.arange(n)/SR
        ir=band(rng.standard_normal(n),120,1500)*np.exp(-6.9*t/rt)*rise(t,.008); ir/=np.sqrt((ir**2).sum())
        N=len(x)+n; out.append(x+mix*np.fft.irfft(np.fft.rfft(x,N)*np.fft.rfft(ir,N),N)[:len(x)])
    return np.array(out)
S={}
for i,(f0,f1,d,air,hi,ms) in enumerate(((210,92,.034,.55,1500,4.1),(240,104,.028,.7,1800,3.6),(190,84,.040,.45,1300,4.6),(260,112,.025,.8,2000,3.3),(200,96,.036,.6,1600,3.9),(225,88,.031,.65,1700,4.3)),1):
    S[f'exhaust-pop-{i}']=(room(pipe(pop(f0,f1,d,air,hi),ms,.34),.22,.28),2300,-31)
for i,(f0,f1,d,air,hi,ms) in enumerate(((165,62,.062,.5,1200,5.2),(180,68,.056,.6,1350,4.8)),1):
    S[f'exhaust-shift-{i}']=(room(pipe(pop(f0,f1,d,air,hi,.55),ms,.38),.24,.36),1900,-28.5)
OUT=os.path.join(sys.argv[1],'exhaust'); os.makedirs(OUT,exist_ok=True)
def loud(x):         # loudest 0.1 s, weighted roughly like the ear
    y=np.array([band(c,120,7000) for c in x]); n=int(.1*SR); return 10*np.log10(np.convolve((y**2).mean(0),np.ones(n)/n).max()+1e-12)
for k,(b,hi,db) in S.items():
    b=np.array([band(c,42,hi) for c in b]); f=int(.12*SR); b[:,-f:]*=.5+.5*np.cos(np.linspace(0,np.pi,f))
    n=int(.0025*SR); b[:,:n]*=.5-.5*np.cos(np.linspace(0,np.pi,n))
    b*=10**((db-loud(b))/20)
    X=abs(np.fft.rfft(b[0]))**2; fr=np.fft.rfftfreq(b.shape[1],1/SR)
    print(k,'peak %.3f'%abs(b).max(),'over 3 kHz %.1f dB'%(10*np.log10(X[fr>3000].sum()/X.sum())),'biggest step %.4f'%abs(np.diff(b)).max(),'ends at %.6f'%abs(b[:,-1]).max())
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ac','2','-ar',str(SR),'-i','-','-b:a','192k',os.path.join(OUT,f'{k}.mp3')],input=b.T.astype(np.float32).tobytes(),check=True)
