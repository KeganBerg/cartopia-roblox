# kerb.py: the parked cars' layers, as compose.py makes the player's. layers2(car, side, W)
from compose import *
def layers2(n,side,W=1600):
    import os,shutil,tempfile
    d=tempfile.mkdtemp(); os.mkdir(d+'/car'); os.symlink(f'/root/w/bg-winter-{W}.png',f'{d}/bg-winter-{W}.png')
    for t in('w.png','k.png'): os.symlink(f'/root/w/x/{n}-{side}-{t}',f'{d}/car/{n}-{t}')
    a=Image.open(f'/root/w/x/{n}-{side}-a.png').convert('RGBA'); q=np.array(a); q[...,3]=np.clip((q[...,3].astype(float)/255-.1)/.5,0,1)*255; Image.fromarray(q).save(f'{d}/car/{n}-a.png')   # seen this small, its glass is solid
    os.symlink(f'/root/w/x/{n}-{side}.json',f'{d}/car/{n}.json')
    r=layers(n,W,d); shutil.rmtree(d); return r
def put(img,l,b,c=(1,1,1),s=1,V=(.5,.5)):   # a layer on the street (shares b), s: nearer or further along it
    H,W=img.shape[:2]; h,w=l.shape[:2]; x=V[0]+(b[0]-V[0])*s; y=V[1]+(b[1]-V[1])*s; w2,h2=round(w*s*W/1600),round(h*s*W/1600)
    p=np.dstack([l[...,:3]*l[...,3:],l[...,3]]); q=np.dstack([np.asarray(Image.fromarray(p[...,i].astype('float32')).resize((w2,h2),Image.LANCZOS)) for i in range(4)]).clip(0,1)
    X,Y=round(x*W),round(y*H); x0,y0=max(0,X),max(0,Y); x1,y1=min(W,X+w2),min(H,Y+h2); q=q[y0-Y:y1-Y,x0-X:x1-X]
    img[y0:y1,x0:x1]=img[y0:y1,x0:x1]*(1-q[...,3:])+q[...,:3]*np.array(c); return img
