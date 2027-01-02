# extras.py lamps|kerb W spp car,car,...
#   lamps: what each car's headlights add to the picture when they're on (everything else dark)
#   kerb:  each car parked at the left and the right kerb (grey, black, own cut-out), as carpass.py
from scene import *
MODE,W,spp,ids=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]),sys.argv[4].split(',')
cw=json.load(open('/tmp/cw.json')); ck=json.load(open('/tmp/ck.json'))
for n in ids: gfx.CARS[n]=[dict(p,painted=p['color']!=q['color'],lamp=p['color'].upper()=='FFFDE7') for p,q in zip(cw[n+'=ffffff'],ck[n+'=000000'])]
_cm=I.carmat; I.carmat=lambda p:'paintB' if p.get('painted') else 'lampL' if p.get('lamp') and MODE=='lamps' else _cm(p)
_M=I.MATS
def M2(key):
    if key=='paintB':
        if key not in I._m: m=_M('paint').copy(); m.name='paintB'; I._m[key]=m
        return I._m[key]
    if key=='lampL':
        if key not in I._m: I._m[key]=plain('fff3d0',.3,emit=30); I._m[key].name='lampL'
        return I._m[key]
    return _M(key)
I.MATS=M2
sc,cam,road=street('winter',W,spp,ids); H_=sc.render.resolution_y
def tint(hexc):
    nt=M2('paintB').node_tree
    for l in list(nt.links):
        if l.to_socket.name=='Base Color': nt.links.remove(l)
    nt.nodes['Principled BSDF'].inputs['Base Color'].default_value=(*lin(hexc),1)
def span(obs):
    bpy.context.view_layer.update(); v=[world_to_camera_view(sc,cam,o.matrix_world@Vector(c)) for o in obs for c in o.bound_box]
    return min(q.x for q in v),1-max(q.y for q in v),max(q.x for q in v),1-min(q.y for q in v)
def kill(obs):
    for o in obs: bpy.data.objects.remove(o,do_unlink=True)
def dark():     # every light and glow off but the headlights'
    for o in sc.objects:
        if o.type=='LIGHT': o.hide_render=True
    for m in [*bpy.data.materials,sc.world]:
        if m.name.split('.')[0]=='lampL' or not m.node_tree: continue
        nt=m.node_tree
        for nd in nt.nodes:
            for q in nd.inputs:
                if q.name in('Emission Strength','Strength') and nd.type in('BSDF_PRINCIPLED','EMISSION','BACKGROUND'):
                    for l in [l for l in nt.links if l.to_socket==q]: nt.links.remove(l)
                    q.default_value=0
def headlights(obs,n):   # the lamp colour is also on race numbers and plates: those stay unlit
    off=plain('fffde7',.5); off.name='lampOff'; out=[]
    for o in obs:
        me=o.data; names=[m.name.split('.')[0] if m else '' for m in me.materials]
        if 'lampL' not in names: continue
        li=names.index('lampL'); me.materials.append(off); oi=len(me.materials)-1
        b=bmesh.new(); b.from_mesh(me); b.faces.ensure_lookup_table()
        bmesh.ops.triangulate(b,faces=[]); key={}   # islands by place: the export doesn't share vertices
        par=list(range(len(b.faces)))
        def root(i):
            while par[i]!=i: par[i]=par[par[i]]; i=par[i]
            return i
        for f in b.faces:
            if f.material_index!=li: continue
            for v in f.verts:
                k=tuple(round(c,2) for c in v.co); j=key.setdefault(k,f.index); par[root(f.index)]=root(j)
        isl={}
        for f in b.faces:
            if f.material_index==li: isl.setdefault(root(f.index),[]).append(f.index)
        info=[]
        for q in isl.values():
            A=sum(b.faces[i].calc_area() for i in q) or 1; N=[sum(abs(b.faces[i].normal[a])*b.faces[i].calc_area() for i in q)/A for a in range(3)]; P=[[v.co[a] for i in q for v in b.faces[i].verts] for a in range(3)]
            info.append((q,A,N,[(min(p)+max(p))/2 for p in P],[max(p)-min(p) for p in P]))
        pair=any(abs(c[0])>1 for _,_,_,c,_ in info)
        for q,A,N,c,sz in info:
            side=sz[0]<.35*max(sz[1],sz[2]) and sz[1]>.8 and sz[2]>.8; top=sz[2]<.3*sz[1] and sz[2]<.3*sz[0]; plate=pair and abs(c[0])<.25 and sz[0]>1.4*sz[2] and sz[0]<2.6 and sz[2]>.2
            if side or top or plate or n=='monoposto' or (n=='shaggy' and c[2]>5):
                out.append(('side' if side else 'top' if top else 'plate' if plate else 'eye',[round(v,1) for v in c],[round(v,1) for v in sz]))
                for i in q: b.faces[i].material_index=oi
        b.to_mesh(me); b.free()
    print('OFF',n,out,flush=True)

os.makedirs('/root/w/x',exist_ok=True)
for n in ids:
    t=time.time(); P=gfx.CARS[n]; gy=.02-min(p['cf'][1]-p['size'][1]/2 for p in P if p.get('mesh'))
    def place(x,z,k,yaw,st,sp): return car(n,T_((x,gy*k,z))@R_(yaw,'Y'),None,steer=st,spin=sp,scale=k)
    if MODE=='lamps':
        m=json.load(open(f'/root/w/car/{n}.json')); k=m['k']; x=0; obs=place(0,0,k,-32,14,20)
        for _ in range(3):
            x0,_y,x1,_z=span(obs); x-=((x0+x1)/2-.5)*2*45*math.tan(math.radians(FOV/2)); kill(obs); obs=place(x,0,k,-32,14,20)
        headlights(obs,n)
        if os.environ.get('DRY'): kill(obs); continue
        tint('777777'); dark(); b=[max(0,m['b'][0]-.06),max(0,m['b'][1]-.06),min(1,m['b'][2]+.06),min(1,m['b'][3]+.08)]; b=[round(b[0]*W)/W,round(b[1]*H_)/H_,round(b[2]*W)/W,round(b[3]*H_)/H_]
        border(b); shot(f'/root/w/x/{n}-l.png'); json.dump(dict(b=b),open(f'/root/w/x/{n}-l.json','w'))
    else:
        for side,s in(('L',-1),('R',1)):
            L=max(p['size'][2] for p in P); wd=max(abs(p['cf'][0])+p['size'][0]/2 for p in P)*2; k=min(1,21/L,10.4/wd); obs=place(s*10.6,-30,k,s*-4,0,20); x0,y0,x1,y1=span(obs)
            b=[max(0,x0-.03),max(0,y0-.02),min(1,x1+.035),min(.97,y1+.05)]; b=[round(b[0]*W)/W,round(b[1]*H_)/H_,round(b[2]*W)/W,round(b[3]*H_)/H_]
            border(b)
            for tag,c in(('w','999999'),('k','000000')): tint(c); shot(f'/root/w/x/{n}-{side}-{tag}.png')
            rest=[o for o in sc.objects if o.type in('MESH','FONT') and o not in obs]
            for o in rest: o.visible_camera=False
            sc.render.film_transparent=True; q=sc.cycles.samples; sc.cycles.samples=12; shot(f'/root/w/x/{n}-{side}-a.png'); sc.cycles.samples=q; sc.render.film_transparent=False
            for o in rest: o.visible_camera=True
            json.dump(dict(b=b,k=k),open(f'/root/w/x/{n}-{side}.json','w'))
            kill(obs); obs=[]
    kill(obs); print('DONEX',n,round(time.time()-t),flush=True)
