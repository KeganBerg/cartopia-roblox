from PIL import Image, ImageDraw, ImageFilter
import math
S=1024; OUT=512
def grid(a_minor, a_major):
    im=Image.new('RGBA',(S,S),(0,0,0,0)); d=ImageDraw.Draw(im)
    for i in range(17):
        x=i*S/16; a=a_major if i%4==0 else a_minor; w=3 if i%4==0 else 2
        d.line([(x,0),(x,S)],fill=(255,255,255,a),width=w); d.line([(0,x),(S,x)],fill=(255,255,255,a),width=w)
    return im
# Base: deep blueprint blue over the paint, a soft lighter grid.
base=Image.new("RGBA",(S,S),(16,48,118,255))
base.alpha_composite(grid(40,70).filter(ImageFilter.GaussianBlur(1.2)))
base=base.resize((OUT,OUT),Image.LANCZOS); base.save('/tmp/bp/blueprint-base.png')
# Drawing: technical lines (wheel circles, crosshairs, dimension arrows), traced over time.
def drawing(phase):
    im=Image.new('RGBA',(S,S),(0,0,0,0)); d=ImageDraw.Draw(im)
    W=(235,246,255)
    def ln(p,q,a,w=3): d.line([p,q],fill=W+(a,),width=w)
    shapes=[]
    # two wheel circles with crosshairs
    for cx,cy,r in [(256,640,150),(768,384,110)]:
        shapes.append(('circle',cx,cy,r))
    t=phase
    for k,(kind,cx,cy,r) in enumerate(shapes):
        a=int(150+90*math.sin(t*2*math.pi+k*2.1))
        d.ellipse([cx-r,cy-r,cx+r,cy+r],outline=W+(a,),width=4)
        d.ellipse([cx-r*0.45,cy-r*0.45,cx+r*0.45,cy+r*0.45],outline=W+(a//2,),width=3)
        ln((cx-r-30,cy),(cx+r+30,cy),a//2,2); ln((cx,cy-r-30),(cx,cy+r+30),a//2,2)
    # dimension lines with arrow ticks
    for k,(x0,y0,x1,y1) in enumerate([(96,160,560,160),(640,860,960,860),(900,120,900,300)]):
        a=int(130+90*math.sin(t*2*math.pi+1+k*1.7))
        ln((x0,y0),(x1,y1),a,3)
        horiz = y0==y1
        for (x,y) in [(x0,y0),(x1,y1)]:
            if horiz: ln((x,y-22),(x,y+22),a,3)
            else: ln((x-22,y),(x+22,y),a,3)
    # a travelling pen trace along a long dashed curve (the "drawing" moves)
    pts=[(64+i*7, 470+70*math.sin(i*0.045)) for i in range(130)]
    head=int(t*len(pts))
    for i in range(len(pts)-1):
        dist=(head-i)%len(pts)
        a=max(0,255-dist*6)
        if i%6<4: ln(pts[i],pts[i+1],max(60,a),4 if a>60 else 3)
    glow=im.filter(ImageFilter.GaussianBlur(6))
    out=Image.alpha_composite(glow,im)
    return out.filter(ImageFilter.GaussianBlur(0.8)).resize((OUT,OUT),Image.LANCZOS)
for k in range(4):
    drawing(k/4).save(f'/tmp/bp/blueprint-glow{k+1}.png')
# A flat look at the tile laid on blue paint, for checking.
prev=Image.new('RGBA',(OUT,OUT),(200,40,40,255)); prev.alpha_composite(base); prev.alpha_composite(drawing(0))
prev.save('/tmp/bp/tile-preview.png')
