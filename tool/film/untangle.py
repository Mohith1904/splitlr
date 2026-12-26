# untangle.py w h spp outdir times|A-B : six friends owe each other eleven times. It comes down to one, and the last two hop on a coin that is cut into the logo.
# times: 0.5,1.2 (seconds, single pictures)   A-B: a run of frames at FPS, blurred the way a camera sees them. STEP/PART pick every nth frame.
import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__)))
from base import *
import folk,os,time
import numpy as np
from mathutils import Quaternion
w,h,spp,OUT=int(sys.argv[1]),int(sys.argv[2]),int(sys.argv[3]),sys.argv[4]; os.makedirs(OUT,exist_ok=True); FPS=int(os.environ.get('FPS','60')); TALL=h>w
s=start(w,h,spp,'AgX - Medium High Contrast'); bgw=s.world.node_tree.nodes['Background']; bgw.inputs[0].default_value=(.34,.27,.22,1); bgw.inputs[1].default_value=.26
s.cycles.max_bounces=int(os.environ.get('BOUNCES','4')); s.cycles.diffuse_bounces=2; s.cycles.glossy_bounces=2; s.cycles.transmission_bounces=0; s.cycles.caustics_reflective=s.cycles.caustics_refractive=False; s.cycles.denoising_quality=os.environ.get('DENOISE','BALANCED'); s.cycles.denoising_prefilter='FAST'; s.cycles.sampling_pattern=os.environ.get('PATTERN','BLUE_NOISE')
s.cycles.use_adaptive_sampling=True; s.cycles.adaptive_threshold=float(os.environ.get('NOISE','.04')); s.render.use_persistent_data=True; s.render.image_settings.color_mode='RGB'; s.render.dither_intensity=1; bpy.context.preferences.edit.keyframe_new_interpolation_type='LINEAR'
if os.environ.get('THREADS'): s.render.threads_mode='FIXED'; s.render.threads=int(os.environ['THREADS'])
LEAN=math.radians(24); U=Vector((math.sin(LEAN),math.cos(LEAN),0)); N=Vector((math.cos(LEAN),-math.sin(LEAN),0)); R=1.32; T=.34; GAP=6/33.5*R; SL=14/33.5*R
clamp=lambda v:max(0,min(1,v)); inv=lambda a,b,v:clamp((v-a)/(b-a)); io=lambda t:4*t**3 if t<.5 else 1-(-2*t+2)**3/2; sm=lambda t:t*t*(3-2*t); mix=lambda a,b,t:a+(b-a)*t; out=lambda t:1-(1-t)**3
back=lambda k:(lambda t:1+(k+1)*(t-1)**3+k*(t-1)**2)
def spring(t,f=12.5,d=7.5): return 0 if t<=0 else 1-math.exp(-d*t)*math.cos(f*t)
# ---- when everything happens, in seconds
DROP,DROPS=-.09,.048          # the friends land one after another
BORN,BORNS,GROW=.32,.058,.27 # a payment is thrown, its thread behind it
PULL=(1.14,1.36); GONE,GONES,LEAVE=1.36,.055,.20
SNAP=(1.90,2.04); PAID=(2.14,2.36); COUNT_OFF=2.24
T0=1.56                     # the coin rolls in
HOP,HOPS,FLY=2.55,.085,.42; CUT=3.10; RISE=(2.80,3.90); OFF=3.66
END=4.16; ZOOM=1.25   # how much larger the logo is than in the first films
# ---- the room and its things, the same as in Home's picture
bg,nt,b=mat('brown',(.118,.088,.064),.9); backdrop(bg,front=-30,back=17,r=7,top=30,half=45)
stone,_,_=pbr('boucle','curly_teddy_natural',2.1,tint=(1.0,.94,.86),bump=.55,dist=.018,gain=1.7,sat=.6)
def soften(o):
    bv=o.modifiers.new('b','BEVEL'); bv.width=.035; bv.segments=5; bv.limit_method='ANGLE'; bv.angle_limit=math.radians(38); o.data.shade_smooth(); o.data.set_sharp_from_angle(angle=math.radians(50)); return o
def half(sign):
    n=120; pts=[]; g=GAP/2; d=math.asin(g/R); a0=math.atan2(U.y,U.x)
    for i in range(n+1): a=a0+(d+(math.pi-2*d)*i/n)*(1 if sign<0 else -1); pts.append(Vector((math.cos(a),math.sin(a),0))*R)
    if sign>0: pts.reverse()
    k=len(pts); v=[(q.x,q.y,0) for q in pts]+[(q.x,q.y,T) for q in pts]; return soften(mesh('half',v,[tuple(range(k-1,-1,-1)),tuple(range(k,2*k))]+[(i,(i+1)%k,k+(i+1)%k,k+i) for i in range(k)],stone))
def whole():
    n=240; v=[(math.cos(2*math.pi*i/n)*R,math.sin(2*math.pi*i/n)*R,z) for z in (0,T) for i in range(n)]; kids=[soften(mesh('whole',v,[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]+[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)],stone))]
    bpy.ops.mesh.primitive_torus_add(major_radius=R*.84,minor_radius=.030,major_segments=200,minor_segments=14,location=(0,0,T)); t=bpy.context.object; t.data.materials.append(stone); t.data.shade_smooth(); kids.append(t)
    q=letters('\u20b9',WIDE,1.62,.03,stone); q.location=(0,-.02,T); kids.append(q); e=bpy.data.objects.new('whole',None); link(e); e.rotation_mode='QUATERNION'
    for k in kids: k.parent=e
    return e,kids
HERE=os.path.dirname(os.path.abspath(__file__)); WIDE=bpy.data.fonts.load(HERE+'/ArchivoWide-SemiBold.ttf'); BOLD=bpy.data.fonts.load(HERE+'/../../assets/fonts/Archivo-SemiBold.ttf')
def letters(txt,font,size,deep,m,align='CENTER',ay='CENTER'):
    c=bpy.data.curves.new('t','FONT'); c.body=txt; c.font=font; c.size=size; c.extrude=deep; c.bevel_depth=.012*size/1.62 if size>1 else .004; c.bevel_resolution=3 if size>1 else 2; c.align_x=align; c.align_y=ay; q=link(bpy.data.objects.new('t',c)); q.data.materials.append(m); return q
WH,WK=whole(); HV=[half(-1),half(1)]
# ---- the friends. The last two face each other from the sides, so the middle stays open to the camera
WHO=[('Kabir',180),('Ravi',122),('Priya',58),('Meena',0),('Arjun',-61),('Dev',-119)]; SC=.52; RR=1.72
who=[]
for n,a in WHO:
    r=folk.person(n); r.name=n
    for o in list(r.children):
        if o.type=='MESH' and o.modifiers: bake(o)
    r.scale=(SC,)*3; who.append(r)
RING=[Vector((math.cos(math.radians(a))*RR,math.sin(math.radians(a))*RR*(1.02 if TALL else .86),0)) for _,a in WHO]
TURN=[math.radians(v) for v in (30,20,-20,-30,-26,26)]
area((-5.6,-5.2,9.5),(0,0,.2),3.6,1380,(1,.93,.84)); area((6.4,-3.4,4.0),(0,0,.3),4.0,90,(1,.84,.70)); area((3.4,7.0,7.0),(0,0,.3),3.4,420,(1,.90,.78)); area((0,8,12),(0,13,3),8,520,(1,.86,.72))
for m in bpy.data.materials:
    q=m.node_tree and m.node_tree.nodes.get('Principled BSDF')
    if q: q.inputs['Subsurface Weight'].default_value=0
# ---- eleven payments
PAIRS=[(0,3),(1,4),(2,5),(0,2),(1,3),(4,0),(5,3),(1,5),(2,4),(0,1),(3,4)]; ORDER=[0,7,9,4,1,6,2,5,10,8,3]  # the order they go in, so the friend behind the coin's way is free first
rnd=lambda i:(math.sin(i*127.1+11.7)*43758.5453)%1
HZ=.47; gone=lambda i:GONE+(ORDER.index(i)-1)*GONES if i else 99
FREE=[max([gone(i)+LEAVE*.8 for i,p in enumerate(PAIRS) if i and n in p]) for n in range(6)]
wool=[]
for j,hx in enumerate(('#F4EADC','#C9AE93','#E2693F','#5FA97C')):
    m,nt_,b_=mat('wool%d'%j,folk.srgb(hx),.92); b_.inputs['Sheen Weight'].default_value=.35; b_.inputs['Sheen Roughness'].default_value=.6; wool.append(m)
NSEG,NSIDE,TR=110,8,.0185
def path(i,t):
    "the middle of thread i at time t, only the part that can be seen"
    a,b_=PAIRS[i]; A,B=ground(a,t),ground(b_,t); born=BORN+i*BORNS; g=io(inv(born,born+GROW,t)); pull=io(inv(*PULL,t)); k=inv(gone(i),gone(i)+LEAVE,t)**2 if i else sm(inv(*PAID,t))
    mess=mix(1,.90,pull)*(1-.62*k) if i else mix(1,.90,pull)*(1-back(2.4)(inv(*SNAP,t)))
    u=np.linspace(k,max(k+1e-3,g),NSEG+1); sn=np.sin(np.pi*u); a1,a2,a3=rnd(i)*math.tau,rnd(i+40)*math.tau,rnd(i+60)*math.tau; q=.5+rnd(i+80); d=1 if rnd(i+7)>.5 else -1; r=mess*(.36+.34*q)*sn; th=a1+d*u*math.tau*(1.05+.5*q)
    x=(A.x+(B.x-A.x)*u)*(1-.55*mess*sn)+np.cos(th)*r+math.cos(a2)*.15*mess*sn; y=(A.y+(B.y-A.y)*u)*(1-.55*mess*sn)+np.sin(th)*r*.92+math.sin(a2)*.15*mess*sn+np.sin(u*9+t*30+i)*.012*sn
    z=HZ+mess*sn*(.34*np.sin(u*math.tau*(.8+.6*rnd(i+90))+a3)+.20)+np.sin(u*14-t*40)*.010*sn; z=np.maximum(z,.05); return np.stack([x,y,z],1)
def tubeverts(p):
    d=np.gradient(p,axis=0); d/=np.maximum(np.linalg.norm(d,axis=1,keepdims=True),1e-6); up=np.array((0.,0.,1.)); e1=np.cross(d,up); ln=np.linalg.norm(e1,axis=1,keepdims=True); e1=np.where(ln>1e-3,e1/np.maximum(ln,1e-6),np.array((1.,0,0))); e2=np.cross(e1,d); a=np.arange(NSIDE)/NSIDE*math.tau
    return (p[:,None,:]+TR*(np.cos(a)[None,:,None]*e1[:,None,:]+np.sin(a)[None,:,None]*e2[:,None,:])).reshape(-1,3)
FACES=[(i*NSIDE+j,i*NSIDE+(j+1)%NSIDE,(i+1)*NSIDE+(j+1)%NSIDE,(i+1)*NSIDE+j) for i in range(NSEG) for j in range(NSIDE)]
CORD=[]
for i in range(len(PAIRS)): o=mesh('thread%d'%i,[(0,0,-9)]*((NSEG+1)*NSIDE),FACES,wool[0 if i==0 else (1,2,3,0)[i%4]],True); CORD.append(o)
brass=mat('money',(.86,.60,.27),.28,1)[0]; BEAD=[]
for i in range(len(PAIRS)): bpy.ops.mesh.primitive_cylinder_add(vertices=48,radius=.078,depth=.030); o=bpy.context.object; o.data.materials.append(brass); bv=o.modifiers.new('b','BEVEL'); bv.width=.006; bv.segments=2; o.data.shade_smooth(); o.data.set_sharp_from_angle(angle=math.radians(40)); BEAD.append(o)
alive=lambda i,t:BORN+i*BORNS<t<(gone(i)+LEAVE if i else PAID[1])
# ---- how many payments, lying on the floor in front
chalk=mat('chalk',folk.srgb('#F6EFE6'),.8)[0]; TY,TY1=(-2.50,-1.42) if not TALL else (-2.95,-1.62); BIG=1.28 if TALL else 1; NUM={n:letters(str(n),WIDE,(.62 if n>1 else .70)*BIG,.02,chalk,'RIGHT','BOTTOM_BASELINE') for n in range(1,12)}; WORD={k:letters(k,BOLD,(.42 if k=='payments' else .48)*BIG,.016,chalk,'LEFT','BOTTOM_BASELINE') for k in ('payment','payments')}
for n,o in NUM.items(): o.location=(-.50-.05*(BIG>1),TY,0) if n>1 else (-.86-.14*(BIG>1),TY1,0)
for k,o in WORD.items(): o.location=(-.34,TY,0) if k=='payments' else (-.68-.08*(BIG>1),TY1,0)
def count(t):
    up=sum(t>BORN+i*BORNS+GROW*.5 for i in range(11)); down=sum(t>gone(i)+.05 for i in range(1,11)); return up-down
# ---- the blade: a line of light that runs along the cut
gm=glow('glow',(1,.93,.82),34); bpy.ops.mesh.primitive_cube_add(size=1); BL=bpy.context.object; BL.data.materials.append(gm); BL.rotation_euler=(0,0,-LEAN)
cam=camera((.95,-8.6,4.3),(0,0,.3),33.5); C=cam.data
def ground(n,t):
    pull=io(inv(*PULL,t)); return RING[n]*(1-.05*pull)
def leanof(n,t):
    "how far a friend tips towards the middle: pulled by the threads, knocked by each one that lands or lets go"
    v=math.radians(5)*io(inv(*PULL,t))*(1-inv(FREE[n]-.05,FREE[n]+.05,t))*(1-inv(PAID[1]-.1,PAID[1],t))
    for i,p in enumerate(PAIRS):
        if n not in p: continue
        for te,am in ((BORN+i*BORNS+(GROW*.8 if n==p[1] else 0),3.2),(gone(i)+(LEAVE*.7 if n==p[1] else 0),-3.0)):
            d=t-te
            if 0<d<.6: v+=math.radians(am)*math.exp(-9*d)*math.sin(26*d)
    return v
def pose(t):
    for i,o in enumerate(BEAD): # money on its way: thrown at first, and once more when the last payment is made
        born=BORN+i*BORNS; on=born<t<born+GROW or (i==0 and PAID[0]<t<PAID[1]); o.hide_render=not on
        # hidden, it waits where it will show next, so it never seems to come from somewhere else
        if i==0 and t>(born+GROW+PAID[0])/2: tt=min(max(t,PAID[0]+1e-4),PAID[1]-1e-4); q=path(i,tt)[0]
        else: tt=min(max(t,born+1e-4),born+GROW); q=path(i,tt)[-1]
        o.location=q; o.rotation_euler=(t*31+i,t*17+i*2,0)
    c=count(t); c=0 if c==1 and t<1.2 else c; sink=inv(COUNT_OFF,COUNT_OFF+.14,t)**2  # going up it starts with two, one is what it ends with
    for n,o in NUM.items(): o.hide_render=n!=c or sink>=1; o.location.z=-.09*sink
    for k,o in WORD.items(): o.hide_render=c<1 or (k=='payment')!=(c==1) or sink>=1; o.location.z=-.09*sink
    # the coin rolls in on its edge, tips towards us and settles, sign down
    q=t-T0; roll=inv(0,.66,q); fall=inv(.58,.98,q); x=mix(-8.6,0,1-(1-roll)**1.75); lean=fall**2.3
    if q>.98: lean=1-math.exp(-(q-.98)*10)*abs(math.sin((q-.98)*22))*.075
    a=math.pi/2+lean*math.pi/2; spin=Quaternion((0,0,1),-(x/R)); WH.rotation_quaternion=Quaternion((1,0,0),a)@spin; WH.location=(x,R-math.sin(a-math.pi/2)*R,math.cos(a-math.pi/2)*R+max(0,math.sin(a-math.pi/2))*T)
    done=t>=CUT+.035; sl=spring((t-CUT-.04)/.60)
    for k in WK: k.hide_render=done or q<=0
    for o,k in zip(HV,(-1,1)): o.hide_render=not done; o.location=(U.x*SL*sl*-k,U.y*SL*sl*-k,0)
    hd,tl=out(inv(CUT-.12,CUT+.04,t)),io(inv(CUT-.04,CUT+.12,t)); on=hd-tl>.01; BL.hide_render=not on; ln=max(.001,(hd-tl)*4.4); mid=2.2-(hd+tl)/2*4.4; BL.scale=(.022,ln,.022 if not done else .10); BL.location=(U.x*mid,U.y*mid,T+.012)
    for n,o in enumerate(who):
        g=ground(n,t); dr=inv(DROP+n*DROPS if n<9 else 0,DROP+n*DROPS+.30,t); land=DROP+n*DROPS+.30; dirn=(g.normalized() if g.length else Vector((1,0,0))); L=leanof(n,t); sq=0; p=Vector(g); tilt=Vector((0,0,0)); d=t-land
        if dr<1: p.z=4.6*(1-dr**2)
        elif d<.5: sq=math.exp(-d*13)*math.sin(d*30)*.20
        tilt=Vector((-dirn.y,dirn.x,0))*L # tips towards the middle
        if n in (0,3):
            k=-1 if n==0 else 1; t0=HOP+(n==3)*HOPS; j=inv(t0,t0+FLY,t); seat=Vector((N.x*k*.60,N.y*k*.60,T)); crouch=inv(t0-.13,t0-.03,t)*(1-inv(t0-.03,t0+.03,t))
            sq+=.16*crouch
            if j>0: p=Vector(g).lerp(seat,j); p.z=T*j+1.55*4*j*(1-j); sq-=.10*math.sin(math.pi*min(1,j*2)) if j<.5 else 0; tilt=Vector((0,math.radians(-k*16)*math.sin(math.pi*j),0))
            d=t-(t0+FLY)
            if d>0:
                ride=U*(SL*sl*-k); e=seat+ride; sq=math.exp(-d*13)*math.sin(d*30)*.20; off=inv(OFF+(n==3)*.05,OFF+(n==3)*.05+.42,t); vel=(spring((t+.02-CUT-.04)/.60)-spring((t-.02-CUT-.04)/.60))/.04; p=e; tilt=Vector((math.radians(max(-17,min(17,vel*1.5*k))),0,0))
                if off>0: b_=e+Vector((k*(9 if TALL else 14.5),1.6*k,0)); p=e.lerp(b_,off**1.55); p.z=T+2.0*4*off*(1-off)*.5; tilt=Vector((0,math.radians(off*k*34),0))
        else:
            off=inv(FREE[n],FREE[n]+.46,t)
            if off>0: side=-1 if g.x<0 else 1; e=Vector(g); b_=e+Vector((side*8.2,1.6 if g.y>0 else -.9,0)); p=e.lerp(b_,off**1.45); p.z=1.5*4*off*(1-off)*.55; tilt=Vector((0,math.radians(side*30*off),0))
        away=(n in (0,3) and t>=OFF+(n==3)*.05+.42) or (n not in (0,3) and t>=FREE[n]+.46)
        for ch in o.children: ch.hide_render=away
        if n==3 and 0<t-PAID[1]<.5 and t<HOP: sq+=math.exp(-(t-PAID[1])*13)*math.sin((t-PAID[1])*30)*.16
        o.location=p; o.scale=(SC*(1+sq*.5),SC*(1+sq*.5),SC*(1-sq)); f=TURN[n]*(1-(inv(HOP,HOP+FLY,t) if n in(0,3) else 0)); o.rotation_euler=(Matrix.Rotation(tilt.length,3,tilt.normalized()) @ Matrix.Rotation(f if tilt.length else f,3,'Z')).to_euler() if tilt.length>1e-6 else (0,0,f)
    # one move of the camera: around the ring, down to the coin, then up until it looks straight down
    e1=sm(inv(1.30,2.50,t)); c=io(inv(*RISE,t)); drift=inv(0,2.5,t)
    if TALL: el0,d0,z0,lens=math.radians(47),9.6,.05,56; el1,d1,z1=math.radians(33),9.0,.80
    else: el0,d0,z0,lens=math.radians(38),7.75,.02,33.5; el1,d1,z1=math.radians(25),7.4,.72
    el=mix(mix(el0,el1,e1),math.radians(89.99),c); az=mix(mix(math.radians(-7),math.radians(6),sm(drift)),0,c); dist=mix(mix(d0-.25*drift,d1,e1),17.2,c); tgt=Vector((0,mix(mix(-.52,0,e1),0,c),mix(mix(z0,z1,e1),T,c)))
    eye=tgt+Vector((math.sin(az)*math.cos(el),-math.cos(az)*math.cos(el),math.sin(el)))*dist; cam.location=eye; fw=(tgt-eye).normalized(); right=Vector((math.cos(az),math.sin(az),0)); u=right.cross(fw).normalized(); cam.rotation_mode='QUATERNION'; cam.rotation_quaternion=Matrix((right,u,-fw)).transposed().to_quaternion()
    side=860/90.45*R/ZOOM; wide=side*(w/h) if not TALL else side; C.lens=mix(lens,C.sensor_width*17.2/wide,c)
C.sensor_fit='HORIZONTAL'
def cords(t):
    for i,o in enumerate(CORD):
        on=alive(i,t); o.hide_render=not on
        if on: o.data.vertices.foreach_set('co',tubeverts(path(i,t)).ravel()); o.data.update()
arg=sys.argv[5]
if '-' in arg:
    A,B=[int(v) for v in arg.split('-')]; step,part=int(os.environ.get('STEP','1')),int(os.environ.get('PART','0')); every=int(os.environ.get('EVERY','1'))
    s.render.use_motion_blur=True; s.render.motion_blur_shutter=.5
    # the threads bend from frame to frame, so each of them carries its shape for every one
    for i,o in enumerate(CORD):
        fr=[f for f in range(max(0,A-1),B+2) if alive(i,f/FPS)]
        if not fr: o.hide_render=True; continue
        fr=[fr[0]-1]+fr+[fr[-1]+1]; o.shape_key_add(name='0',from_mix=False)
        for f in fr: kb=o.shape_key_add(name=str(f),from_mix=False); kb.interpolation='KEY_LINEAR'; kb.data.foreach_set('co',tubeverts(path(i,min(max(f/FPS,BORN+i*BORNS+1e-4),(gone(i)+LEAVE if i else PAID[1])-1e-4))).ravel())
        sk=o.data.shape_keys; sk.use_relative=False; kf={int(b_.name):b_.frame for b_ in list(sk.key_blocks)[1:]}
        for f in fr: sk.eval_time=kf[f]; sk.keyframe_insert('eval_time',frame=f+10)
        for f in range(A-1,B+2): o.hide_render=not alive(i,f/FPS); o.keyframe_insert('hide_render',frame=f+10)
    mv=[WH,cam,BL,*HV,*who,*BEAD]; tx=[*NUM.values(),*WORD.values()]; was={}
    for f in range(A-1,B+2):
        pose(max(0,f)/FPS); k=f+10
        for o in (WH,cam): # the same turn can be written in two ways, stay with the one before
            q=o.rotation_quaternion.copy()
            if o.name in was and was[o.name].dot(q)<0: q.negate(); o.rotation_quaternion=q
            was[o.name]=q
        for o in mv: o.keyframe_insert('location',frame=k); o.keyframe_insert('rotation_quaternion' if o.rotation_mode=='QUATERNION' else 'rotation_euler',frame=k); o.keyframe_insert('scale',frame=k)
        for o in tx: o.keyframe_insert('location',frame=k)
        C.keyframe_insert('lens',frame=k)
        for o in WK+HV+[BL]+BEAD+tx+[ch for q in who for ch in q.children]: o.keyframe_insert('hide_render',frame=k)
    todo=[f for f in range(A,B+1) if f%every==0]; todo=[f for j,f in enumerate(todo) if j%step==part]
    for f in sorted(todo,key=lambda f:((f//every)%4,f)):
        fn=f'{OUT}/{f:03d}.png'
        if os.path.exists(fn): continue
        s.frame_set(f+10); s.render.filepath=fn; t0=time.time(); bpy.ops.render.render(write_still=True); print('drew',f,round(time.time()-t0,1),'s',flush=True)
    sys.exit()
for t in [float(v) for v in arg.split(',')]:
    pose(t); cords(t); bpy.context.view_layer.update(); s.render.filepath=f'{OUT}/{int(round(t*1000)):05d}.png'; t0=time.time(); bpy.ops.render.render(write_still=True); print('drew',t,round(time.time()-t0,1),'s',flush=True)
