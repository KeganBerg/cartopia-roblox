# carpass renders -> two layers (base, paint) that reproduce them over any street
import numpy as np, json, sys
from PIL import Image,ImageFilter
def rd(p): return np.asarray(Image.open(p).convert('RGBA'),float)/255
GREY=0x99/255; TOP=.9
def smooth(x,a,b): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def shoulder(x): m=x.max(2,keepdims=True); return x*np.where(m>.72,(.72+.27*(1-np.exp(-(m-.72)/.27)))/np.maximum(m,1e-3),1)   # bright paint keeps its shape instead of going flat
def fit(m,k,A,bg):   # the crop can land a pixel off the whole street's picture: find where it fits
    H,W=bg.shape[:2]; h,w=A.shape; far=A<.02; far[int(h*.6):]=False; X,Y=round(m['b'][0]*W),round(m['b'][1]*H)
    if far.sum()<200: return
    e,x,y=min((abs(bg[y:y+h,x:x+w]-k)[far].mean(),x,y) for x in range(max(0,X-2),min(W-w,X+2)+1) for y in range(max(0,Y-2),min(H-h,Y+2)+1)); m['b'][0]=x/W; m['b'][1]=y/H; m['fit']=(x-X,y-Y,round(e,4))
def layers(n,W,d='/root/w'):
    m=json.load(open(f'{d}/car/{n}.json')); bg=rd(f'{d}/bg-winter-{W}.png')[...,:3]; H=bg.shape[0]; fit(m,rd(f'{d}/car/{n}-k.png')[...,:3],rd(f'{d}/car/{n}-a.png')[...,3],bg)
    w,k,a=(rd(f'{d}/car/{n}-{t}.png') for t in 'wka'); h,wd=w.shape[:2]; x=round(m['b'][0]*W); y=round(m['b'][1]*H); G=bg[y:y+h,x:x+wd]; assert G.shape[:2]==(h,wd),(G.shape,w.shape)
    A=a[...,3]; K=k[...,:3]; g=2.2
    # Light adds up before the picture's gamma, and a tinted layer adds after it: the straight sum
    # washed dark paints out. So for every pixel, the line (under + paint x tint) nearest to what
    # paints of all strengths look like there.
    Dl=np.clip(w[...,:3]**g-K**g,0,None)/GREY**g; Dl=Dl*.35+Dl.mean(2,keepdims=True)*.65   # (the warm sun turned white paint cream)
    sh=lambda x: x+(shoulder(x)-x)*A[...,None]      # (only the car: the street's own whites stay as they are)
    cs=np.array([.05,.2,.4,.6,.8,1.]); T=np.stack([sh((K**g+c**g*Dl)**(1/g)) for c in cs]); wt=np.array([4,2.5,1,1,.8,.6]); wt=wt/wt.sum(); cm=(wt*cs).sum()
    # One grey amount of paint per pixel: a reflection's own colour belongs in the layer under it
    # (split by channel, blue reflections turned white paint orange).
    D=np.clip(np.tensordot(wt*(cs-cm),T,1)/(wt*(cs-cm)**2).sum(),0,None).mean(2,keepdims=True)*np.ones(3); U=np.clip(np.tensordot(wt,T,1)-cm*D,0,1)
    k0=smooth(D,.008,.03); D=D*k0; U=np.clip(np.tensordot(wt,T,1)-cm*D,0,1)     # render noise isn't paint
    ap=np.clip(D.max(2),0,TOP); paint=np.where(ap[...,None]>0,np.clip(D/np.maximum(ap,1e-3)[...,None],0,1),1)
    C=np.clip(U/(1-ap[...,None]),0,1)          # what must lie under the paint
    # the least solid layer that turns the street G into C; the car itself as solid as it is
    need=np.max(np.where(C<G,1-C/np.maximum(G,1e-3),(C-G)/np.maximum(1-G,1e-3)),2)
    gs=lambda q,r: np.asarray(Image.fromarray((q*255).astype('uint8')).filter(ImageFilter.GaussianBlur(r)),float)/255
    need=need*smooth(gs(need*(A<.02)+(A>=.02),4*W/2048),.035,.10)                    # render noise isn't a shadow
    a_=np.clip(np.maximum(need,A),0,1); yy,xx=np.mgrid[0:h,0:wd]; e=np.minimum.reduce([xx,wd-1-xx,h-1-yy,yy])/ (W/2048)
    a_=np.where(A>.02,a_,a_*smooth(e,0,26))
    # past the car itself only its shadow and its light on the road: nothing above its tyres' middle
    ys=np.where((A>.5).any(1))[0]; lo=(ys[0]+.58*(ys[-1]-ys[0]))/h; keep=np.where(A>.02,1,smooth(yy/h,lo,lo+.1)); a_=a_*keep; ap=ap*keep
    rgb=np.clip((C-G*(1-a_[...,None]))/np.maximum(a_,1e-3)[...,None],0,1); rgb=np.where(a_[...,None]>.004,rgb,C)
    return m,np.dstack([rgb,a_]),np.dstack([paint,ap]),G
def over(G,l,c=(1,1,1)): return G*(1-l[...,3:])+l[...,:3]*np.array(c)*l[...,3:]
if __name__=='__main__':
    n=sys.argv[1]; W=1024; m,b,p,G=layers(n,W); c=np.array([0xc4,0x14,0x1a])/255
    r=over(over(G,b),p,c); t=rd(f'/root/w/car/{n}-t.png')[...,:3]; print('mean err',abs(r-t).mean(),'max',np.percentile(abs(r-t),99))
    sky=rd('/root/w/bg-summer-1024.png')[...,:3] if 0 else G
    o=np.vstack([t,r,over(over(G,b),p,(1,1,1)),over(over(G*0+[.5,.8,.4],b),p,(.1,.4,.9))]); Image.fromarray((o*255).clip(0,255).astype('uint8')).save('/tmp/s.png')
