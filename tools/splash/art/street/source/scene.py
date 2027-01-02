# The loading screen's street, one per season, and the player's car in it (README.md beside this).
import os,sys; 
import gfx
from gfx import *
import random,bmesh,time
from bpy_extras.object_utils import world_to_camera_view
def load_season(s):
    gfx.BLD.clear(); gfx.BLD.update(json.load(open(f'/tmp/bld-{s}.json')))
    gfx.MJ_='/root/keep/all.json'
ROW=dict(L=[('diner@1',-16),('burger@10',-46),('house@10',-67),('market@10',-97),('hq@10',-138),('glasstower@10',-181),('offices@10',-221),('hospital@10',-262)],
         R=[('cinema@1',-20),('donut@10',-50),('bowling@10',-79),('hq@10',-120),('house@10',-150),('glasstower@10',-182),('offices@10',-221),('house@10',-252)])
CAM=(0,4.6,45);AT=(0,5.5,0);FOV=45
def add(name,vs,fs,mats,idx=None,smooth=True):
    me=bpy.data.meshes.new(name); me.from_pydata([rb(v) for v in vs],[],fs)
    for m in mats: me.materials.append(m)
    for i,p in enumerate(me.polygons):
        p.use_smooth=smooth
        if idx: p.material_index=idx[i]
    b_=bmesh.new(); b_.from_mesh(me); bmesh.ops.recalc_face_normals(b_,faces=b_.faces); b_.to_mesh(me); b_.free()
    o=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(o); return o
def tube(a,r,m,n=6):
    a=[np.array(p,float) for p in a]; vs=[];fs=[]
    for i,p in enumerate(a):
        d=a[min(i+1,len(a)-1)]-a[max(i-1,0)]; d/=np.linalg.norm(d); u=np.cross(d,(0,0,1) if abs(d[2])<.9 else (1,0,0)); u/=np.linalg.norm(u); v=np.cross(d,u)
        for j in range(n): f=2*math.pi*j/n; vs.append(p+r*(math.cos(f)*u+math.sin(f)*v))
    for i in range(len(a)-1):
        for j in range(n): k=i*n; fs.append((k+j,k+(j+1)%n,k+n+(j+1)%n,k+n+j))
    return add('tube',vs,fs,[m])
def orb(p,r,m,sy=1,seg=16):
    vs=[];fs=[];nv=seg//2
    for i in range(nv+1):
        for j in range(seg): a=math.pi*i/nv; f=2*math.pi*j/seg; vs.append((p[0]+r*math.sin(a)*math.cos(f),p[1]+r*sy*math.cos(a),p[2]+r*math.sin(a)*math.sin(f)))
    for i in range(nv):
        for j in range(seg): k=i*seg; fs.append((k+j,k+(j+1)%seg,k+seg+(j+1)%seg,k+seg+j))
    return add('orb',vs,fs,[m])
def strings(X,cols,rows=(-30,-64,-98,-132),top=13.2,sag=2.1):   # festoon bulbs from lamp to lamp, over the road
    wire=plain('23262e',.6); cap=plain('2b2f38',.5); ms=[plain(c,.25,emit=2.2) for c in cols]; e=X+2.2
    for z in rows:
        P=[(-e+2*e*i/48,top-sag*(1-((i/24)-1)**2),z) for i in range(49)]; tube(P,.045,wire)
        for i in range(2,47,3): x,y,_=P[i]; orb((x,y-.16,z),.1,cap,1.3,8); orb((x,y-.5,z),.3,ms[(i//3)%len(ms)],1.25,14)
def december(X):
    strings(X,['ff4d4d','ffd23e','4fc3ff','5fe07a'])
    leaf=[plain(c,.9) for c in('1f6a38','2c8048')]; red=plain('d3212b',.45); berry=plain('e5343f',.3)
    for z in(-30,-64,-98):
        for s in(-1,1):   # a wreath with a red bow on the street side of each near lamp
            c=(s*(X+2.2),7.6,z+.62); random.seed(z)
            for k in range(26): f=2*math.pi*k/26; r=1.0+random.uniform(-.06,.06); orb((c[0]+r*math.cos(f),c[1]+r*math.sin(f),c[2]+random.uniform(-.05,.1)),.3+random.uniform(-.03,.05),leaf[k%2],1,8)
            for k in range(8): f=2*math.pi*(k+.5)/8; orb((c[0]+math.cos(f),c[1]+math.sin(f),c[2]+.34),.12,berry,1,8)
            y=c[1]-1; q=c[2]+.4
            for d in(-1,1):
                add('bow',[(c[0],y,q),(c[0]+d*.75,y+.42,q+.05),(c[0]+d*.75,y-.3,q+.05),(c[0],y,q+.22)],[(0,1,2),(3,1,2),(0,1,3),(0,2,3)],[red],smooth=False)
                add('tail',[(c[0],y,q),(c[0]+d*.18,y,q),(c[0]+d*.55,y-1.05,q+.05),(c[0]+d*.22,y-1.1,q+.05)],[(0,1,2,3)],[red],smooth=False)
            orb((c[0],y,q+.12),.17,red,1,10)
def pumpkin(x,z,r,y=.45,face=0,m=None):
    lobes=10; nu=80; nv=26; vs=[];fs=[]; ca,sa=math.cos(face),math.sin(face)
    def at(a,f):    # a from the top, f round it (0 looks at the camera)
        k=1-.085*(1-abs(math.sin(lobes*f/2+math.pi/2)))*math.sin(a)-.16*math.exp(-(a/.3)**2); R=r*k
        px,pz=R*math.sin(a)*math.sin(f),R*math.sin(a)*math.cos(f); return (x+px*ca+pz*sa,y+r*.8+R*.8*math.cos(a),z-px*sa+pz*ca)
    for i in range(nv+1):
        for j in range(nu): vs.append(at(math.pi*i/nv,2*math.pi*j/nu))
    for i in range(nv):
        for j in range(nu): k=i*nu; fs.append((k+j,k+(j+1)%nu,k+nu+(j+1)%nu,k+nu+j))
    add('pumpkin',vs,fs,[m['skin']]); tube([(x,y+1.5*r,z),(x+.03*r,y+1.72*r,z),(x+.16*r,y+1.92*r,z+.04*r)],.11*r,m['stem'],8)
    if face is None: return
    def cut(pts):   # a shape cut in the front, glowing: laid on the skin
        n=12; G=[]; q=[]; xs=[p[0] for p in pts]; ys=[p[1] for p in pts]
        import mathutils.geometry as mg
        tri=mg.tessellate_polygon([[Vector((a,b,0)) for a,b in pts]]); P=[Vector((a,b,0)) for a,b in pts]; bm=bmesh.new(); v=[bm.verts.new(p) for p in P]
        for t in tri: bm.faces.new([v[i] for i in t])
        bmesh.ops.subdivide_edges(bm,edges=bm.edges[:],cuts=5,use_grid_fill=True); bm.verts.ensure_lookup_table(); bm.verts.index_update()
        W=[]
        for w in bm.verts:
            p=np.array(at(math.pi/2-w.co.y,w.co.x)); c=np.array((x,y+r*.8,z)); d=(p-c)/np.linalg.norm(p-c); W.append(tuple(p+d*.025*r))
        F=[[w.index for w in f.verts] for f in bm.faces]; bm.free(); add('cut',W,F,[m['glow']])
    for d in(-1,1): cut([(d*.16,.14),(d*.52,.16),(d*.36,.5)][::d])
    cut([(-.09,-.02),(.09,-.02),(0,.13)])
    cut([(-.62,-.12),(-.4,-.24),(-.3,-.16),(-.2,-.29),(.06,-.32),(.14,-.22),(.24,-.3),(.42,-.24),(.62,-.12),(.46,-.44),(.2,-.58),(.1,-.47),(-.02,-.6),(-.24,-.57),(-.46,-.44)])
def halloween(X):
    strings(X,['ff8a1f','a855f7','ff8a1f','7ee04a'])
    m=dict(skin=plain('f57c14',.45,coat=.25),stem=plain('5d7a34',.8),glow=plain('ffd84a',.5,emit=5))
    for s in(-1,1):
        for z in(-30,-64,-98,-132):
            for dx,dz,r in((-.2,2.1,1.25),(2.0,1.3,.85),(-1.25,3.5,.62)): pumpkin(s*(X+2.2+dx),z+dz,r,face=-s*.3+(.25 if r<1 else 0)*s,m=m)
def street(season,W,spp,cars=()):
    season,_,holiday=season.partition('-'); load_season(season); win=season=='winter'
    sc=start(W,W*9//16,spp,cars,sorted({n for v in ROW.values() for n,_ in v}|{'lamp@1','pine@1','tree@1','hedge@1'}))
    sky([(0,'e6f4ff'),(.07,'b9e0ff'),(.22,'56adf5'),(.45,'2380e4'),(1,'1565c8')],1.0,cloud='ffffff',lo=.53,hi=.64)
    for n_ in bpy.context.scene.world.node_tree.nodes:
        if n_.bl_idname=='ShaderNodeMapping': n_.inputs['Location'].default_value=(4.1,0,0); n_.inputs['Scale'].default_value=(2.6,2.6,6)
    X=15; AIRH=230
    ground={'winter':'eef4fb','spring':'6cc13a','summer':'58b52c','fall':'a9a63a'}[season]
    flat('ground',[(-900,-1200),(900,-1200),(900,120),(-900,120)],ground,.8,y=-.2)
    road=flat('road',[(-X,-1200),(X,-1200),(X,120),(-X,120)],'a6acb8',.5,mat='Asphalt')
    for s in(-1,1):
        rbox((14,.9,1400),.12,plain('c9ced6' if win else '8f959f',.8),T_((s*(X+7),.0,-560)),seg=2)
        rbox((1.2,1.0,1400),.15,plain('e4e8ee' if win else 'b4b9c2',.7),T_((s*(X+.6),.02,-560)),seg=2)
    for q in(-5,5):
        for z in range(-500,80,16): flat('dash',[(q-.2,z),(q+.2,z),(q+.2,z+8),(q-.2,z+8)],'ffffff',.5,y=.02)
    random.seed(4)
    if win:
        for s in(-1,1):
            vs=[];fs=[];ns=260;nc=9; g=[random.uniform(.55,1.15) for _ in range(ns+4)]
            for i in range(ns):
                z=60-i*1.6; a=(g[i]+2*g[i+1]+g[i+2])/4
                for j in range(nc):
                    t=j/(nc-1); vs.append(rb((s*(X-.75+3.4*t),1.25*a*math.sin(math.pi*t)**.8+.45*t,z)))
            for i in range(ns-1):
                for j in range(nc-1): k=i*nc+j; fs.append((k,k+1,k+nc+1,k+nc))
            me=bpy.data.meshes.new('bank'); me.from_pydata(vs,[],fs)
            for p_ in me.polygons: p_.use_smooth=True
            me.materials.append(plain('f4f8ff',.75)); o=bpy.data.objects.new('bank',me); bpy.context.scene.collection.objects.link(o)
            b_=bmesh.new(); b_.from_mesh(me); bmesh.ops.recalc_face_normals(b_,faces=b_.faces); b_.to_mesh(me); b_.free()
    for s,k in((-1,'L'),(1,'R')):
        for n,z in ROW[k]: bld(n,T_((s*(X+14+{'cinema@1':19,'hospital@10':19.5,'glasstower@10':19.5}.get(n,10.5)),.4,z))@R_(-s*90,'Y'))
    for z in(-30,-64,-98,-132,-166,-200):
        for s in(-1,1): bld('lamp@1',T_((s*(X+2.2),.45,z))@R_(90 if s<0 else 270,'Y'),.9)
    T='pine@1' if win else 'tree@1'
    for s,z,k in((-1,-13,.66),(-1,-82,.7),(-1,-116,.6),(-1,-186,.7),(1,-48,.72),(1,-82,.58),(1,-150,.7),(1,-186,.6)): bld(T,T_((s*(X+5.5),.4,z))@R_(z*9,'Y'),k*(1 if win else .95))
    for s,z in((-1,-48),(1,-13),(1,-116),(-1,-150)): bld('hedge@1',T_((s*(X+5),.4,z))@R_(90,'Y'),.6)
    if holiday: {'december':december,'halloween':halloween}[holiday](X)
    for n,x,z,k in[('hq@10',-62,-560,1.5),('glasstower@10',-14,-600,1.6),('house@10',18,-570,1.35),('offices@10',52,-620,1.5),('hospital@10',-96,-620,1.4),('glasstower@10',98,-640,1.5)]: bld(n,T_((x,0,z)),k*.62)
    m=bpy.data.materials.new('air'); m.use_nodes=True; nt=m.node_tree; nt.nodes.clear(); o_=nt.nodes.new('ShaderNodeOutputMaterial'); mx=nt.nodes.new('ShaderNodeMixShader'); tr=nt.nodes.new('ShaderNodeBsdfTransparent'); em=nt.nodes.new('ShaderNodeEmission'); em.inputs[0].default_value=(*lin('c3e2fb'),1)
    nt.links.new(tr.outputs[0],mx.inputs[1]); nt.links.new(em.outputs[0],mx.inputs[2]); nt.links.new(mx.outputs[0],o_.inputs[0])
    me=bpy.data.meshes.new('air'); me.from_pydata([rb(p) for p in((-190,-1,-500),(190,-1,-500),(190,AIRH,-500),(-190,AIRH,-500))],[],[(0,1,2,3)]); me.materials.append(m)
    at=me.color_attributes.new('h','FLOAT_COLOR','CORNER')
    for q,c_ in zip(at.data,(.62,.62,0,0)): q.color=(c_,c_,c_,1)
    vc=nt.nodes.new('ShaderNodeVertexColor'); vc.layer_name='h'; nt.links.new(vc.outputs[0],mx.inputs[0])
    o=bpy.data.objects.new('air',me); bpy.context.scene.collection.objects.link(o); o.visible_shadow=False
    sun(-9,36,5.2,(1,.90,.74),.8); light('AREA',(12,14,26),2600,(.95,.97,1),12,(0,3,0))
    c=camera(CAM,AT,FOV); sc.view_settings.exposure=.28-.38; c.data.dof.use_dof=True; c.data.dof.focus_distance=44; c.data.dof.aperture_fstop=.5
    sc.render.use_persistent_data=True
    return sc,c,road
def shot(out): bpy.context.scene.render.filepath=out; bpy.ops.render.render(write_still=True)
def border(b):
    r=bpy.context.scene.render; r.use_border=b is not None; r.use_crop_to_border=True
    if b: r.border_min_x,r.border_max_x,r.border_min_y,r.border_max_y=b[0],b[2],1-b[3],1-b[1]
