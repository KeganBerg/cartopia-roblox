# Packs the renders for the game: cars/<id>.webp (the car over its street, then its paint) with
# cars.json (each piece's box in the sheet, and where it and the solid car stand in the street's
# picture), and the streets. pack.py W out [cars]
import os
from compose import *
W=int(sys.argv[1]); out=sys.argv[2]; os.makedirs(out+'/cars',exist_ok=True); H=W*9//16
ids=sys.argv[3].split(',') if len(sys.argv)>3 else open('/root/cars.txt').read().strip().split(',')
def box(a,t):
    ys,xs=np.where(a>t); return max(0,xs.min()-2),max(0,ys.min()-2),min(a.shape[1],xs.max()+3),min(a.shape[0],ys.max()+3)
def size(l,s):
    h,w=l.shape[:2]; w2,h2=round(w*s),round(h*s); p=np.dstack([l[...,:3]*l[...,3:],l[...,3]])
    q=np.dstack([np.asarray(Image.fromarray(p[...,i].astype('float32')).resize((w2,h2),Image.LANCZOS)) for i in range(4)]).clip(0,1)
    a=q[...,3:]; rgb=np.where(a>.004,q[...,:3]/np.maximum(a,.004),0).clip(0,1); return np.dstack([rgb,a])
if __name__=='__main__':
    meta={}
    for n in ids:
        m,b,p,G=layers(n,W); X,Y=m['b'][0]*W,m['b'][1]*H; bb,pb=box(b[...,3],.004),box(p[...,3],.004); L=[b[bb[1]:bb[3],bb[0]:bb[2]],p[pb[1]:pb[3],pb[0]:pb[2]]]
        s=min(1,1022/max(l.shape[1] for l in L),1016/(sum(l.shape[0] for l in L))); q=[size(l,s) for l in L]; w=max(l.shape[1] for l in q); h=q[0].shape[0]+4+q[1].shape[0]; S=np.zeros((h,w,4)); y=0; r={}
        for k,l,o in zip(('base','paint'),q,(bb,pb)):
            S[y:y+l.shape[0],:l.shape[1]]=l; r[k]=dict(rect=[0,y,l.shape[1],l.shape[0]],at=[round(v,5) for v in((X+o[0])/W,(Y+o[1])/H,(o[2]-o[0])/W,(o[3]-o[1])/H)]); y+=l.shape[0]+4
        im=Image.fromarray((S*255+.5).astype('uint8'),'RGBA'); im.save(f'{out}/cars/{n}.webp',quality=92,alpha_quality=100,method=6); A=rd(f'/root/w/car/{n}-a.png')[...,3]; xs=np.where((A>.5).any(0))[0]; ys=np.where((A>.5).any(1))[0]
        r['solid']=[round(v,5) for v in((X+xs[0])/W,(Y+ys[0])/H,(xs[-1]+1-xs[0])/W,(ys[-1]+1-ys[0])/H)]; meta[n]=r; print(n,im.size,round(s,2))
    old=json.load(open(out+'/cars.json')) if os.path.exists(out+'/cars.json') else {}
    old.update(meta); json.dump(dict(sorted(old.items())),open(out+'/cars.json','w'),separators=(',',':'))
    for s in('winter','spring','summer','fall','winter-december','fall-halloween'):
        f=f'/root/w/bg-{s}-{W}.png'
        if os.path.exists(f): Image.open(f).convert('RGB').save(f'{out}/street-{s.split("-")[-1]}.webp',quality=93,method=6)
