# The Blueprint wrap's Roblox tiles (skin 42, tools/jobskins/apply.mjs): an opaque blueprint-blue
# base with a soft grid, and white technical-drawing lines (wheel circles, dimension marks, a pen
# trace that moves) at 4 moments for client/SkinMotion, plus the picker swatch.
#   python3 tools/models/skins-roblox/blueprint.py   (writes tools/models/skins/skin42-*.png;
#   run it again after tools/models/skins.mjs, which bakes skin 42 from its rougher shader)
from PIL import Image, ImageDraw, ImageFilter
import math, os
OUTDIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'skins')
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
base=base.resize((OUT,OUT),Image.LANCZOS); base.save(os.path.join(OUTDIR, 'skin42-base.png'))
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
    drawing(k/4).save(os.path.join(OUTDIR, f'skin42-glow{k+1}.png'))
# The picker swatch: a close look at the tile, base and lines.
sw = base.copy(); sw.alpha_composite(drawing(0))
sw.crop((40, 300, 296, 556)).convert('RGB').resize((108, 108), Image.LANCZOS).save(os.path.join(OUTDIR, 'swatch-blueprint.png'))
