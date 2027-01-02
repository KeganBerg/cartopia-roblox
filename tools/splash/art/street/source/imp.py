import bpy, json, numpy as np, math, os
MJ=os.environ.get('MJ','/root/keep/meshes.json'); MESH=None; CENT={}
def meshes():
    global MESH
    if MESH is None:
        p=f'/tmp/mu-{os.getpid()}.json'
        MESH=json.load(open(p))
    return MESH
def subset(scene_files):
    want=set()
    def visit(l):
        for p in l:
            if p.get('mesh'): want.add(p['mesh'])
    for f in scene_files:
        s=json.load(open(f)); 
        for l in ([s['parts']] if 'parts' in s else s.values()): visit(l)
    m=json.load(open(''+MJ+''))
    json.dump({k:m[k] for k in want if k in m},open(f'/tmp/mu-{os.getpid()}.json','w'))
    print('missing',[k for k in want if k not in m])
C=np.array([[-.5,-.5,-.5],[.5,-.5,-.5],[.5,.5,-.5],[-.5,.5,-.5],[-.5,-.5,.5],[.5,-.5,.5],[.5,.5,.5],[-.5,.5,.5]])
BF=[[0,3,2,1],[4,5,6,7],[0,1,5,4],[2,3,7,6],[1,2,6,5],[0,4,7,3]]
def cyl(n=32):
    a=np.linspace(0,2*np.pi,n,endpoint=False)
    v=[[-.5,.5*math.cos(t),.5*math.sin(t)] for t in a]+[[.5,.5*math.cos(t),.5*math.sin(t)] for t in a]
    f=[[i,(i+1)%n,n+(i+1)%n,n+i][::-1] for i in range(n)]
    return np.array(v+v),f+[list(range(2*n,3*n)),list(range(3*n,4*n))[::-1]],n
def ball(nu=24,nv=14):
    v=[];f=[]
    for j in range(nv+1):
        p=math.pi*j/nv
        for i in range(nu):
            t=2*math.pi*i/nu; v.append([.5*math.sin(p)*math.cos(t),.5*math.cos(p),.5*math.sin(p)*math.sin(t)])
    for j in range(nv):
        for i in range(nu): f.append([j*nu+i,j*nu+(i+1)%nu,(j+1)*nu+(i+1)%nu,(j+1)*nu+i])
    return np.array(v),f
def wedge():
    v=np.array([[-.5,-.5,-.5],[.5,-.5,-.5],[.5,-.5,.5],[-.5,-.5,.5],[-.5,.5,.5],[.5,.5,.5]])
    return v,[[0,1,2,3],[3,2,5,4],[0,4,5,1],[0,3,4],[1,5,2]]
def corner():
    v=np.array([[-.5,-.5,-.5],[.5,-.5,-.5],[.5,-.5,.5],[-.5,-.5,.5],[.5,.5,-.5]])
    return v,[[0,3,2,1],[1,2,4],[0,1,4],[2,3,4],[3,0,4]]
def bbox(size,r):
    # bevelled box, returns verts scaled to size, faces
    s=np.array(size)/2; r=min(r,s.min()*.45); v=[];idx={}
    for sx in(-1,1):
        for sy in(-1,1):
            for sz in(-1,1):
                c=np.array([sx,sy,sz])
                for ax in range(3):
                    p=c*(s-r); p[ax]=c[ax]*s[ax]; idx[(sx,sy,sz,ax)]=len(v); v.append(p)
    f=[]
    for ax in range(3):
        o=[a for a in range(3) if a!=ax]
        for sg in(-1,1):
            q=[]
            for a,b in((-1,-1),(1,-1),(1,1),(-1,1)):
                k=[0,0,0];k[ax]=sg;k[o[0]]=a;k[o[1]]=b;q.append(idx[(*k,ax)])
            f.append(q)
    for ax in range(3):
        o=[a for a in range(3) if a!=ax]
        for a in(-1,1):
            for b in(-1,1):
                k0=[0,0,0];k0[o[0]]=a;k0[o[1]]=b;k1=list(k0);k0[ax]=-1;k1[ax]=1
                f.append([idx[(*k0,o[0])],idx[(*k1,o[0])],idx[(*k1,o[1])],idx[(*k0,o[1])]])
    for sx in(-1,1):
        for sy in(-1,1):
            for sz in(-1,1): f.append([idx[(sx,sy,sz,a)] for a in range(3)])
    return np.array(v),f
CY,CYF,_=cyl(); BA,BAF=ball(); WE,WEF=wedge(); CO,COF=corner()
def lin(h):
    c=[int(h[i:i+2],16)/255 for i in(0,2,4)]
    return [x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4 for x in c]
def build(name,parts,matfor,M=np.eye(4),bevel=0.0,coll=None):
    """M: 4x4 Roblox-space transform applied after each part's cf"""
    G={}
    for p in parts:
        if p.get('transparency',0)>=1: continue
        key=matfor(p)
        if key is None: continue
        g=G.setdefault(key,dict(v=[],f=[],n=0,c=[],s=[]))
        sz=np.array(p['size'],float); smooth=False
        sh=p.get('shape')
        if p.get('mesh') and p['mesh'] in meshes():
            m=meshes()[p['mesh']]; v=np.array(m['pos'],float).reshape(-1,3); f=np.array(m['idx']).reshape(-1,3)
            ms=np.array(m['size'],float); v=v*np.where(ms<1e-4,1,sz/np.maximum(ms,1e-9))
            if p.get('imported'): v=v*[-1,1,-1]
            smooth=bool(m.get('nrm') or m.get('smooth'))
            smooth=True; f=f[(f[:,0]!=f[:,1])&(f[:,1]!=f[:,2])&(f[:,0]!=f[:,2])]
            f=f.tolist()
        elif sh=='Cylinder' : v,f=CY*sz,CYF; smooth=True
        elif sh in('Ball','ellipsoid','head'): v,f=BA*sz,BAF; smooth=True
        elif sh=='Wedge': v,f=WE*sz,WEF
        elif sh=='CornerWedge': v,f=CO*sz,COF
        else:
            if bevel and sz.min()>.25: v,f=bbox(sz,bevel)
            else: v,f=C*sz,BF
        if sh in(None,'Block') and not p.get('mesh') and sz.min()>.2: v=v*(1+(.012+.02*((hash((tuple(p['cf'][:3]),tuple(p['size'])))%9973)/9973))/np.maximum(sz,1))
        cf=p['cf']; R=np.array(cf[3:]).reshape(3,3); v=v@R.T+np.array(cf[:3])
        v=v@M[:3,:3].T+M[:3,3]
        v=np.stack([v[:,0],-v[:,2],v[:,1]],1)
        n=g['n']; g['v'].append(v); g['f']+= [[i+n for i in q] for q in f]; g['n']+=len(v)
        col=lin(p['color'])+[1-p.get('transparency',0)]
        g['c']+= [col]*len(f); g['s']+=[smooth]*len(f)
    obs=[]
    for key,g in G.items():
        me=bpy.data.meshes.new(f'{name}:{key}'); me.from_pydata(np.concatenate(g['v']).tolist(),[],g['f'])
        a=me.color_attributes.new('Col','FLOAT_COLOR','CORNER') 
        lt=np.zeros(len(me.polygons),int); me.polygons.foreach_get('loop_total',lt)
        a.data.foreach_set('color',np.repeat(np.array(g['c'],dtype=np.float32),lt,axis=0).ravel())
        me.polygons.foreach_set('use_smooth',np.array(g['s'],bool)); 
        me.update(); 
        o=bpy.data.objects.new(me.name,me); (coll or bpy.context.scene.collection).objects.link(o)
        me.materials.append(MATS(key)); obs.append(o)
    return obs
def N(nt,t,**k):
    n=nt.nodes.new(t)
    for a,b in k.items(): setattr(n,a,b)
    return n
_m={}; AS=.27
def MATS(key):
    if key in _m: return _m[key]
    m=bpy.data.materials.new(key); m.use_nodes=True; nt=m.node_tree; L=nt.links.new
    b=nt.nodes['Principled BSDF']; I=b.inputs
    col=N(nt,'ShaderNodeVertexColor',layer_name='Col'); base=col.outputs['Color']
    geo=N(nt,'ShaderNodeNewGeometry'); pos=geo.outputs['Position']
    if key.startswith(('paint','trim','rubber','rim','carglass')):
        tc=N(nt,'ShaderNodeTexCoord'); pos=tc.outputs['Object']
    def noise(scale,detail=6,rough=.6,vec=None):
        n=N(nt,'ShaderNodeTexNoise'); n.inputs['Scale'].default_value=scale; n.inputs['Detail'].default_value=detail; n.inputs['Roughness'].default_value=rough; L(vec or pos,n.inputs['Vector']); return n.outputs['Fac']
    def ramp(f,a,b_,lo=0.,hi=1.):
        r=N(nt,'ShaderNodeMapRange'); L(f,r.inputs[0]); r.inputs[1].default_value=a; r.inputs[2].default_value=b_; r.inputs[3].default_value=lo; r.inputs[4].default_value=hi; return r.outputs[0]
    def mul(c,f):
        x=N(nt,'ShaderNodeMix',data_type='RGBA',blend_type='MULTIPLY'); x.inputs[0].default_value=1; L(c,x.inputs[6])
        L(f,x.inputs[7]); return x.outputs[2]
    def bump(h,s,d,prev=None):
        x=N(nt,'ShaderNodeBump'); x.inputs['Strength'].default_value=s; x.inputs['Distance'].default_value=d; L(h,x.inputs['Height'])
        if prev: L(prev,x.inputs['Normal'])
        return x.outputs[0]
    I['Roughness'].default_value=.5
    if key=='paint':
        L(mul(base,ramp(noise(.6,3),0,1,.92,1.05)),I['Base Color']); I['Metallic'].default_value=.55; I['Roughness'].default_value=.3
        v=N(nt,'ShaderNodeTexVoronoi'); v.inputs['Scale'].default_value=90; L(pos,v.inputs['Vector'])
        nm=N(nt,'ShaderNodeNormalMap'); mixc=N(nt,'ShaderNodeMix',data_type='RGBA'); mixc.inputs[0].default_value=.05; mixc.inputs[6].default_value=(.5,.5,1,1); L(v.outputs['Color'],mixc.inputs[7]); L(mixc.outputs[2],nm.inputs['Color']); L(nm.outputs[0],I['Normal'])
        I['Coat Weight'].default_value=1; I['Coat Roughness'].default_value=.03
    elif key=='trim':
        L(base,I['Base Color']); L(ramp(noise(5),.3,.7,.3,.5),I['Roughness'])
    elif key=='rubber':
        L(mul(base,ramp(noise(4),.2,.8,.6,1.1)),I['Base Color']); L(ramp(noise(3),.3,.7,.6,.85),I['Roughness']); L(bump(noise(9),.25,.05),I['Normal'])
    elif key in('Metal','rim','DiamondPlate','CorrodedMetal'):
        L(base,I['Base Color']); I['Metallic'].default_value=.9 if key!='Metal' else .7; L(ramp(noise(.9),.3,.7,.22,.42),I['Roughness'])
    elif key=='carglass':
        L(mul(base,ramp(noise(1),0,1,.4,.4)),I['Base Color']); I['Roughness'].default_value=.03; I['IOR'].default_value=1.6; I['Coat Weight'].default_value=1; I['Coat Roughness'].default_value=.0
        I['Alpha'].default_value=.45
    elif key=='winglass':
        L(base,I['Base Color']); I['Roughness'].default_value=.03; I['Metallic'].default_value=0; I['Alpha'].default_value=.45; I['Specular IOR Level'].default_value=1; I['IOR'].default_value=1.9
        L(bump(noise(.12,2),.05,.4),I['Normal'])
    elif key=='glass':
        L(base,I['Base Color']); I['Roughness'].default_value=.04; I['Metallic'].default_value=.25; L(col.outputs['Alpha'],I['Alpha']); I['Specular IOR Level'].default_value=.9
    elif key.startswith('neon'):
        L(base,I['Base Color']); L(base,I['Emission Color']); I['Emission Strength'].default_value=float(key.split(':')[1]) if ':' in key else 3
    elif key=='soft':
        I['Alpha'].default_value=1; L(base,I['Base Color']); L(col.outputs['Alpha'],I['Alpha'])
    elif key=='Asphalt':
        big=noise(.02,5); fine=noise(1.6,8,.7)
        L(mul(base,ramp(big,.3,.7,AS*.7,AS*1.1)),I['Base Color'])
        wet=ramp(noise(.035,5,.62),.46,.6,.0,1.)
        r=N(nt,'ShaderNodeMix'); L(wet,r.inputs[0]); r.inputs[2].default_value=.62; r.inputs[3].default_value=.16; L(r.outputs[0],I['Roughness'])
        L(bump(fine,.28,.12),I['Normal']); I['Specular IOR Level'].default_value=.6
    elif key in('LeafyGrass','Grass','leaf'):
        L(mul(base,ramp(noise(.7),.25,.75,.65,1.25)),I['Base Color']); I['Roughness'].default_value=.7; I['Subsurface Weight'].default_value=.35; I['Subsurface Radius'].default_value=(.5,.9,.2); I['Subsurface Scale'].default_value=.6; L(bump(noise(1.8,8),.8,.5),I['Normal'])
    elif key=='lantern':
        L(base,I['Base Color']); I['Subsurface Weight'].default_value=1; I['Subsurface Radius'].default_value=(1,.4,.2); I['Subsurface Scale'].default_value=.8; L(base,I['Emission Color']); I['Emission Strength'].default_value=.75; I['Roughness'].default_value=.35
        L(bump(noise(2.5,4),.2,.1),I['Normal'])
    elif key=='shopglass':
        I['Base Color'].default_value=(.75,.85,.9,1); I['Roughness'].default_value=.02; I['Alpha'].default_value=.16; I['Specular IOR Level'].default_value=.8; I['Coat Weight'].default_value=1
    elif key=='ballskin':
        L(base,I['Base Color']); L(ramp(noise(.5,4),.3,.7,.28,.5),I['Roughness']); I['Coat Weight'].default_value=.35; I['Subsurface Weight'].default_value=.12; I['Subsurface Radius'].default_value=(1,1,1); L(bump(noise(5,3),.12,.05),I['Normal'])
    elif key=='ice':
        L(mul(base,ramp(noise(.25,5),.3,.7,.75,1.1)),I['Base Color']); I['Subsurface Weight'].default_value=.7; I['Subsurface Radius'].default_value=(.4,.9,1.4); I['Subsurface Scale'].default_value=1.2; I['Roughness'].default_value=.12; I['Coat Weight'].default_value=.6; L(bump(noise(.6,6),.35,.3),I['Normal'])
    elif key=='Snow':
        L(base,I['Base Color']); I['Subsurface Weight'].default_value=.6; I['Subsurface Radius'].default_value=(.6,.9,1.2); I['Subsurface Scale'].default_value=.8; L(bump(noise(.5,8),.6,.6),I['Normal'])
    elif key=='skin':
        L(base,I['Base Color']); I['Subsurface Weight'].default_value=.25; I['Subsurface Radius'].default_value=(1,.35,.2); I['Subsurface Scale'].default_value=.15; I['Roughness'].default_value=.42
    elif key=='Brick':
        sp=N(nt,'ShaderNodeSeparateXYZ'); L(pos,sp.inputs[0]); ad=N(nt,'ShaderNodeMath',operation='ADD'); L(sp.outputs[0],ad.inputs[0]); L(sp.outputs[1],ad.inputs[1]); cb=N(nt,'ShaderNodeCombineXYZ'); L(ad.outputs[0],cb.inputs[0]); L(sp.outputs[2],cb.inputs[1])
        bt=N(nt,'ShaderNodeTexBrick'); L(cb.outputs[0],bt.inputs['Vector']); bt.inputs['Color1'].default_value=(1,1,1,1); bt.inputs['Color2'].default_value=(.78,.78,.78,1); bt.inputs['Mortar'].default_value=(.62,.62,.62,1); bt.inputs['Scale'].default_value=.55; bt.inputs['Mortar Size'].default_value=.03
        L(mul(base,bt.outputs['Color']),I['Base Color']); I['Roughness'].default_value=.8; iv=N(nt,'ShaderNodeMath',operation='SUBTRACT'); iv.inputs[0].default_value=1; L(bt.outputs['Fac'],iv.inputs[1]); L(bump(iv.outputs[0],.35,.1),I['Normal'])
    else: # concrete, plaster, plastic...
        L(mul(base,ramp(noise(.12 if key!='Fabric' else 1.,6),.25,.75,.86,1.05)),I['Base Color'])
        r={'SmoothPlastic':(.32,.5),'Plastic':(.32,.5),'Fabric':(.8,.95),'Marble':(.1,.25)}.get(key,(.6,.9)); L(ramp(noise(.4),.3,.7,*r),I['Roughness'])
        if key not in('SmoothPlastic','Plastic','Marble'): L(bump(noise(1.2,8),.25,.12),I['Normal'])
    _m[key]=m; return m
POLICE=False
def carmat(p):
    h=p['color']; r,g,b=[int(h[i:i+2],16)/255 for i in(0,2,4)]; mx,mn=max(r,g,b),min(r,g,b); mat=p['material']; t=p.get('transparency',0)
    if mat=='Neon': return 'neon:4'
    if h.upper() in('FFFDE7','FFF3D6'): return 'neon:3' if h.upper()=='FFFDE7' else 'trim'
    if POLICE and h.upper() in('FF1744','1E5FD8'): return 'neon:1.7'
    if h.upper() in('FF1744',): return 'neon:2.2'
    if h.upper()=='1E5FD8': return 'neon:1.2'
    if t>.04 or mat=='Glass': return 'carglass'
    if mat=='Metal': return 'rim'
    if mx<.16 : return 'rubber' if p.get('wheel') else 'trim'
    return 'paint' if p.get('gloss',True) else 'trim'
def worldmat(p):
    t=p.get('transparency',0); m=p['material']
    if m=='Neon': return 'neon:2.5' if t<.05 else None
    if m=='Glass' or t>.04: return 'glass' if t<.9 else None
    return m
def setup(w,h,spp):
    sc=bpy.context.scene; sc.render.engine='CYCLES'; c=sc.cycles; c.device='CPU'; c.samples=spp; c.use_denoising=True; c.denoiser='OPENIMAGEDENOISE'; c.use_adaptive_sampling=True; c.adaptive_threshold=.03
    c.max_bounces=6; c.transparent_max_bounces=16; c.sample_clamp_indirect=4; c.caustics_reflective=False; c.caustics_refractive=False
    sc.render.resolution_x=w; sc.render.resolution_y=h; sc.render.threads_mode='AUTO'; sc.view_settings.view_transform='AgX'
    return sc
def rb(p): return (p[0],-p[2],p[1])
def camera(fr,at,fov_h,roll=0):
    from mathutils import Vector,Quaternion
    cd=bpy.data.cameras.new('c'); o=bpy.data.objects.new('c',cd); bpy.context.scene.collection.objects.link(o)
    f,a=Vector(rb(fr)),Vector(rb(at)); o.location=f; q=(a-f).to_track_quat('-Z','Y'); o.rotation_mode='QUATERNION'; o.rotation_quaternion=q@Quaternion((0,0,1),math.radians(roll))
    cd.angle=math.radians(fov_h); cd.clip_end=20000; cd.clip_start=.2; bpy.context.scene.camera=o; return o
import atexit; atexit.register(lambda: os.path.exists(f'/tmp/mu-{os.getpid()}.json') and os.remove(f'/tmp/mu-{os.getpid()}.json'))
def texts(parts,M,coll,glow=.5):
    import re; from mathutils import Matrix
    F_=bpy.data.fonts.load('/mnt/project-files/preview-fonts/LuckiestGuy.ttf'); W_={}; BB=Matrix(((1,0,0,0),(0,0,-1,0),(0,1,0,0),(0,0,0,1))); nw=0
    FM={'Front':((0,0,-1),2,(-1,0,0)),'Back':((0,0,1),2,(1,0,0)),'Left':((-1,0,0),0,(0,0,1)),'Right':((1,0,0),0,(0,0,-1))}
    for p in parts:
        t=p.get('text')
        if not t or not t.get('text') or t.get('face') not in FM: continue
        tx=re.sub(r'[^\x20-\x7e\n]','',t['text']).strip()
        if not tx: continue
        fg=t.get('fg') or 'FFFFFF'
        if fg not in W_:
            m=bpy.data.materials.new('w'); m.use_nodes=True; i=m.node_tree.nodes['Principled BSDF'].inputs; c=(*lin(fg),1); i['Base Color'].default_value=c; i['Emission Color'].default_value=c; i['Emission Strength'].default_value=glow; W_[fg]=m
        n,ax,r=FM[t['face']]; s=p['size']; w=s[0] if ax==2 else s[2]
        cu=bpy.data.curves.new('t','FONT'); cu.body=tx; cu.font=F_; cu.align_x='CENTER'; cu.align_y='CENTER'; cu.resolution_u=3; cu.extrude=.01; cu.materials.append(W_[fg])
        o=bpy.data.objects.new('t',cu); coll.objects.link(o); bpy.context.view_layer.update(); d=o.dimensions; k=min(w*.86/max(d.x,.01),s[1]*.72/max(d.y,.01)); bb=np.array(o.bound_box); mid=(bb.min(0)+bb.max(0))/2
        W=np.eye(4); W[:3,:3]=np.array(p['cf'][3:]).reshape(3,3); W[:3,3]=p['cf'][:3]
        X=np.eye(4); X[:3,0]=r; X[:3,1]=[0,1,0]; X[:3,2]=n; X[:3,3]=np.array(n)*(s[ax]/2+.03); Q=np.eye(4); Q[:3,3]=-mid
        o.matrix_world=BB@Matrix((M@W@X@np.diag([k,k,1,1])@Q).tolist()); nw+=1

    return nw
