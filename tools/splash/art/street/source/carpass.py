# carpass.py W spp car,car,... [true paint]: for each car the grey and black paint renders, and its own cut-out
from scene import *
W,spp,ids=int(sys.argv[1]),int(sys.argv[2]),sys.argv[3].split(','); TRUE=sys.argv[4] if len(sys.argv)>4 else None
cw=json.load(open('/tmp/cw.json')); ck=json.load(open('/tmp/ck.json'))
for n in ids:
    a,b=cw[n+'=ffffff'],ck[n+'=000000']
    gfx.CARS[n]=[dict(p,painted=p['color']!=q['color']) for p,q in zip(a,b)]
_cm=I.carmat
I.carmat=lambda p:('paintB' if p.get('painted') else _cm(p))
_M=I.MATS
def M2(key):
    if key=='paintB':
        if key not in I._m: m=_M('paint').copy(); m.name='paintB'; I._m[key]=m
        return I._m[key]
    return _M(key)
I.MATS=M2
sc,cam,road=street('winter',W,spp,ids); H_=sc.render.resolution_y
def tint(hexc):
    nt=M2('paintB').node_tree
    for l in list(nt.links):
        if l.to_socket.name=='Base Color': nt.links.remove(l)
    nt.nodes['Principled BSDF'].inputs['Base Color'].default_value=(*lin(hexc),1)
meta={}
for n in ids:
    t=time.time(); P=CARS[n]; gy=.02-min(p['cf'][1]-p['size'][1]/2 for p in P if p.get('mesh'))
    def place(x,k): return car(n,T_((x,gy*k,0))@R_(-32,'Y'),None,steer=14,spin=20,scale=k)
    def span(obs):
        bpy.context.view_layer.update(); v=[world_to_camera_view(sc,cam,o.matrix_world@Vector(c)) for o in obs for c in o.bound_box]
        return min(q.x for q in v),1-max(q.y for q in v),max(q.x for q in v),1-min(q.y for q in v)
    def kill(obs):
        for o in obs: bpy.data.objects.remove(o,do_unlink=True)
    obs=place(0,1); x0,y0,x1,y1=span(obs); k=min(1,.46/(x1-x0),.46/(y1-y0))  # a long or tall one a little further off
    x=0
    for _ in range(3):
        kill(obs); obs=place(x,k); x0,y0,x1,y1=span(obs); x-=((x0+x1)/2-.5)*2*45*math.tan(math.radians(FOV/2))
    kill(obs); obs=place(x,k); x0,y0,x1,y1=span(obs)
    b=[max(0,x0-.035),max(0,y0-.02),min(1,x1+.045),min(.97,y1+.13)]; b=[round(b[0]*W)/W,round(b[1]*H_)/H_,round(b[2]*W)/W,round(b[3]*H_)/H_]
    border(b); meta[n]=dict(b=b,k=k)
    for tag,c in([('t',TRUE)] if TRUE else [])+[('w','999999'),('k','000000')]: tint(c); shot(f'/root/w/car/{n}-{tag}.png')
    # the car alone: how solid each pixel is
    rest=[o for o in bpy.context.scene.objects if o.type in('MESH','FONT') and o not in obs]; 
    for o in rest: o.visible_camera=False
    sc.render.film_transparent=True; sp=sc.cycles.samples; sc.cycles.samples=12; shot(f'/root/w/car/{n}-a.png'); sc.cycles.samples=sp; sc.render.film_transparent=False
    for o in rest: o.visible_camera=True
    kill(obs); json.dump(meta[n],open(f'/root/w/car/{n}.json','w')); print('DONE',n,round(time.time()-t),'s k',round(k,2),flush=True)
