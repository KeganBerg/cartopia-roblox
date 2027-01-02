# New page graphics kit (2027-01-02): real game cars, buildings and people in Blender Cycles.
import sys; sys.path.insert(0,'/root/hero')
from imp import *
import imp as I
from mathutils import Matrix, Vector
MJ_='/root/keep/meshes.json'
CARS={}
for f in('/tmp/herocars.json','/tmp/hc2.json'): CARS.update(json.load(open(f)))
CARS={k.split('=')[0]:v for k,v in CARS.items()}
BLD=json.load(open('/tmp/bld.json'))
B=Matrix(((1,0,0,0),(0,0,-1,0),(0,1,0,0),(0,0,0,1)))
rx=lambda M:B@M@B.inverted()
T_=Matrix.Translation; R_=lambda a,x:Matrix.Rotation(math.radians(a),4,x)
def start(w,h,spp,cars=(),blds=(),view='Khronos PBR Neutral',transparent=False):
    bpy.ops.wm.read_factory_settings(use_empty=True); I._m.clear()
    want=set(p['mesh'] for l in [CARS[c] for c in cars]+[BLD[b] for b in blds] for p in l if p.get('mesh'))
    m=json.load(open(MJ_)); I.MESH={k:v for k,v in m.items() if k in want or k.startswith('avatar')}
    print('missing',[k for k in want if k not in m])
    sc=setup(w,h,spp); sc.view_settings.view_transform=view; sc.view_settings.look='None'; sc.render.film_transparent=transparent
    return sc
def recolor(parts,frm,to): return [dict(p,color=to if p['color'].upper()==frm.upper() else p['color']) for p in parts]
def car(name,M,paint=None,steer=0,was=None,scale=1,spin=0,drop=(),under=False):
    parts=CARS[name]
    if paint: parts=recolor(parts,was or max(((p['size'][0]*p['size'][2],p['color']) for p in parts if p['material']!='Glass'))[1],paint)
    parts=[p for p in parts if p.get('mesh') not in drop]
    I.POLICE=name.startswith('svc:police') or name=='pdcruiser'
    wh={};body=[]
    for p in parts:
        s=p['size'];x,y,z=p['cf'][:3]
        if s[0]<2.4 and abs(s[1]-s[2])<.3 and 1.2<s[1]<5.5 and abs(x)>1.5 and abs(z)>2.2: wh.setdefault((x>0,z>0),[]).append(dict(p,wheel=True))
        else: body.append(p)
    MM=M@Matrix.Scale(scale,4); obs=I.build(name,body,I.carmat)
    for o in obs: o.matrix_world=rx(MM)
    if under:  # seen from below: a dark underbody, as the game's floor pan is
        ub=plain('17181c',.6)
        for o in obs:
            o.data.materials.append(ub); k=len(o.data.materials)-1
            for pl in o.data.polygons:
                if pl.normal.z<-.6 and pl.center.z<2.0: pl.material_index=k
    for (r,f),l in wh.items():
        c=np.array(l[0]['cf'][:3]); X=np.eye(4); X[:3,3]=-c
        for o in I.build(name+'w',l,I.carmat,X): o.matrix_world=rx(MM@T_(c.tolist())@R_(steer if f else 0,'Y')@R_(spin,'X')); obs.append(o)
    return obs
def wmat(p):
    k=I.worldmat(p)
    if k is None: return None
    c=[int(p['color'][i:i+2],16) for i in(0,2,4)]
    if p.get('mesh') and c[1]>c[0]*1.15 and c[1]>c[2]*1.15: return 'leaf'
    return k
def bld(name,M,scale=1,night=False):
    parts=BLD[name]; obs=I.build(name,parts,wmat,bevel=.05)
    for o in obs: o.matrix_world=rx(M@Matrix.Scale(scale,4))
    c=bpy.data.collections.new('t'); bpy.context.scene.collection.children.link(c)
    X=np.array(M@Matrix.Scale(scale,4)); texts(parts,X,c,.3); return obs
def flat(name,pts,col,rough=.6,mat=None,y=0):
    me=bpy.data.meshes.new(name); me.from_pydata([rb((x,y,z)) for x,z in pts],[],[tuple(range(len(pts)))]); me.update()
    if me.polygons[0].normal.z<0: me.flip_normals()
    o=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(o)
    if mat:
        a=me.color_attributes.new('Col','FLOAT_COLOR','CORNER'); 
        for q in a.data: q.color=(*lin(col),1)
        me.materials.append(MATS(mat))
    else: me.materials.append(plain(col,rough))
    return o
def plain(col,rough=.5,emit=0,coat=0):
    m=bpy.data.materials.new('p'); m.use_nodes=True; i=m.node_tree.nodes['Principled BSDF'].inputs; i['Base Color'].default_value=(*lin(col),1); i['Roughness'].default_value=rough; i['Coat Weight'].default_value=coat
    if emit: i['Emission Color'].default_value=(*lin(col),1); i['Emission Strength'].default_value=emit
    return m
def rbox(size,r,mat,M,seg=5,sq=None):
    import bmesh
    me=bpy.data.meshes.new('b'); b=bmesh.new(); bmesh.ops.create_cube(b,size=1)
    for v in b.verts: v.co=Vector((v.co.x*size[0],v.co.y*size[2],v.co.z*size[1]))
    bmesh.ops.bevel(b,geom=b.edges[:],offset=r,segments=seg,profile=.5,affect='EDGES'); b.to_mesh(me); b.free()
    for p in me.polygons: p.use_smooth=True
    me.materials.append(mat); o=bpy.data.objects.new('b',me); bpy.context.scene.collection.objects.link(o); o.matrix_world=rx(M); return o
def face(img,M,s):
    """the face wraps the head's rounded front (+z)"""
    m=bpy.data.materials.new('face'); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(f'/root/hero/{img}.png',check_existing=True); t.extension='CLIP'
    nt.links.new(t.outputs[0],b.inputs['Base Color']); nt.links.new(t.outputs[1],b.inputs['Alpha']); b.inputs['Roughness'].default_value=.9; b.inputs['Specular IOR Level'].default_value=.1
    n=24; vs=[];uv=[];fs=[]; R=.64
    for j in range(n+1):
        for i in range(n+1):
            u,v=i/n-.5,j/n-.5; x=u*1.12
            z=(R**4-abs(x)**4)**.25*.965+.012 if abs(x)<R else 0
            vs.append((x*s,-z*s,v*1.12*s)); uv.append((.5+u,.5+v))
    for j in range(n):
        for i in range(n): a=j*(n+1)+i; fs.append((a,a+1,a+n+2,a+n+1))
    me=bpy.data.meshes.new('face'); me.from_pydata(vs,[],fs); ul=me.uv_layers.new()
    for lp in me.loops: ul.data[lp.index].uv=uv[lp.vertex_index]
    me.materials.append(m); o=bpy.data.objects.new('face',me); bpy.context.scene.collection.objects.link(o); o.matrix_world=rx(M); return o
def head(M,skin,hair,hcol,img):
    # superellipse pillar with soft top and bottom, the Roblox block head
    n=64; prof=[(-.6,.0),(-.6,.46),(-.57,.56),(-.5,.62),(-.4,.64),(.4,.64),(.5,.62),(.57,.56),(.6,.46),(.6,0)]; vs=[];fs=[]
    for y,r in prof:
        for k in range(n):
            a=2*math.pi*k/n; c,s=math.cos(a),math.sin(a); q=r/((abs(c)**4+abs(s)**4)**.25); vs.append((q*c,q*s*.965,y))
    for j in range(len(prof)-1):
        for k in range(n): fs.append((j*n+k,j*n+(k+1)%n,(j+1)*n+(k+1)%n,(j+1)*n+k))
    me=bpy.data.meshes.new('head'); me.from_pydata(vs,[],fs); me.materials.append(skin)
    for p in me.polygons: p.use_smooth=True
    o=bpy.data.objects.new('head',me); bpy.context.scene.collection.objects.link(o); o.matrix_world=rx(M)
    face(img,M,1)
    if hair:
        size,off=HAIR[hair]; size=(size[0]*1.1,size[1]*1.08,size[2]*1.13); off=(off[0],off[1]-.03,off[2]+.01)
        for h in I.build('hair',[dict(cf=[*off,1,0,0,0,1,0,0,0,1],size=size,color=hcol,material='SmoothPlastic',mesh='avatar:'+hair)],lambda p:'hair'): h.matrix_world=rx(M)
        h.data.materials[0]=plain(hcol,.38)
# (piece size, its middle from the head's middle), measured from client/TownLife's own people
HAIR={'bHairSpiky':((1.48,1.34,1.37),(0,.36,0)),'bHairPony':((1.36,1.41,1.92),(0,.03,-.24))}
def person(M,img='hype',top='1e88e5',jacket='e53935',pants='1f2a44',skin='f0b78f',hair='bHairSpiky',hcol='6d3b1e',armL=(0,0,0),armR=(0,0,0),hd=(0,0,0),legs=True,scale=1,lean=0,legL=0,legR=0,shoes='fafafa'):
    """arm = (raise forward, out to the side, elbow bend); hd = (yaw, pitch, tilt)"""
    M=M@Matrix.Scale(scale,4); S=plain(skin,.42); S.node_tree.nodes['Principled BSDF'].inputs['Subsurface Weight'].default_value=.12; S.node_tree.nodes['Principled BSDF'].inputs['Subsurface Radius'].default_value=(.3,.1,.06)
    Tm=plain(top,.6); J=plain(jacket or top,.55); P=plain(pants,.6); W=plain(shoes,.4)
    hip=M@T_((0,1.9,0))@R_(lean,'X')
    rbox((1.6,1.8,1.02),.1,Tm,hip@T_((0,1.05,0)))
    if jacket:
        for s in(-1,1): rbox((.52,1.84,1.16),.1,J,hip@T_((s*.58,1.06,0)))
        rbox((1.64,1.84,.5),.1,J,hip@T_((0,1.06,-.34)))
        for s in(-1,1): rbox((.2,.95,.1),.045,J,hip@T_((s*.35,1.5,.56))@R_(-s*16,'Z'))
    for s,(f,o,e) in((1,armL),(-1,armR)):
        sh=hip@T_((s*.86,1.7,0))@R_(-f,'X')@R_(s*o,'Z')
        rbox((.68,1.0,.7),.09,J,sh@T_((s*.3,-.32,0)))
        el=sh@T_((s*.3,-.72,0))@R_(-e,'X')
        rbox((.67,.85,.69),.09,J,el@T_((0,-.34,0))); rbox((.64,.46,.66),.12,S,el@T_((0,-.92,0)))
    if legs:
        rbox((1.58,.5,1.0),.08,P,hip@T_((0,.02,0)))
        for s,a in((1,legL),(-1,legR)):
            l=M@T_((s*.4,1.85,0))@R_(-a,'X'); rbox((.77,1.6,.8),.08,P,l@T_((0,-.75,0))); rbox((.8,.34,1.04),.1,W,l@T_((0,-1.68,.1)))
    H=hip@T_((0,1.98,0))@R_(hd[0],'Y')@R_(hd[1],'X')@R_(hd[2],'Z')@T_((0,.58,0)); head(H,S,hair,hcol,img); return H
def light(kind,loc,e,col=(1,1,1),size=1,at=None,spread=None):
    l=bpy.data.lights.new('l',kind); l.energy=e; l.color=col
    if kind=='AREA': l.size=size
    elif kind=='SUN': l.angle=math.radians(size)
    else: l.shadow_soft_size=size
    if spread and kind=='AREA': l.spread=math.radians(spread)
    o=bpy.data.objects.new('l',l); bpy.context.scene.collection.objects.link(o); o.location=rb(loc)
    if at is not None: o.rotation_euler=(Vector(rb(at))-o.location).to_track_quat('-Z','Y').to_euler()
    return o
def sun(az,el,e,col=(1,.95,.86),soft=1.5):
    a,b=math.radians(az),math.radians(el); d=Vector((math.sin(a)*math.cos(b),math.sin(b),math.cos(a)*math.cos(b))); return light('SUN',tuple(d*50),e,col,soft,(0,0,0))
def sky(stops,strength=1,cloud=None,lo=.5,hi=.7):
    sc=bpy.context.scene; W=bpy.data.worlds.new('sky'); sc.world=W; W.use_nodes=True; nt=W.node_tree; L=nt.links.new; bg=nt.nodes['Background']
    tc=N(nt,'ShaderNodeTexCoord'); sx=N(nt,'ShaderNodeSeparateXYZ'); L(tc.outputs['Generated'],sx.inputs[0]); r=N(nt,'ShaderNodeValToRGB'); L(sx.outputs['Z'],r.inputs[0]); e=r.color_ramp.elements
    while len(e)<len(stops): e.new(.5)
    for q,(p,c) in zip(e,stops): q.position=p; q.color=(*lin(c),1)
    out=r.outputs[0]
    if cloud:
        mp=N(nt,'ShaderNodeMapping'); L(tc.outputs['Generated'],mp.inputs[0]); mp.inputs['Scale'].default_value=(1.5,1.5,4.5); cn=N(nt,'ShaderNodeTexNoise'); L(mp.outputs[0],cn.inputs['Vector']); cn.inputs['Scale'].default_value=2.2; cn.inputs['Detail'].default_value=7; cn.inputs['Roughness'].default_value=.5
        cr=N(nt,'ShaderNodeMapRange'); cr.interpolation_type='SMOOTHSTEP'; L(cn.outputs['Fac'],cr.inputs[0]); cr.inputs[1].default_value=lo; cr.inputs[2].default_value=hi; mx=N(nt,'ShaderNodeMix',data_type='RGBA'); L(cr.outputs[0],mx.inputs[0]); L(out,mx.inputs[6]); mx.inputs[7].default_value=(*lin(cloud),1); out=mx.outputs[2]
    L(out,bg.inputs[0]); bg.inputs[1].default_value=strength
def render(out,cam,at,fov,roll=0,exp=0,dof=None):
    sc=bpy.context.scene; c=camera(cam,at,fov,roll); sc.view_settings.exposure=exp-.38
    if dof: c.data.dof.use_dof=True; c.data.dof.focus_distance=dof[0]; c.data.dof.aperture_fstop=dof[1]
    sc.render.filepath=out; bpy.ops.render.render(write_still=True)
_old=I.MATS
def MATS(key):
    new=key not in I._m; m=_old(key)
    if new and key=='paint':
        i=m.node_tree.nodes['Principled BSDF'].inputs; i['Metallic'].default_value=.12; i['Roughness'].default_value=.38; i['Coat IOR'].default_value=1.4; i['Coat Roughness'].default_value=.1
    return m
I.MATS=MATS
