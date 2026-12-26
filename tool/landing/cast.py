# cast2.py <spp> <outdir> job,job,... : what the new opening needs on top of toys.py: "You", blinking and laughing faces, the friends seen from a bit higher, the stone coin lying and standing, small change
import sys,os,json,math,time
A=sys.argv[:]; sys.argv=[A[0],A[1],A[2],'none']; sys.path.insert(0,'/tmp/claude-0/s/858591409438/scratchpad/art')
import toys; from toys import *; import folk; from folk import at
sys.argv=A; S='/tmp/claude-0/s/858591409438/scratchpad/'
folk.P['You']=folk.P['Extra1']; CREW=['You','Meena','Ravi','Priya','Dev']; HI=math.radians(26)
def front(x,z,off=.004): return -.355*math.sqrt(max(0,1-(x/.37)**2-(z/.395)**2))-off
def mood(root,kind):
    "b: eyes shut, j: laughing. Takes the open eyes away and draws new ones on the wood"
    eye=folk.paint('#17100D',.12); gone=[o for o in root.children if o.type=='MESH' and o.data.materials and o.data.materials[0]==eye and len(o.data.vertices)<2000]
    for o in gone: bpy.data.objects.remove(o)
    before=set(bpy.data.objects); k=1 if kind=='j' else -1
    for sx in (-1,1):
        pts=[]
        for i in range(13): u=-1+i/6; dx=u*.052; z=.032+k*(.034*(1-u*u)-.014); x=sx*.135+dx; pts.append(at(x,front(x,z),z))
        tube(pts,.0125,eye)
    if kind=='j':
        lips=[folk.paint(c,.5) for c in ('#C98F74','#30140D','#4A2418')]
        for o in [o for o in root.children if o.type=='CURVE' and o.data.materials and o.data.materials[0] in lips]: before.discard(o); bpy.data.objects.remove(o)
        def patch(pts,m,off): v=[at(x,front(x,z,off),z) for x,z in pts]; mesh('mouth',[at(0,front(0,-.135,off),-.135)]+v,[(0,i+1,(i+1)%len(v)+1) for i in range(len(v))],m)
        W,D=.088,.092; low=[(W*math.cos(t),-.106+D*math.sin(t)) for t in np.linspace(math.pi,2*math.pi,25)]; top=[(W*u,-.106-.012*(1-u*u)) for u in np.linspace(1,-1,13)[1:-1]]
        patch(low+top,folk.paint('#4B1712',.45),.007); patch([(.046*math.cos(t),-.176+.020*math.sin(t)) for t in np.linspace(0,2*math.pi,24,endpoint=False)],folk.paint('#DB7F68',.5),.011)
    for o in set(bpy.data.objects)-before: o.parent=root
def cast(el,tag,turns,box):
    for n in CREW:
        for t in turns:
            nm=f'{n}{tag}{t:+d}' if t else n+tag
            for md in ('','b','j'):
                f=nm+('~'+md if md else '')
                if os.path.exists(f'{OUT}/{f}.png') and not os.environ.get('AGAIN'): continue
                new(); r=person(n); r.rotation_euler=(0,0,math.radians(t))
                if md: mood(r,md)
                shoot(f,*box,False,el)
def disc(R,h,m,ribs=96,amp=.035,ring=(.795,.83),name='coin'):
    "a coin lying on the floor: a ring cut into its face, ribs round the edge"
    n=ribs*10; prof=[(R*ring[0],h,0),(R*(ring[0]+.012),h-.045,0),(R*(ring[1]-.012),h-.045,0),(R*ring[1],h,0),(R*.950,h,0),(R*.962,h-.012,.5),(R*.990,h-.05,1),(R,h-.10,1),(R,.10,1),(R*.985,0,.4)]
    v,f=[(0,0,h)],[]
    for r,z,a in prof:
        for i in range(n): t=2*math.pi*i/n; q=r-a*amp*(.5+.5*math.cos(t*ribs))**2*2; v.append((q*math.cos(t),q*math.sin(t),z))
    f+=[(0,1+i,1+(i+1)%n) for i in range(n)]
    for k in range(len(prof)-1):
        a,b=1+k*n,1+(k+1)*n; f+=[(a+i,b+i,b+(i+1)%n,a+(i+1)%n) for i in range(n)]
    o=mesh(name,v,f,m); o.data.shade_smooth(); o.data.set_sharp_from_angle(angle=math.radians(38)); return o
def stone(scale=2.0): return pbr('boucle','curly_teddy_natural',scale,tint=(1.0,.89,.76),bump=.75,dist=.022,gain=1.28,sat=.7)[0]
def rupee(tall,at_,m,deep,flat):
    "the sign, raised, with its middle exactly at at_"
    f=bpy.data.fonts.load('/tmp/claude-0/s/858591409438/scratchpad/logo/fonts/ArchivoWide-SemiBold.ttf',check_existing=True); c=bpy.data.curves.new('r','FONT'); c.body='₹'; c.font=f; c.size=1; c.materials.append(m); o=link(bpy.data.objects.new('r',c)); bpy.context.view_layer.update()
    xs=[b[0] for b in o.bound_box]; ys=[b[1] for b in o.bound_box]; z=tall/(max(ys)-min(ys)); mx,my=(max(xs)+min(xs))/2*z,(max(ys)+min(ys))/2*z; c.extrude=deep/z; c.bevel_depth=.03/z; c.bevel_resolution=3; o.scale=(z,)*3
    if flat: o.location=(at_[0]-mx,at_[1]-my,at_[2])
    else: o.rotation_euler=(math.pi/2,0,0); o.location=(at_[0]-mx,at_[1],at_[2]-my)
def dark(scale): return pbr('boucle2','curly_teddy_natural',scale,tint=(1.0,.83,.66),bump=.6,dist=.018,gain=.92,sat=.8)[0]
def lying():
    st=stone(1.6); disc(3.4,.52,st,120,.045); rupee(3.3,(0,0,.52),dark(1.6),.10,True); shoot('lying',-3.6,3.6,-1.95,2.15,False,HI)
def stand(m,name,R=1.5,ribs=110):
    d=disc(R,.22,m,ribs,.016); d.rotation_euler=(math.pi/2,0,0); d.location=(0,0,R); shoot(name,-R-.06,R+.06,-.06,2*R+.06,False,0.0)
def moon():
    st=stone(2.6); rupee(1.42,(0,-.22,1.5),dark(2.6),.05,False); stand(st,'moon')
SYM=json.load(open(S+'sign/symbols.json')) if os.path.exists(S+'sign/symbols.json') else {}
TINT=dict(sand=('#E8D9C2','#B4502F'),rust=('#B4502F','#F3E4D0'),sun=('#E3A83B','#5A3416'),teal=('#2F5D5A','#EFE6D8'))
def change(sym,tint):
    a,b=TINT[tint]; m=folk.paint(a,.62); ink=folk.paint(b,.6); R=1.0
    if sym:
        for l in SYM[sym]: p=[((x-12)*.054*R,-.115-.0,R-(y-12)*.054*R) for x,y in l]; tube(p,.056,ink)
    d=disc(R,.12,m,96,.012,(.845,.875)); d.rotation_euler=(math.pi/2,0,0); d.location=(0,0,R); shoot(f'c-{sym}' if sym else f'c-{tint}',-R-.05,R+.05,-.05,2*R+.05,False,0.0)
CH=[('repeat','rust'),('piggy-bank','sun'),('wifi-off','teal'),('globe','sand'),('percent','sun'),('link','teal'),('bell','sand'),('fingerprint','rust')]
JOBS=dict(low=lambda:cast(EL,'',(0,32,-32),(-.85,1.05,-.22,2.62)),high=lambda:cast(HI,'@',(0,24,-24),(-.85,1.05,-.52,2.32)))
def one(n,f):
    if os.path.exists(f'{OUT}/{n}.png') and not os.environ.get('AGAIN'): return
    new(); f()
JOBS['lying']=lambda:one('lying',lying); JOBS['moon']=lambda:one('moon',moon)
def small():
    for s,t in CH: one('c-'+s,lambda:change(s,t))
    for t in TINT: one('c-'+t,lambda:change(None,t))
JOBS['small']=small
if __name__=='__main__':
    for j in A[3].split(','):
        try: JOBS[j]()
        except Exception:
            import traceback; print('FAILED',j,traceback.format_exc()[-900:],flush=True)
