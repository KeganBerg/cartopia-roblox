# The loading screen's street (street-day.webp): Main Street with the player's car spot, drawn
# from the web game's own building and car models by scene/ (put scene.tsx, scene.html and
# shoot.mjs in the web repo at scripts/promo/, run `npx vite --port 5173` there).
#   python3 street.py bg -50 7.5 13 10 51   -> d-bg.json (no car), street.py car ... -> d-car.json
#   node scripts/promo/shoot.mjs d-bg.json street.png 2560 1440   (then save as webp, quality 92)
# The car spot (STREET_CAR in ../build.mjs) is measured by diffing the car render against the bg
# one. The camera looks at the car from 24 degrees up, like the cars' hero renders (yaw -140 in
# the web's scripts/splash/shoot.mjs = rotation -50 here), so any car's render fits the spot.
import json,math,random,sys
# Street laid along local -z, then turned by YAW so the hero car (rotation YAW) drives down it.
YAW=float(sys.argv[2]) if len(sys.argv)>2 else -50
withcar=sys.argv[1]=='car'
th=math.radians(YAW)
def R(p):
    x,y,z=p; c,s=math.cos(th),math.sin(th)
    return [x*c+z*s, y, -x*s+z*c]
it=[]
def add(d):
    d=dict(d); d['p']=R(d['p']); r=list(d.get('r',[0,0,0])); r[1]=r[1]+YAW; d['r']=r; it.append(d)
B=lambda p,s,c,**k: add(dict(t='box',p=p,size=s,color=c,**k))
B([0,-0.06,-40],[120,0.1,200],'#e9eef5')
B([0,-0.01,-40],[7,0.04,200],'#4a4f5c',rough=0.95)
for sx in (-1,1):
    B([sx*4.3,0.06,-40],[1.6,0.16,200],'#c9ced8')
    B([sx*3.52,0.07,-40],[0.06,0.18,200],'#9aa1ad')
for z in range(-120,40,3): B([0,0.01,z],[0.14,0.03,1.4],'#ffd21f')
L=['diner','pizza','coffee','arcade','cinema','bowling','club','offices','market','motel']
Rr=['icecream','tacos','donut','market','firehouse','motel','hospital','glasstower','cinema','diner']
for i in range(16):
    z=26-i*5.2
    add(dict(t='bld',id=L[i%len(L)],level=6,p=[-7.0,0,z],r=[0,90,0],s=1.6))
    if z< -24: add(dict(t='bld',id=Rr[i%len(Rr)],level=6,p=[7.2,0,z],r=[0,-90,0],s=1.6))
for z in range(28,-60,-6):
    for sx in (-1,1):
        if sx<0 or z<-20: add(dict(t='bld',id='lamp',p=[sx*4.7,0.1,z],s=1.2))
for i,b in enumerate(['glasstower','offices','hq','glasstower','hospital','offices','hq','glasstower']):
    add(dict(t='bld',id=b,level=8,p=[-14+i*4,0,-62-(i%2)*5],s=2.4))
random.seed(7)
for k in range(22):
    x=random.uniform(5.8,11); z=random.uniform(-40,-4)
    add(dict(t='bld',id=random.choice(['pine','pine','pine','tree']),p=[x,0,z],s=random.uniform(1.3,1.9)))
for (x,z,b) in [(5.0,-3,'bench'),(5.0,6,'busstop'),(5.0,-12,'flowers'),(5.0,12,'hotdog'),(6.4,-8,'flowers')]:
    add(dict(t='bld',id=b,p=[x,0.1,z],r=[0,-90,0],s=1.4))
if withcar:
    add(dict(t='car',model='hotshot',color='#ffffff',p=[1.0,0,0],r=[0,0,0],s=1.5))
# traffic further up the street
add(dict(t='car',model='hyper',color='#ffb300',p=[1.7,0,-14],r=[0,0,0],s=1.5))
add(dict(t='car',model='gtr',color='#2979ff',p=[-1.7,0,-24],r=[0,180,0],s=1.5))
add(dict(t='car',model='charger',color='#43a047',p=[-1.7,0,-6],r=[0,180,0],s=1.5))
P=math.radians(24); D=float(sys.argv[3]); AIM=math.radians(float(sys.argv[4])); YW=math.radians(float(sys.argv[5])); FOV=float(sys.argv[6])
CAR=R([1.0,0,0]); cy=0.7
cp=[CAR[0], cy+math.sin(P)*D, CAR[2]+math.cos(P)*D]
d=[math.sin(YW), -math.tan(AIM), -math.cos(YW)]
cam=dict(p=cp,at=[cp[0]+d[0]*10,cp[1]+d[1]*10,cp[2]+d[2]*10],fov=FOV)
json.dump(dict(cam=cam,items=it),open('d-'+sys.argv[1]+'.json','w'))
