# Writes the softer, warmer remakes of nine everyday sounds that Kegan picked over the web game's
# own (2026-12-28): original, made here from sine tones and a little filtered air, no samples.
#
#   python3 -I tools/audio/softfx.py <recordings folder>     (needs numpy, ffmpeg)
#
# writes <folder>/soft/<name>.mp3; then `node tools/audio/build.mjs <folder> --soft` packs them into
# a sprite of their own. client/Sounds/Sfx plays a sound from there before the older sprites. Each is
# set to the loudness of the sound it replaces (LOUD), measured on both with loud() below.
import os, subprocess, sys
import numpy as np

SR=48000; rng=np.random.default_rng(55)
hz=lambda m:440*2**((m-69)/12)
def buf(s): return np.zeros((2,int(s*SR)))
def T(s): return np.arange(int(s*SR))/SR
def att(t,a): return np.where(t<a,.5-.5*np.cos(np.pi*np.minimum(t,a)/a),1)
def put(b,m,at=0,g=1,pan=0):
    o=int(at*SR); n=min(len(m),b.shape[1]-o); th=(pan+1)*np.pi/4
    b[0,o:o+n]+=m[:n]*g*np.cos(th)*2**.5; b[1,o:o+n]+=m[:n]*g*np.sin(th)*2**.5
def band(x,lo,hi,soft=.5):   # zero-phase log-smooth band filter
    X=np.fft.rfft(x,2*len(x)); f=np.fft.rfftfreq(2*len(x),1/SR)+1
    H=1/(1+(f/hi)**4)/(1+(lo/f)**4); return np.fft.irfft(X*H)[:len(x)]
def kalimba(m,s=1.2,a=.003,d=.32,bright=.3):   # felt-tipped tine: round fundamental, quick soft overtones
    t=T(s); f=hz(m); d=d*(hz(72)/f)**.4
    x=np.sin(2*np.pi*f*t)*np.exp(-t/d)+bright*np.sin(2*np.pi*2*f*t)*np.exp(-t/(d*.45))+bright*.35*np.sin(2*np.pi*5.4*f*t)*np.exp(-t/.025)*(5.4*f<9000)
    return x*att(t,a)*np.where(t>.55*s,.5+.5*np.cos(np.pi*np.clip((t-.55*s)/(.45*s),0,1)),1)
def pad(m,s,up,rel,det=.0025):      # warm strings-like bed, three slightly detuned voices
    t=T(s); f=hz(m); e=att(t,up)*np.where(t>s-rel,.5+.5*np.cos(np.pi*np.clip((t-(s-rel))/rel,0,1)),1)
    return sum(np.sin(2*np.pi*f*(1+k*det)*t+k)/1+.28*np.sin(4*np.pi*f*(1+k*det)*t+2*k)+.08*np.sin(6*np.pi*f*t+k) for k in(-1,0,1))/3*e
def thump(f0,f1,s=.25,d=.07):
    t=T(s); f=f1+(f0-f1)*np.exp(-t/.025); return np.clip((s-t)/(.4*s),0,1)*np.sin(2*np.pi*np.cumsum(f)/SR)*np.exp(-t/d)*att(t,.003)
def air(s,f0,f1,peak=.4):           # breath of air whose tone glides, built from three crossfaded bands
    n=int(s*SR); t=np.linspace(0,1,n); w=rng.standard_normal(n); out=np.zeros(n)
    for k in range(5):
        c=f0*(f1/f0)**(k/4); out+=band(w,c*.7,c*1.4)*np.clip(1-abs(t*4-k),0,1)
    e=np.where(t<peak,np.sin(np.pi/2*t/peak)**2,np.cos(np.pi/2*(t-peak)/(1-peak))**2); out*=e; return out/abs(out).max()
def room(b,mix=.14,rt=.7,hi=3200):  # smooth small room: decaying, darkened noise with a soft start
    n=int(rt*SR); t=np.arange(n)/SR; out=np.zeros((2,b.shape[1]))
    for c in(0,1):
        ir=band(rng.standard_normal(n),180,hi)*np.exp(-6.9*t/rt)*att(t,.012); ir/=np.sqrt((ir**2).sum())
        N=b.shape[1]+n; out[c]=np.fft.irfft(np.fft.rfft(b[c],N)*np.fft.rfft(ir,N),N)[:b.shape[1]]
    return b+mix*out
S={}
b=buf(.16); put(b,kalimba(79,.15,.002,.022,.12)); put(b,thump(300,190,.1,.014),g=.55); S['click']=(b,4500)
b=buf(.6); put(b,air(.3,500,1300),g=.10); [put(b,kalimba(m,.5,.006,.12,.15),t,g,p) for m,t,g,p in((67,.0,.7,-.15),(74,.06,.6,.15))]; S['menu-open']=(room(b,.12,.4),3800)
b=buf(.6); put(b,air(.26,1200,450),g=.09); [put(b,kalimba(m,.5,.006,.10,.12),t,g,p) for m,t,g,p in((74,.0,.55,.15),(67,.06,.65,-.15))]; S['menu-close']=(room(b,.12,.4),3300)
b=buf(1.1)
for m,t,g in((83,0,.6),(88,.075,.8)):
    put(b,kalimba(m,1,.0025,.26,.16),t,g); q=T(.5); f=hz(m)*2.76; put(b,np.sin(2*np.pi*f*q)*np.exp(-q/.06)*att(q,.002),t,.10*g)
S['coin']=(room(b,.14,.6),5200)
b=buf(1.2); put(b,thump(170,82,.3,.07),0,.5)
[put(b,kalimba(m,1.1,.004,.30,.25),t,g,p) for m,t,g,p in((60,.0,.55,0),(67,.055,.6,-.2),(72,.11,.7,.2),(76,.165,.55,0))]; S['buy']=(room(b,.16,.7),4200)
b=buf(.7); [put(b,kalimba(m,.5,.008,.13,.35),t,g) for m,t,g in((64,0,.8),(60,.13,.9))]; [put(b,thump(150,95,.2,.05),t,.35) for t in(0,.13)]; S['error']=(room(b,.08,.3),2200)
b=buf(1.6); [put(b,kalimba(m,1.4,.004,.36,.28),t,g,p) for m,t,g,p in((72,0,.6,-.2),(76,.08,.6,0),(79,.16,.65,.2),(84,.24,.8,0))]; [put(b,pad(m,1.4,.15,1.0),.08,.10,p) for m,p in((60,-.4),(67,.4),(64,0))]; S['reward']=(room(b,.2,.9),4600)
b=buf(3.4); [put(b,kalimba(m,2,.005,.45,.3),t,g,p) for m,t,g,p in((60,0,.6,-.2),(64,.12,.6,.1),(67,.24,.62,-.1),(72,.36,.7,.2),(76,.54,.6,-.2),(79,.54,.6,.2),(84,.54,.7,0))]
[put(b,pad(m,3.0,.5,1.7),.25,.15,p) for m,p in((48,0),(55,-.4),(60,.4),(64,-.2),(74,.3))]; put(b,thump(120,62,.5,.13),.54,.5); S['level-up']=(room(b,.24,1.3),4600)
# (The chord starts at once: it lands on the reveal's flash.)
b=buf(3.1); put(b,thump(110,52,.8,.2),.02,.8)
[put(b,pad(m,3.0,.12,2.1),0,.17,p) for m,p in((41,0),(48,-.3),(57,.3),(64,-.4),(67,.4))]
[put(b,kalimba(m,2,.005,.5,.3),.02+t,g,p) for m,t,g,p in((65,0,.6,0),(69,.09,.55,-.3),(72,.18,.6,.3),(76,.27,.6,-.2),(79,.36,.65,.2),(84,.50,.7,0))]
[put(b,kalimba(m,1,.004,.22,.1),.42+i*.13,.16*.88**i,(-1)**i*.5) for i,m in enumerate((88,91,96,93,91,88,96,91))]; S['roll-reveal-legendary']=(room(b,.26,1.5),4800)
LOUD={'click': -42.4, 'menu-open': -34.3, 'menu-close': -35.5, 'coin': -27.0, 'buy': -23.4, 'error': -28.5, 'reward': -26.0, 'level-up': -19.6, 'roll-reveal-legendary': -25.2}
OUT=os.path.join(sys.argv[1],'soft'); os.makedirs(OUT,exist_ok=True)
def loud(x):                         # loudest 0.3 s, weighted roughly like the ear
    y=np.array([band(c,150,7000) for c in x]); n=int(.3*SR); return 10*np.log10(np.convolve((y**2).mean(0),np.ones(n)/n).max()+1e-12)
for k,(b,hi) in S.items():
    b=np.array([band(c,45,hi) for c in b]); f=int(.03*SR); b[:,-f:]*=.5+.5*np.cos(np.linspace(0,np.pi,f)); n=int(.0015*SR); b[:,:n]*=np.linspace(0,1,n)
    b*=10**((LOUD[k]-loud(b))/20)
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ac','2','-ar',str(SR),'-i','-','-b:a','192k',os.path.join(OUT,f'{k}.mp3')],input=b.T.astype(np.float32).tobytes())
    print(k)
