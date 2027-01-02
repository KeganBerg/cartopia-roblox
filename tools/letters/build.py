# Sign letters and trade symbols as outlines: writes shared/Letters.luau (sizes) and /root/web3/letters.json (outlines).
import json,re,sys,pathops
from fontTools.pens.recordingPen import RecordingPen
from fontTools.ttLib import TTFont
from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.svgLib.path import parse_path
FS='/home/claude/fonts/node_modules/@fontsource/';PH='/home/claude/fonts/node_modules/@phosphor-icons/core/assets/fill/'
FONTS=dict(poppins='poppins/files/poppins-latin-700-normal',josefin='josefin-sans/files/josefin-sans-latin-700-normal',playfair='playfair-display/files/playfair-display-latin-800-normal',abril='abril-fatface/files/abril-fatface-latin-400-normal',cinzel='cinzel/files/cinzel-latin-700-normal',pacifico='pacifico/files/pacifico-latin-400-normal',limelight='limelight/files/limelight-latin-400-normal',righteous='righteous/files/righteous-latin-400-normal',alfa='alfa-slab-one/files/alfa-slab-one-latin-400-normal',lobster='lobster/files/lobster-latin-400-normal')
CH="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789&'-.!"
ICON=dict(deli='bread',ramen='bowl-steam',boutique='dress',gallery='palette',bagels='bread',sushi='fish-simple',juice='orange-slice',vinyl='vinyl-record',shoes='sneaker',optics='eyeglasses',bistro='coffee',games='game-controller',florist='flower-tulip',tea='coffee',burgers='hamburger',books='book-open',hotel='bed',bank='bank',pharmacy='pill',gym='barbell',dimsum='bowl-food',herbal='leaf',broker='chart-line-up',jeweler='diamond',fish='fish-simple',chowder='shrimp')
def flat(ops,n=5):
    out=[];c=[];p=(0,0)
    for op,a in ops:
        if op=='moveTo':
            if len(c)>2:out.append(c)
            c=[a[0]];p=a[0]
        elif op=='lineTo':c.append(a[0]);p=a[0]
        elif op=='curveTo':
            q=[p,*a]
            for i in range(1,n+1):
                t=i/n;u=1-t;c.append(tuple(u**3*q[0][k]+3*u*u*t*q[1][k]+3*u*t*t*q[2][k]+t**3*q[3][k] for k in(0,1)))
            p=a[-1]
        elif op=='qCurveTo':
            pts=list(a)
            if pts[-1] is None:
                pts=pts[:-1];p=((pts[-1][0]+pts[0][0])/2,(pts[-1][1]+pts[0][1])/2);pts.append(p);c=[]
            s=p
            for i in range(len(pts)-1):
                m=pts[i];e=pts[i+1] if i==len(pts)-2 else((pts[i][0]+pts[i+1][0])/2,(pts[i][1]+pts[i+1][1])/2)
                k=max(3,n-1)
                for j in range(1,k+1):
                    t=j/k;u=1-t;c.append((u*u*s[0]+2*u*t*m[0]+t*t*e[0],u*u*s[1]+2*u*t*m[1]+t*t*e[1]))
                s=e
            p=pts[-1]
        elif op in('closePath','endPath'):
            if len(c)>2:out.append(c)
            c=[]
    return out
shapes={};lua=['--!strict','-- Sizes of the raised sign letters, in capital heights: { advance, left, foot, width, height }.','-- Made by tools/letters/build.py; don\'t edit by hand.','return {']
def norm(cs):
    xs=[x for c in cs for x,_ in c];ys=[y for c in cs for _,y in c];x0,x1,y0,y1=min(xs),max(xs),min(ys),max(ys)
    return [[[round((x-x0)/(x1-x0)-.5,4),round((y-y0)/(y1-y0)-.5,4)] for x,y in c] for c in cs],x0,y0,x1-x0,y1-y0
for f,path in FONTS.items():
    t=TTFont(FS+path+'.woff2');gs=t.getGlyphSet();cm=t.getBestCmap()
    def get(ch):
        P=pathops.Path();gs[cm[ord(ch)]].draw(P.getPen(glyphSet=gs));P.simplify(fix_winding=True,keep_starting_points=False);pen=RecordingPen();P.draw(pen);return flat(pen.value)
    cap=max(y for c in get('H') for _,y in c)
    rows=[]
    for ch in CH:
        if ord(ch) not in cm:print('missing',f,ch);continue
        n,x0,y0,w,h=norm(get(ch));shapes[f+'|'+ch]=n
        rows.append('[%s] = { %s }'%(json.dumps(ch),', '.join('%.3f'%(v/cap) for v in(gs[cm[ord(ch)]].width,x0,y0,w,h))))
    rows.append('[" "] = { %.3f, 0, 0, 0, 0 }'%(gs[cm[32]].width/cap))
    lua.append('\t%s = { %s },'%(f,', '.join(rows)))
rows=[]
for k,i in ICON.items():
    d=' '.join(re.findall(r' d="([^"]+)"',open(PH+i+'-fill.svg').read()))
    p=RecordingPen();parse_path(d,p);cs=[[(x,-y) for x,y in c] for c in flat(p.value,6)]
    n,x0,y0,w,h=norm(cs);shapes['icon|'+k]=n;m=max(w,h);rows.append('%s = { 1, 0, 0, %.3f, %.3f }'%(k,w/m,h/m))
lua+=['\ticon = { %s },'%', '.join(rows),'} :: { [string]: { [string]: { number } } }']
open('/home/claude/cartopia-roblox/src/shared/Letters.luau','w').write('\n'.join(lua)+'\n')
json.dump(shapes,open('/root/web3/letters.json','w'))
print(len(shapes),'shapes',sum(len(c) for s in shapes.values() for c in s)//len(shapes),'points each')
