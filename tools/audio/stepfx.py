# Writes players' footsteps (client/Footsteps): original, made here from filtered noise and a low, short
# thump, no samples. Soft and round (Kegan: every sound soft, warm, in the background, no harsh highs).
#
#   python3 -I tools/audio/stepfx.py <recordings folder>     (needs numpy, ffmpeg)
#
# writes <folder>/steps/<name>.mp3; then `node tools/audio/build.mjs <folder> --steps` packs them.
#   step-hard-1 .. 4    road, sidewalk, floor tiles: a soft sole, heel then toe
#   step-grass-1 .. 4   blades brushing over soft ground
#   step-earth-1 .. 4   sand and dirt: a dull grainy press
#   step-wood-1 .. 4    boards, with the hollow under them
#   step-snow-1 .. 4    a slow, packed crunch
#   step-land-1, 2      the weight of a landing, laid under that ground's own step
import os, subprocess, sys
import numpy as np

SR=48000; rng=np.random.default_rng(1601)
T=lambda s: np.arange(int(s*SR))/SR
def band(x,lo,hi):   # zero-phase, log-smooth
    X=np.fft.rfft(x,2*len(x)); f=np.fft.rfftfreq(2*len(x),1/SR)+1
    return np.fft.irfft(X/(1+(f/hi)**4)/(1+(lo/f)**4))[:len(x)]
rise=lambda t,a: np.where(t<a,.5-.5*np.cos(np.pi*np.clip(t,0,a)/a),1)
def hit(t,at,a,d): u=t-at; return np.where(u>0,np.exp(-np.maximum(u,0)/d)*rise(np.maximum(u,0),a),0)
def air(t,lo,hi): x=band(rng.standard_normal(len(t)),lo,hi); return x/np.sqrt((x**2).mean())
def thump(t,at,f0,f1,d):
    u=np.maximum(t-at,0); f=f1+(f0-f1)*np.exp(-u/.02)
    return np.sin(2*np.pi*np.cumsum(f)/SR)*hit(t,at,.006,d)
def grains(t,n,at,span,lo,hi,d):   # many tiny soft crumbles
    x=np.zeros(len(t))
    for _ in range(n):
        x+=air(t,lo,hi)*hit(t,at+span*rng.beta(1.6,2.4),.0035,d*rng.uniform(.5,1.4))*rng.uniform(.25,1)
    return x
J=lambda a,b: rng.uniform(a,b)
def hard():
    t=T(.3); g=J(.05,.07); k=J(.9,1.1)
    return thump(t,.004,150*k,78*k,.026)+.30*air(t,250,1500*k)*hit(t,.004,.004,.016)+.16*air(t,400,2200*k)*hit(t,g,.006,.022)
def grass():
    t=T(.36); k=J(.9,1.1)
    return .55*thump(t,.01,110*k,62*k,.03)+.30*air(t,500,3000*k)*hit(t,.004,.02,.05)*(.7+.3*np.sin(2*np.pi*J(17,26)*t+J(0,6)))+.12*grains(t,9,.02,.13,900,3200,.01)
def earth():
    t=T(.34); k=J(.9,1.1)
    return .8*thump(t,.006,120*k,64*k,.032)+.34*air(t,180,1300*k)*hit(t,.004,.01,.035)+.16*grains(t,12,.01,.11,500,2200,.008)
def wood():
    t=T(.36); k=J(.92,1.08); u=np.maximum(t-.004,0)
    board=sum(a*np.sin(2*np.pi*f*k*u+p)*np.exp(-u/d) for f,a,d,p in((172,.8,.045,0),(287,.35,.032,.6),(431,.16,.02,1.9)))*rise(u,.005)
    return .6*thump(t,.004,140*k,84*k,.03)+board+.14*air(t,250,1500)*hit(t,.004,.004,.014)+.10*air(t,300,1700)*hit(t,J(.055,.075),.006,.02)
def snow():
    t=T(.42); k=J(.9,1.1)
    return .45*thump(t,.02,95*k,55*k,.04)+.5*grains(t,34,.008,.17,450,2600*k,.012)+.16*air(t,300,1500)*hit(t,.004,.04,.06)
def land():
    t=T(.45); k=J(.95,1.05)
    return thump(t,.004,118*k,46*k,.062)+.22*air(t,120,800)*hit(t,.004,.008,.05)
S={}
for name,make,hi,db in(('hard',hard,2600,-35),('grass',grass,3000,-37),('earth',earth,2200,-36),('wood',wood,2200,-35),('snow',snow,2800,-36)):
    for i in range(1,5): S[f'step-{name}-{i}']=(make(),hi,db)
for i in(1,2): S[f'step-land-{i}']=(land(),1200,-31)
OUT=os.path.join(sys.argv[1],'steps'); os.makedirs(OUT,exist_ok=True)
def loud(x):         # loudest 0.1 s, weighted roughly like the ear
    y=band(x,120,7000); n=int(.1*SR); return 10*np.log10(np.convolve(y**2,np.ones(n)/n).max()+1e-12)
for k,(b,hi,db) in S.items():
    b=band(b,42,hi); f=int(.1*SR); b[-f:]*=.5+.5*np.cos(np.linspace(0,np.pi,f))
    n=int(.003*SR); b[:n]*=.5-.5*np.cos(np.linspace(0,np.pi,n))
    b*=10**((db-loud(b))/20)
    X=abs(np.fft.rfft(b))**2; fr=np.fft.rfftfreq(len(b),1/SR)
    print(k,'peak %.3f'%abs(b).max(),'over 3 kHz %.1f dB'%(10*np.log10(X[fr>3000].sum()/X.sum())),'biggest step %.4f'%abs(np.diff(b)).max(),'ends at %.6f'%abs(b[-1]))
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ac','2','-ar',str(SR),'-i','-','-b:a','192k',os.path.join(OUT,f'{k}.mp3')],input=np.repeat(b[:,None],2,1).astype(np.float32).tobytes(),check=True)
