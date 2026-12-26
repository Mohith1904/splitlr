# toys.py <spp> <outdir> name,name,... : the toy world of the signed-out page. Every picture is cut out, to the same scale, and says where its feet are.
import sys; sys.path.insert(0,'/tmp/claude-0/s/858591409438/scratchpad/art')
from base import *
import folk,os,time,json
import numpy as np
from folk import wood,paint,stripes,fuzzy,solid,lathe,ell,cap,uni,cut,both,tor,srgb,person,MAPLE,OAK,CHERRY,WALNUT,BIRCH
PPU=float(os.environ.get('PPU','150')); EL=math.radians(9); spp=int(sys.argv[1]); OUT=sys.argv[2]; os.makedirs(OUT,exist_ok=True)
RUST,YEL,TEAL,CREAM,INK,OLIVE,PINK,SAND='#B4502F','#E3A83B','#2F5D5A','#EFE6D8','#1F1B19','#7E8748','#D59483','#D9C2A0'
FIVE=['Kabir','Meena','Ravi','Priya','Dev']
def new():
    folk._m.clear(); s=start(100,100,spp,'AgX - Medium High Contrast'); s.render.film_transparent=True; s.render.image_settings.color_mode='RGBA'; s.cycles.max_bounces=5; s.cycles.diffuse_bounces=3; s.cycles.caustics_reflective=s.cycles.caustics_refractive=False; s.cycles.use_adaptive_sampling=True; s.cycles.adaptive_threshold=.03; s.cycles.sampling_pattern='BLUE_NOISE'
    b=s.world.node_tree.nodes['Background']; b.inputs[0].default_value=(.46,.41,.37,1); b.inputs[1].default_value=.42
    area((-5.2,-6.4,8.4),(0,0,1.2),3.0,1150,(1,.94,.86)); area((7.0,-5.0,3.6),(0,0,1.2),4.5,230,(1,.90,.80)); r=area((3.2,5.6,6.4),(0,0,1.6),2.4,420,(1,.93,.84)); r.data.use_shadow=False
    return s
def floor():
    bpy.ops.mesh.primitive_plane_add(size=60); p=bpy.context.object; p.is_shadow_catcher=True; return p
META={}
def shoot(name,x0,x1,z0,z1,catch=True,el=EL):
    "x0..x1 and z0..z1 in units around the feet at 0,0,0"
    s=bpy.context.scene
    if catch: floor()
    w,h=x1-x0,(z1-z0); s.render.resolution_x,s.render.resolution_y=round(w*PPU),round(h*PPU); c=bpy.data.cameras.new('c'); c.type='ORTHO'; c.ortho_scale=max(w,h); o=link(bpy.data.objects.new('c',c)); s.camera=o
    right=Vector((1,0,0)); fw=Vector((0,math.cos(el),-math.sin(el))); up=right.cross(fw); mid=right*((x0+x1)/2)+up*((z0+z1)/2); o.location=mid-fw*40; o.rotation_mode='QUATERNION'; o.rotation_quaternion=Matrix((right,up,-fw)).transposed().to_quaternion(); c.clip_end=200
    t=time.time(); s.render.filepath=f'{OUT}/{name}.png'; bpy.ops.render.render(write_still=True); META[name]=[s.render.resolution_x,s.render.resolution_y,round(-x0*PPU,1),round(z1*PPU,1)]; json.dump(META[name],open(f'{OUT}/{name}.json','w')); print('drew',name,META[name],round(time.time()-t,1),'s',flush=True)
def turned(deg,name='all'):
    root=bpy.data.objects.new(name,None); link(root)
    for o in list(bpy.data.objects):
        if o!=root and o.parent is None and o.type in('MESH','CURVE','EMPTY','FONT'): o.parent=root
    root.rotation_euler=(0,0,math.radians(deg)); return root
def cyl(loc,r,d,m,rot=(0,0,0),bev=.03,seg=64):
    bpy.ops.mesh.primitive_cylinder_add(vertices=seg,radius=r,depth=d,location=loc,rotation=rot); o=bpy.context.object; o.data.materials.append(m)
    if bev: b=o.modifiers.new('b','BEVEL'); b.width=bev; b.segments=4; b.limit_method='ANGLE'; b.angle_limit=math.radians(40)
    o.data.shade_smooth(); o.data.set_sharp_from_angle(angle=math.radians(45)); return o
def rbox(x0,x1,y0,y1,z0,z1,m,bev=.12,seg=6):
    o=box(x0,x1,y0,y1,z0,z1,m,0); b=o.modifiers.new('b','BEVEL'); b.width=min(bev,(x1-x0)/2.01,(y1-y0)/2.01,(z1-z0)/2.01); b.segments=seg; o.data.shade_smooth(); return o
def plate(pts,y0,y1,m,bev=.06):
    "a flat board cut out along pts (x,z)"
    n=len(pts); v=[(x,y0,z) for x,z in pts]+[(x,y1,z) for x,z in pts]; o=mesh('board',v,[tuple(range(n)),tuple(range(2*n-1,n-1,-1))]+[(i,i+n,(i+1)%n+n,(i+1)%n) for i in range(n)],m); bpy.context.view_layer.objects.active=o; bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(o.data); bm.free()
    if bev: b=o.modifiers.new('b','BEVEL'); b.width=bev; b.segments=4; b.limit_method='ANGLE'; b.angle_limit=math.radians(50)
    o.data.shade_smooth(); o.data.set_sharp_from_angle(angle=math.radians(50)); return o
def put(n,x,y,z,turn=0,sc=1,lean=0):
    r=person(n); r.location=(x,y,z); r.scale=(sc,)*3; r.rotation_euler=(0,math.radians(lean),math.radians(turn)); return r
def wheels(xs,y,r,m,hub,w=.34):
    for x in xs:
        for s in (-1,1): cyl((x,s*y,r),r,w,m,(math.pi/2,0,0),.06); cyl((x,s*(y+w*.42),r),r*.42,w*.5,hub,(math.pi/2,0,0),.03)
def text(t,size,loc,m,deep=.02,rot=(math.pi/2,0,0),font='ArchivoWide-SemiBold.ttf'):
    f=bpy.data.fonts.load('/tmp/claude-0/s/858591409438/scratchpad/logo/fonts/'+font,check_existing=True); c=bpy.data.curves.new('t','FONT'); c.body=t; c.font=f; c.size=size; c.extrude=deep; c.bevel_depth=.004; c.align_x='CENTER'; c.align_y='CENTER'; q=link(bpy.data.objects.new('t',c)); q.location=loc; q.rotation_euler=rot; q.data.materials.append(m); return q
def leaf(L,W,m,bend,yaw,at,roll=0,n=14):
    "one palm leaf, arching over"
    v,f=[],[]
    for i in range(n+1):
        u=i/n; w=W*math.sin(math.pi*min(1,u*1.02))**.7*(1-.25*u); x=L*(u-.16*u*u*bend); z=L*(.30*u-.62*bend*u*u); v+=[(x,-w,z-.10*w),(x,0,z+.03),(x,w,z-.10*w)]
    for i in range(n): a=i*3; f+=[(a,a+1,a+4,a+3),(a+1,a+2,a+5,a+4)]
    o=mesh('leaf',v,f,m,True); sd=o.modifiers.new('s','SOLIDIFY'); sd.thickness=.05; o.rotation_euler=(roll,0,yaw); o.location=at; return o
# ---- what there is
def friend(n,turn): put(n,0,0,0,turn); shoot(f'{n}{turn:+d}' if turn else n,-.85,1.05,-.22,2.62)
def cab(full):
    y,k,h=paint(YEL,.38),paint(INK,.35),wood(OAK)
    rbox(-2.55,2.55,-1.02,1.02,.42,1.02,k,.22); rbox(-2.42,2.50,-.98,.98,.92,1.42,y,.20); rbox(1.30,2.62,-.94,.94,.80,1.30,y,.24)
    plate([(1.22,1.36),(1.52,1.36),(1.16,2.16),(.94,2.16)],-.90,-.80,k,.03); plate([(1.22,1.36),(1.52,1.36),(1.16,2.16),(.94,2.16)],.80,.90,k,.03); rbox(.90,1.20,-.90,.90,2.08,2.20,k,.05)
    wheels((-1.62,1.62),.92,.50,wood(WALNUT),wood(MAPLE)); br=mat('brass',(.86,.60,.27),.25,1)[0]
    for s in (-1,1): ball((2.60,s*.58,1.02),.15,br,24)
    rbox(2.44,2.66,-.80,.80,.52,.66,wood(MAPLE),.05); rbox(-2.62,-2.44,-.80,.80,.52,.66,wood(MAPLE),.05)
    for i in range(12): rbox(-2.30+i*.36,-2.12+i*.36,-1.035,-.99,1.06,1.20,k,.01); rbox(-2.12+i*.36,-1.94+i*.36,-1.035,-.99,1.20,1.34,k,.01)
    rbox(-2.36,-1.90,-.55,.55,1.42,1.76,y,.10); text('TAXI',.24,(-2.13,-.56,1.59),k)
    if full:
        for n,x,yy,z in (('Ravi',-1.45,.40,.92),('Priya',.32,.40,.92),('Dev',-.56,.44,.98),('Meena',-1.02,-.42,.72),('Kabir',.62,-.42,.72)): put(n,x,yy,z,28,.86)
    shoot('cab' if full else 'cab0',-3.1,3.3,-.35,3.35)
def plane(full):
    c,r,o_=paint(CREAM,.4),paint(RUST,.42),wood(OAK); Z=1.75
    f=lathe([(.0,-3.9),(.22,-3.86),(.50,-3.2),(.80,-2.0),(.98,-.6),(1.0,.8),(.92,1.9),(.74,2.55),(.42,2.95),(.0,3.05)]); b=solid('hull',f,(-1.1,-1.1,-3.95),(1.1,1.1,3.1),c,.03); b.rotation_euler=(0,math.pi/2,0); b.location=(0,0,Z)
    for x0,x1 in ((-2.95,-2.62),(2.02,2.30)): 
        g=solid('band',both(lambda p,f=f:f(p)-.012,lambda p,a=x0,q=x1:np.maximum(a-p[...,2],p[...,2]-q),.005),(-1.1,-1.1,x0-.05),(1.1,1.1,x1+.05),r,.025); g.rotation_euler=(0,math.pi/2,0); g.location=(0,0,Z)
    w=rbox(-.62,.72,-3.5,3.5,Z-.30,Z-.12,r,.09); plate([(-3.75,Z+.1),(-2.75,Z+.35),(-3.35,Z+1.75),(-3.95,Z+1.75)],-.09,.09,r,.05); rbox(-3.82,-3.12,-1.35,1.35,Z+.22,Z+.34,r,.06)
    cyl((3.10,0,Z),.20,.34,paint(INK,.4),(0,math.pi/2,0),.05)
    for a in (20,140,260): q=rbox(-.05,.05,-.13,.13,0,1.12,o_,.05); q.location=(3.14,0,Z); q.rotation_euler=(math.radians(a),0,0)
    for x in (-.3,.5): 
        for s in (-1,1): cyl((x if s<0 else x,s*.62,.30),.30,.20,wood(WALNUT),(math.pi/2,0,0),.05)
    for s in (-1,1): tube([(.1,s*.60,.35),(.1,s*.40,Z-.7)],.06,wood(MAPLE))
    if full:
        for i,n in enumerate(('Dev','Priya','Ravi','Meena','Kabir')): put(n,-2.02+i*.94,0,Z+.02-.10*abs(i-2)*.5,42,.80)
    turned(-20); shoot('plane' if full else 'plane0',-4.4,4.1,-1.2,4.6)
def boat(full):
    t,c,w=paint(TEAL,.42),paint(CREAM,.42),wood(MAPLE)
    def hull(grow,z0,z1):
        def f(p):
            x,y,z=p[...,0],p[...,1],p[...,2]; u=np.clip(np.abs(x)/(3.15+grow),0,1); half=(1.12+grow)*np.sqrt(np.clip(1-u**2.6,0,1))*np.clip((z+.35)/1.1,.25,1)**.45; sheer=.34*np.abs(x/3.0)**2.4+.16*np.clip(x/3,0,1)**3; return np.maximum(np.maximum((np.abs(y)-half)*.6,z0-z+.12*np.clip(u-.55,0,1)*-3),(z-z1-sheer)*.9)
        return f
    solid('hull',hull(0,.0,.78),(-3.3,-1.25,-.1),(3.3,1.25,1.5),t,.03); solid('rail',both(hull(.09,.0,.98),lambda p:-(p[...,2]-(.74+.34*np.abs(p[...,0]/3.0)**2.4+.16*np.clip(p[...,0]/3,0,1)**3)),.01),(-3.4,-1.35,.6),(3.4,1.35,1.6),c,.028)
    tube([(.02,.1,.7),(.02,.1,5.0)],.075,w); tube([(-1.55,.1,1.95),(.05,.1,2.02)],.05,w); pp=mat('paper',(.93,.91,.87),.85)[0]
    n=22; pts=[]
    for i in range(n+1): z=2.12+i/n*2.62; pts.append((-.06-.0*i,z))
    v=[];F=[]
    for i in range(n+1):
        u=i/n; z=2.10+u*2.66; L=1.62
        for j in range(9): s_=j/8; v.append((-.06-L*s_,.1-.34*math.sin(math.pi*s_)*(.75+.25*math.sin(math.pi*u)),z+(.07 if i in(0,n) and j%2 else 0)*(1 if i else -1)))
    for i in range(n):
        for j in range(8): a=i*9+j; F.append((a,a+1,a+10,a+9))
    sail=mesh('sail',v,F,pp,True); sd=sail.modifiers.new('s','SOLIDIFY'); sd.thickness=.03; ink=paint(INK,.7)
    def on(s_,u): return (-.06-1.62*s_,.1-.34*math.sin(math.pi*s_)*(.75+.25*math.sin(math.pi*u))-.03,2.10+u*2.66)
    for r_,(a,b_) in enumerate(((.12,.52),(.12,.42),(.12,.60),(.12,.36))): u=.74-r_*.115; tube([on(a+(b_-a)*k/6,u) for k in range(7)],.022,ink); tube([on(.72+.14*k/4,u) for k in range(5)],.022,ink)
    tube([on(.12+.76*k/8,.245) for k in range(9)],.012,ink); tube([on(.12+.22*k/4,.15) for k in range(5)],.034,ink); tube([on(.62+.24*k/4,.15) for k in range(5)],.034,ink); plate([(.06,5.0),(.62,4.86),(.06,4.70)],.07,.13,paint(RUST,.5),.02)
    if full:
        for n_,x,y,z in (('Priya',-1.75,.28,.46),('Dev',1.62,.28,.50),('Ravi',.62,.32,.46),('Meena',-1.05,-.30,.40),('Kabir',1.10,-.30,.40)): put(n_,x,y,z,26 if x>0 else 18,.82)
    shoot('boat' if full else 'boat0',-3.7,3.7,-.35,5.35,False)
def palm(kind):
    tr=wood('#8A6A47'); lf=paint('#6F8351',.62); lf2=paint('#87985F',.62); H_=3.7 if kind==1 else 2.7; bend=.75 if kind==1 else -.45; top=None
    for i in range(12): u=i/11; x=bend*u*u; z=H_*u; cyl((x,0,z),.19-.075*u,H_/11*1.12,tr,(0,math.atan(2*bend*u/H_),0),.045); top=(x,0,z+.1)
    for i in range(9): leaf(1.75 if kind==1 else 1.45,.27,lf if i%2 else lf2,.9+.25*(i%3)/2,i*math.tau/9+.3,top)
    for a in (0,2.1,4.2): ball((top[0]+.17*math.cos(a),.17*math.sin(a),top[2]-.16),.13,wood(WALNUT),20)
    shoot(f'palm{kind}',-2.1,2.8,-.3,5.0)
def table():
    c,r,o_=paint(CREAM,.6),paint(RUST,.6),wood(OAK); cyl((0,0,.62),.16,1.24,o_); cyl((0,0,.06),.62,.12,o_,bev=.05); cyl((0,0,1.26),1.95,.16,wood(MAPLE),bev=.06)
    wh,st=paint('#F4EFE7',.3),mat('steel',(.72,.70,.68),.28,1)[0]
    for x,y,rr in ((-1.12,-.55,.50),(.10,-.90,.46),(1.20,-.38,.46)): cyl((x,y,1.37),rr,.05,wh if x<1 else st,bev=.02)
    d=cyl((-1.12,-.55,1.50),.13,.92,mat('dosa',(.72,.42,.15),.6)[0],(0,math.pi/2,.35),.05); ball((-.92,-.86,1.46),.12,paint('#EFE9DC',.8),16)
    for i in range(7): a=i*.9; ball((.10+.2*math.cos(a)*(i>0),-.90+.2*math.sin(a)*(i>0),1.46),.13,mat('rice%d'%i,(.80,.55,.18) if i%3 else (.55,.18,.07),.7)[0],14)
    for i,cc in enumerate(('#C9553B','#D9A545','#7E8748')): a=i*2.1; cyl((1.20+.22*math.cos(a),-.38+.2*math.sin(a),1.43),.14,.08,paint(cc,.5),bev=.02)
    for x,y,cc in ((-.38,-.25,'#D98E3B'),(.72,-.98,'#EFE6D8')): cyl((x,y,1.52),.13,.34,paint(cc,.25),bev=.03); tube([(x,y,1.6),(x+.12,y,1.95)],.02,paint(RUST,.5))
    ball((1.72,.35,1.55),.24,wood('#7A5A38'),24); tube([(1.72,.35,1.7),(1.84,.33,2.06)],.02,paint(CREAM,.5))
    tube([(.0,.35,1.3),(.0,.35,4.35)],.065,o_)
    for i in range(10): 
        a,b_=i*math.tau/10,(i+1)*math.tau/10; n=8; v,F=[],[]
        for k in range(n+1): u=k/n; rr=2.45*u; z=4.42-.92*u**1.7; v+=[(rr*math.cos(a),.35+rr*math.sin(a),z),(rr*math.cos((a+b_)/2)*1.0,.35+rr*math.sin((a+b_)/2),z-.10*u),(rr*math.cos(b_),.35+rr*math.sin(b_),z)]
        for k in range(n): q=k*3; F+=[(q,q+1,q+4,q+3),(q+1,q+2,q+5,q+4)]
        o=mesh('seg',v,F,c if i%2 else r,True); sd=o.modifiers.new('s','SOLIDIFY'); sd.thickness=.04
    ball((0,.35,4.48),.10,o_,20); shoot('table',-2.75,2.75,-.3,4.85)
def pot():
    cl=paint('#A85A38',.75); f=lathe([(.0,.0),(.50,.0),(.74,.16),(.98,.58),(1.0,.92),(.82,1.28),(.56,1.46),(.52,1.56),(.66,1.70),(.70,1.76),(.60,1.78),(.0,1.70)]); solid('pot',f,(-1.1,-1.1,-.02),(1.1,1.1,1.85),cl,.024)
    for z,rr in ((.62,1.0),(.98,.995)): bpy.ops.mesh.primitive_torus_add(major_radius=rr,minor_radius=.028,major_segments=120,minor_segments=10,location=(0,0,z)); bpy.context.object.data.materials.append(paint(CREAM,.6)); bpy.context.object.data.shade_smooth()
    br=mat('money',(.86,.60,.27),.28,1)[0]; random.seed(4)
    for i in range(26): a=random.random()*math.tau; r_=.46*math.sqrt(random.random()); cyl((r_*math.cos(a),r_*math.sin(a),1.72+random.random()*.14),.17,.05,br,(random.uniform(-.5,.5),random.uniform(-.5,.5),0),.01,36)
    shoot('pot',-1.35,1.45,-.25,2.3)
def hut():
    w,o_,wk=wood(MAPLE),wood(OAK),wood(WALNUT); th=fuzzy('#D8B878',1.5)
    for x in (-1.35,1.35):
        for y in (-.8,.8): cyl((x,y,.55),.11,1.1,wk)
    rbox(-1.75,1.75,-1.35,1.1,1.02,1.18,o_,.05)
    for i in range(11): rbox(-1.38+i*.252,-1.14+i*.252,-.82,-.74,1.18,2.78,w,.03)
    rbox(-1.40,1.40,-.74,.9,1.18,2.78,w,.03); rbox(-.34,.34,-.90,-.80,1.18,2.42,wk,.05); lit=glow('lit',(1,.56,.20),1.5)
    for x in (-.92,.92): rbox(x-.27,x+.27,-.88,-.80,1.72,2.26,lit,.03); rbox(x-.31,x+.31,-.91,-.86,1.98,2.02,wk,.01); rbox(x-.02,x+.02,-.91,-.86,1.70,2.28,wk,.01)
    solid('roof',uni(cap((-1.45,0,2.90),(1.45,0,2.90),.86,.86),cap((-1.0,0,3.85),(1.0,0,3.85),.34,.34),k=.75),(-2.6,-1.5,1.9),(2.6,1.5,4.4),th,.045)
    for o in list(bpy.data.objects):
        if o.name.startswith('roof'): o.scale=(1,1.18,.78); o.location.z=.72
    for i in range(5): rbox(-.26,.26,-1.42-i*.17,-1.28-i*.17,.90-i*.21,.96-i*.21,o_,.02)
    ball((.22,-.93,1.78),.045,mat('brass',(.86,.60,.27),.25,1)[0],16); shoot('hut',-2.6,2.6,-.3,4.6)
def tent():
    c,r=paint(CREAM,.85),paint(RUST,.85); n=9
    for i in range(n):
        x0,x1=-1.9+i*3.8/n,-1.9+(i+1)*3.8/n
        for s in (-1,1): o=mesh('cloth',[(x0,s*1.35,0),(x1,s*1.35,0),(x1,0,2.25),(x0,0,2.25)],[(0,1,2,3)],c if i%2 else r); sd=o.modifiers.new('s','SOLIDIFY'); sd.thickness=.04
    tube([(-2.25,0,2.28),(2.25,0,2.28)],.05,wood(OAK)); 
    for x in (-1.95,1.95): tube([(x,0,2.45),(x,-1.45,0)],.045,wood(OAK)); tube([(x,0,2.45),(x,1.45,0)],.045,wood(OAK))
    root=bpy.data.objects.new('tent',None); link(root); root.rotation_euler=(0,0,math.radians(58))
    for o in list(bpy.data.objects):
        if o.name.startswith(('cloth','t')) and o!=root and o.type in('MESH','CURVE'): o.parent=root
    l=lamp((-.55,-.9,.75),26,(1,.62,.28),.2); shoot('tent',-2.7,2.7,-.95,2.9)
def fire():
    for i,a in enumerate((0,60,120)): o=cyl((0,0,.16+.05*i),.12,1.35,wood(WALNUT),(math.pi/2-.12,0,math.radians(a+15)),.04)
    for i in range(9): a=i*math.tau/9; ball((.78*math.cos(a),.62*math.sin(a),.10),.16,paint('#8B8178',.9),16)
    for (x,h,r_,cc,p) in ((0,1.35,.36,(.80,.10,.012),.95),(-.24,1.0,.24,(.92,.20,.02),1.0),(.26,.88,.22,(.92,.20,.02),1.0),(0,.72,.20,(1,.50,.08),1.25)):
        solid('flame',lathe([(.0,.12),(r_*.7,.18),(r_,.38),(r_*.72,h*.55),(r_*.30,h*.85),(.0,h)]),(-.5,-.5,.05),(.5,.5,1.5),glow('f%s'%x+str(h),cc,p),.03).location=(x,-.16*(h<1.1)-.16*(h<.8),0)
    lamp((0,-.3,.8),40,(1,.5,.18),.3); shoot('fire',-1.3,1.3,-.25,1.75)
def lights():
    o_=wood(OAK)
    for x in (-3.4,3.4): tube([(x,0,0),(x,0,3.7)],.07,o_); ball((x,0,3.75),.11,o_,18)
    P=[(x,0,3.62-1.05*(1-(x/3.4)**2)) for x in np.linspace(-3.4,3.4,40)]; tube(P,.022,paint(INK,.6))
    for i in range(1,10): x=-3.4+i*.68; z=3.62-1.05*(1-(x/3.4)**2); ball((x,0,z-.16),.115,glow('b%d'%i,(1,.52,.16),2.6),18)
    shoot('lights',-3.8,3.8,-.25,4.0)
def flat():
    b,c,k,o_=paint('#C9A98B',.8),paint(CREAM,.7),wood(WALNUT),wood(OAK); rbox(-1.75,1.75,-1.0,1.0,0,4.5,b,.08); rbox(-1.92,1.92,-1.16,1.1,4.45,4.66,c,.06); rbox(.55,1.35,-.4,.5,4.66,5.35,wood('#4A3A31'),.10); lit=glow('lit',(1,.60,.24),1.35); gl=paint('#54606A',.15)
    for r_ in range(3):
        for q,x in enumerate((-1.05,0,1.05)):
            z=1.62+r_*1.0
            if r_==0 and q==1: continue
            rbox(x-.31,x+.31,-1.06,-.98,z-.02,z+.66,c,.02); rbox(x-.25,x+.25,-1.09,-1.02,z+.04,z+.60,lit if (r_*3+q) in (1,3,5,8) else gl,.01)
    rbox(-1.45,-.65,-1.42,-1.0,2.42,2.50,c,.03)
    for i in range(6): rbox(-1.43+i*.148,-1.40+i*.148,-1.40,-1.37,2.50,2.86,k,.005)
    rbox(-1.45,-.65,-1.41,-1.36,2.84,2.90,k,.01); rbox(-.42,.42,-1.12,-.98,0,1.42,k,.06); ball((.26,-1.15,.72),.05,mat('brass',(.86,.60,.27),.25,1)[0],16); rbox(-.62,.62,-1.36,-.98,1.44,1.56,paint(RUST,.6),.03); text('402',.26,(0,-1.14,1.10),mat('brass2',(.86,.60,.27),.3,1)[0])
    for x in (-1.25,1.25): cyl((x,-1.35,.20),.20,.40,paint('#A85A38',.8)); [ball((x+.13*math.cos(a),-1.35+.13*math.sin(a),.52+.12*(a>3)),.17,paint('#6F8351',.8),14) for a in (0,1.6,3.2,4.8)]
    shoot('flat',-2.4,2.4,-.35,5.6)
def bags():
    for x,y,wd,h,cc,r_ in ((-.62,0,.95,1.30,RUST,4),(.42,.12,.82,1.05,TEAL,-6),(.22,-.55,.72,.62,YEL,3)):
        root=bpy.data.objects.new('b',None); link(root); before=set(bpy.data.objects); m=paint(cc,.55); rbox(-wd/2,wd/2,-.24,.24,.06,h,m,.14); tube([(-.16,0,h),(-.16,0,h+.16),(.16,0,h+.16),(.16,0,h)],.032,wood(WALNUT))
        for q in (-.26,.26): rbox(q*wd-.035,q*wd+.035,-.262,.262,.08,h-.02,paint(CREAM,.7),.015)
        for o in set(bpy.data.objects)-before: o.parent=root
        root.location=(x,y,0); root.rotation_euler=(0,0,math.radians(r_))
    shoot('bags',-1.4,1.25,-.25,1.75)
def sign():
    o_=wood(OAK); tube([(0,0,0),(0,0,3.0)],.085,o_); ball((0,0,3.04),.12,o_,18); m,k=wood(MAPLE),paint(INK,.6)
    for z,t,d,cc in ((2.52,'GOA',1,YEL),(1.92,'HOME',-1,CREAM)): plate([(-.75*d,z-.21),(.62*d,z-.21),(.90*d,z),(.62*d,z+.21),(-.75*d,z+.21)],-.17,-.09,paint(cc,.6),.02); text(t,.27,(-.04*d,-.18,z),k)
    shoot('sign',-1.15,1.15,-.25,3.3)
def stall():
    o_,r,c=wood(OAK),paint(RUST,.7),paint(CREAM,.7)
    rbox(-1.55,1.55,-.62,.62,0,1.12,wood(MAPLE),.06); rbox(-1.68,1.68,-.74,.70,1.10,1.22,o_,.04)
    for x in (-1.5,1.5): tube([(x,.5,0),(x,.5,2.95)],.065,o_); tube([(x,-.6,1.2),(x,-.6,2.55)],.055,o_)
    n=9
    for i in range(n): x0,x1=-1.85+i*3.7/n,-1.85+(i+1)*3.7/n; o=mesh('aw',[(x0,-1.15,2.38),(x1,-1.15,2.38),(x1,.6,3.0),(x0,.6,3.0)],[(0,1,2,3)],c if i%2 else r); sd=o.modifiers.new('s','SOLIDIFY'); sd.thickness=.05; cyl(((x0+x1)/2,-1.16,2.36),(x1-x0)/2,.05,c if i%2 else r,(math.pi/2,0,0),.01)
    random.seed(2)
    for q,(cc,x) in enumerate(((YEL,-1.05),('#C9553B',-.10),('#7E8748',.85))):
        rbox(x-.42,x+.42,-.62,.10,1.22,1.34,wood(WALNUT),.02)
        for i in range(11): ball((x-.28+(i%4)*.19,-.48+(i//4)*.20,1.42+.12*(i>7)),.115,paint(cc,.4),14)
    shoot('stall',-2.1,2.1,-.3,3.35)
def tower():
    n=5; z0=.0
    for i in range(n): r0,r1=.78-.085*i,.78-.085*(i+1); solid('seg%d'%i,lathe([(.0,i*.78),(r0,i*.78),(r1,(i+1)*.78),(.0,(i+1)*.78)]),(-.9,-.9,i*.78-.02),(.9,.9,(i+1)*.78+.02),paint(CREAM,.6) if i%2 else paint(RUST,.6),.03)
    cyl((0,0,3.98),.62,.14,wood(OAK),bev=.04); cyl((0,0,4.28),.30,.50,glow('lamp',(1,.62,.24),2.2),bev=.02); solid('cap',lathe([(.0,4.50),(.46,4.52),(.30,4.74),(.0,4.98)]),(-.6,-.6,4.45),(.6,.6,5.05),paint(INK,.5),.025); ball((0,0,5.04),.07,mat('brass',(.86,.60,.27),.25,1)[0],16); rbox(-.20,.20,-.80,-.66,.0,.62,wood(WALNUT),.06); shoot('tower',-1.2,1.3,-.3,5.3)
def cloud(k):
    S_={1:[(-1.1,0,.55,.62),(-.35,0,.80,.86),(.55,0,.72,.78),(1.25,0,.50,.54)],2:[(-.75,0,.50,.56),(0,0,.72,.76),(.72,0,.48,.54)],3:[(-1.55,0,.48,.52),(-.8,0,.74,.74),(.1,0,.90,.92),(.95,0,.70,.72),(1.6,0,.46,.50)]}[k]
    solid('cloud',both(uni(*[ell((x,y,z),(r_,r_*.72,r_)) for x,y,z,r_ in S_],k=.18),lambda p:-(p[...,2]-.06),.10),(-2.4,-1.0,-.02),(2.4,1.0,2.0),fuzzy('#F3ECE2',1.7),.035); shoot(f'cloud{k}',-2.4,2.4,-.1,2.05,False)
def sun(): 
    st,_,_=pbr('boucle','curly_teddy_natural',2.6,tint=(1.0,.66,.24),bump=.5,dist=.015,gain=1.7,sat=.9); cyl((0,0,1.2),1.2,.30,st,(math.pi/2,0,0),.06,160); bpy.ops.mesh.primitive_torus_add(major_radius=1.0,minor_radius=.032,major_segments=160,minor_segments=12,location=(0,-.15,1.2),rotation=(math.pi/2,0,0)); bpy.context.object.data.materials.append(st); text('\u20b9',1.35,(0,-.15,1.18),st,.04); shoot('sun',-1.35,1.35,-.15,2.55,False,0)
def wave(k):
    cc={1:'#3E6E70',2:'#5C8B88',3:'#83AAA3'}[k]; amp,L={1:(.20,1.5),2:(.17,1.25),3:(.14,1.0)}[k]; n=240; W_=6.0; pts=[(-W_,-.9)]+[(-W_+2*W_*i/n,.55+amp*(abs(math.sin(math.pi*(i/n*2*W_)/L))**.75*2-1)) for i in range(n+1)]+[(W_,-.9)]; plate(pts,-.10,.10,paint(cc,.45),.03); shoot(f'wave{k}',-6.0,6.0,-.7,.85,False,0)
def rocks():
    st=paint('#A2958A',.9)
    for x,y,r_ in ((-.35,0,.34),(.22,-.12,.24),(.55,.1,.16)): o=solid('rock',ell((0,0,r_*.62),(r_*1.15,r_,r_*.72)),(-.6,-.5,-.02),(.6,.5,.7),st,.03); o.location=(x,y,0)
    for i in range(6): a=i*1.1; leaf(.55,.05,paint('#87985F',.7),-.6,a,(.72+.05*math.cos(a),0,.0)).rotation_euler=(0,-1.0,a)
    shoot('rocks',-.95,1.35,-.2,.95)
def stool(): # the seat of Home, simplified: a low round of stone
    st,_,_=pbr('boucle','curly_teddy_natural',1.6,tint=(1.0,.95,.88),bump=.55,dist=.02,gain=1.7,sat=.6); solid('seat',lathe([(.0,.18),(1.9,.18),(2.12,.36),(2.16,.72),(2.02,.98),(1.7,1.06),(.0,1.06)]),(-2.25,-2.25,.1),(2.25,2.25,1.15),st,.04); cyl((0,0,.10),1.75,.20,wood(WALNUT)); shoot('stool',-2.6,2.6,-1.0,2.0)
def tile():
    st,_,_=pbr('boucle','curly_teddy_natural',1.0,tint=(1.0,.95,.88),bump=.6,dist=.02,gain=1.7,sat=.6); bpy.ops.mesh.primitive_plane_add(size=6,rotation=(math.pi/2,0,0)); bpy.context.object.data.materials.append(st)
    for o in list(bpy.data.objects):
        if o.type=='LIGHT': bpy.data.objects.remove(o)
    l=bpy.data.lights.new('s','SUN'); l.energy=2.6; l.color=(1,.95,.88); l.angle=.3; q=link(bpy.data.objects.new('s',l)); q.rotation_euler=(math.radians(52),math.radians(-24),0); shoot('tile',0,1,0,1,False,0)
ALL=dict(tile=tile,cab=lambda:cab(1),cab0=lambda:cab(0),plane=lambda:plane(1),plane0=lambda:plane(0),boat=lambda:boat(1),boat0=lambda:boat(0),palm1=lambda:palm(1),palm2=lambda:palm(2),table=table,pot=pot,hut=hut,tent=tent,fire=fire,lights=lights,flat=flat,bags=bags,sign=sign,stall=stall,tower=tower,cloud1=lambda:cloud(1),cloud2=lambda:cloud(2),cloud3=lambda:cloud(3),sun=sun,wave1=lambda:wave(1),wave2=lambda:wave(2),wave3=lambda:wave(3),rocks=rocks,stool=stool)
for n in FIVE:
    for t in (0,32,-32): ALL[f'{n}{t:+d}' if t else n]=(lambda n=n,t=t:friend(n,t))
if __name__=='__main__':
    for n in (sys.argv[3].split(',') if sys.argv[3]!='all' else ALL):
        if os.path.exists(f'{OUT}/{n}.png') and not os.environ.get('AGAIN'): continue
        new()
        try: ALL[n]()
        except Exception as e:
            import traceback; print('FAILED',n,traceback.format_exc()[-600:],flush=True)
