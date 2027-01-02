import sys
from compose import *
W=int(sys.argv[1]); cols=int(sys.argv[3]); out=[]
for i,n in enumerate(sys.argv[2].split(',')):
    m,b,p,G=layers(n,W); bg=rd(f'/root/w/bg-{sys.argv[4]}-{W}.png')[...,:3].copy(); x=round(m['b'][0]*W);y=round(m['b'][1]*bg.shape[0]); h,w=b.shape[:2]
    c=[(0xc4,0x14,0x1a),(0x15,0x65,0xc0),(255,0xb3,0),(245,245,245),(0x2e,0x7d,0x32),(30,30,34)][i%6]; bg[y:y+h,x:x+w]=over(over(bg[y:y+h,x:x+w],b),p,np.array(c)/255)
    out.append(Image.fromarray((bg*255).clip(0,255).astype('uint8')).crop((int(.2*W),int(.13*W),int(.8*W),int(.545*W))))
w,h=out[0].size; o=Image.new('RGB',(w*cols,h*-(-len(out)//cols)))
for i,q in enumerate(out): o.paste(q,(i%cols*w,i//cols*h))
if o.width>1900: o=o.resize((1900,o.height*1900//o.width))
o.save('/tmp/s.png')
