# The melting car's movement: a soft shell the size of a car, going soft from the bottom up, sags into the lava.
# Blender's cloth does the physics; Smoothed, and kept as a coarse uneven grid: steel folds
# in straight runs between stiff points. Run from the repo's root: python3 tools/anim/melt.py (pip install bpy==5.3.1);
# it writes src/shared/MeltMoves.luau, which shared/CarMelt puts on any car.
import bpy, numpy as np, sys, math
bpy.ops.wm.read_factory_settings(use_empty=True)
import json
K={'mass':26,'air':300,'p':20,'ic':0.3,'cuts':13,'g':[1.0,1.8,-9.6]}
W,H,L=1.0,0.55,2.2  # half the car's width, height/2, half its length (in Blender: x across, y along, z up)
bpy.ops.mesh.primitive_cube_add(size=2)
o=bpy.context.object; o.scale=(W,L,H); o.location=(0,0,H); bpy.ops.object.transform_apply(location=True,scale=True)
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.mesh.subdivide(number_cuts=K.get('cuts',13)); bpy.ops.object.mode_set(mode='OBJECT')
me=o.data; rest=np.array([v.co[:] for v in me.vertices])
g=o.vertex_groups.new(name='hold')
for v in me.vertices:
    z=v.co.z/(2*H); g.add([v.index],min(1,0.15+0.85*z),'REPLACE')
c=o.modifiers.new('c','CLOTH'); s=c.settings
s.quality=8; s.mass=K['mass']; s.air_damping=K['air']
s.tension_stiffness=s.compression_stiffness=30; s.shear_stiffness=18; s.bending_stiffness=8
s.use_internal_springs=True; s.internal_spring_max_length=0; s.internal_tension_stiffness=8; s.internal_compression_stiffness=8
s.use_pressure=True; s.uniform_pressure_force=2.2
E=K.get('e',1)
for a,vals in {'uniform_pressure_force':[(1,K['p']),(int(40*E),K['p']*.55),(int(85*E),K['p']*.18),(100,K['p']*.06)],'tension_stiffness':[(1,30),(int(40*E),8),(int(80*E),2)],'compression_stiffness':[(1,30),(int(40*E),5),(int(80*E),.6)],'shear_stiffness':[(1,18),(int(40*E),3),(int(80*E),.4)],'bending_stiffness':[(1,10),(int(40*E),3),(100,.8)],'internal_compression_stiffness':[(1,14),(int(30*E),3),(int(65*E),K['ic']),(100,K['ic']*.3)],'internal_tension_stiffness':[(1,14),(int(30*E),3),(int(65*E),.4)]}.items():
    for f,v in vals:
        setattr(s,a,v); s.keyframe_insert(a,frame=f)
c.collision_settings.distance_min=0.01; c.collision_settings.use_self_collision=False
bpy.ops.mesh.primitive_plane_add(size=30,location=(0,0,-0.02)); p=bpy.context.object
p.modifiers.new('k','COLLISION'); p.collision.cloth_friction=35; p.collision.damping=1
sc=bpy.context.scene; sc.gravity=K.get('g',[0,0,-9.81]); sc.render.fps=30; sc.frame_end=100; c.point_cache.frame_end=100
out=[]
for f in range(1,101):
    sc.frame_set(f); d=o.evaluated_get(bpy.context.evaluated_depsgraph_get()); m=d.to_mesh()
    out.append(np.array([v.co[:] for v in m.vertices],dtype=np.float32)); d.to_mesh_clear()
out=np.array(out); faces=np.array([list(q.vertices) for q in me.polygons])
pos=out.astype(float)
nb=[set() for _ in rest]
for f in faces:
    for a,b in zip(f,np.roll(f,1)): nb[a].add(b); nb[b].add(a)
ii=np.concatenate([[i]*len(n) for i,n in enumerate(nb)]).astype(int); jj=np.concatenate([list(n) for n in nb]).astype(int); deg=np.array([len(n) for n in nb])[None,:,None]
D=pos-rest
for _ in range(7):
    S=np.zeros_like(D); np.add.at(S.transpose(1,0,2),ii,D.transpose(1,0,2)[jj]); D=.4*D+.6*S/deg
k=np.array([1,2,3,2,1.]);k/=k.sum(); Dp=np.concatenate([D[:1]]*2+[D]+[D[-1:]]*2); D=sum(k[a]*Dp[a:a+len(D)] for a in range(5))
rng=np.random.default_rng(4); ax=[np.array([-1,-.42,.38,1])*W,np.array([-1,-.72,-.47,-.2,.12,.3,.52,.78,1])*L,np.array([0,.33,.6,1])*2*H]
nodes=np.stack(np.meshgrid(*ax,indexing='ij'),-1); sh=nodes.shape[:3]; nn=nodes.reshape(-1,3)
E=((nn[:,None]-rest[None])**2).sum(2); i=np.argpartition(E,14,1)[:,:14]; w=1/(np.take_along_axis(E,i,1)+.02)**1.5; w/=w.sum(1,keepdims=True)
F=len(pos); N=np.einsum('fvkc,vk->fvc',D[:,i],w)
late=np.clip(np.linspace(0,1,F)*2.4-.5,0,1)[:,None,None]; N+=late*rng.normal(0,1,(1,)+nn.shape)*np.array([.05,.06,.07])
N=N.reshape((F,)+sh+(3,))

# for the game: how far each point of the grid has moved, in halves of the car's width and length and wholes of its height
G=N/np.array([W,L,2*H]); K=24; f=np.linspace(0,F-1,K); G=np.stack([G[int(x)]*(1-x%1)+G[min(F-1,int(x)+1)]*(x%1) for x in f])
q=np.clip(np.round(G*1000),-2300,2300).astype(int)+4000; print("range",G.min((0,1,2,3)),G.max((0,1,2,3)))
A=[chr(c) for c in range(35,127) if chr(c)!=chr(92)]; B=len(A)
t=''.join(A[v//B]+A[v%B] for v in q.ravel())
open('src/shared/MeltMoves.luau','w').write("--!strict\n-- How a car sags as it melts, worked out by Blender's cloth (tools/anim/melt.py bakes this: don't edit it).\n-- "+f"{K} moments of a {sh[0]} x {sh[1]} x {sh[2]} grid over the car (across, along, up), three numbers each.\n"+"return { frames = %d, across = { %s }, along = { %s }, up = { %s }, moves = [==[%s]==] }\n"%(K,', '.join('%g'%(v/W) for v in ax[0]),', '.join('%g'%(v/L) for v in ax[1]),', '.join('%g'%(v/(2*H)) for v in ax[2]),t))

