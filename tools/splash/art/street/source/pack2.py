# The second sheet of each car: its headlights' light (lamps) and itself parked at the left and the
# right kerb (each a base and a paint layer, as pack.py's). pack2.py out cars
import os
from kerb import *
from pack import box,size
out=sys.argv[2]; os.makedirs(out+'/more',exist_ok=True); meta={}
for n in sys.argv[3].split(','):
    m=json.load(open(f'/root/w/x/{n}-l.json')); l=rd(f'/root/w/x/{n}-l.png')[...,:3]; h,w=l.shape[:2]
    def bl(q,r):
        t=np.arange(-3*r,3*r+1); g=np.exp(-t*t/2/r/r); g/=g.sum(); f=lambda v: np.convolve(np.pad(v,3*r),g,'valid')
        return np.apply_along_axis(f,1,np.apply_along_axis(f,0,q))
    hot=np.clip(l-.75,0,1)*4*(l.min(2,keepdims=True)>.6)          # the lamps themselves, which shine out a little: soft, no edge, no ring
    l=np.clip(l*1.25+bl(hot,3)*1.3+bl(hot,9)*2.6+bl(hot,26)*3.2,0,1); a=l.max(2); a=np.where(a<.012,0,a)
    yy,xx=np.mgrid[0:h,0:w]; a=a*smooth(np.minimum.reduce([xx,w-1-xx,h-1-yy,yy]).astype(float),0,24)
    L=[('lamps',np.dstack([np.where(a[...,None]>0,l/np.maximum(l.max(2),1e-3)[...,None],1),a]),m['b'],1024)]
    if hot.sum()<1: L=[]      # (the formula car has no headlights)
    for s in 'LR':
        m,b,p,_=layers2(n,s); L+=[(s+'base',b,m['b'],1600),(s+'paint',p,m['b'],1600)]
    P=[]
    for k,l,b,W in L:
        o=box(l[...,3],.004); H=W*9/16; P.append((k,l[o[1]:o[3],o[0]:o[2]],[round(v,5) for v in(b[0]+o[0]/W,b[1]+o[1]/H,(o[2]-o[0])/W,(o[3]-o[1])/H)]))
    def shelves(s):   # tallest first, in rows
        x=y=row=0; pos={}
        for k,l,_ in sorted(P,key=lambda q:-q[1].shape[0]):
            h,w=round(l.shape[0]*s),round(l.shape[1]*s)
            if x+w>1022: x=0; y+=row+4; row=0
            pos[k]=(x,y); x+=w+4; row=max(row,h)
        return pos,y+row
    s=1
    while shelves(s)[1]>1020 or max(l.shape[1] for _,l,_ in P)*s>1020: s-=.02
    pos,hh=shelves(s); S=np.zeros((hh,1024,4)); r={}
    for k,l,at in P: q=size(l,s); x,y=pos[k]; S[y:y+q.shape[0],x:x+q.shape[1]]=q; r[k]=dict(rect=[x,y,q.shape[1],q.shape[0]],at=at)
    wmax=max(x['rect'][0]+x['rect'][2] for x in r.values()); Image.fromarray((S[:,:wmax]*255+.5).astype('uint8'),'RGBA').save(f'{out}/more/{n}.webp',quality=90,alpha_quality=100,method=6); meta[n]=r; print(n,(wmax,hh),round(s,2),flush=True)
json.dump(meta,open(out+'/more.json','w'),separators=(',',':'))
