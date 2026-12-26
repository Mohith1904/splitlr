# Little turned-wood people. Shapes are blended solids, so every edge comes out soft, like something carved and sanded.
import sys; sys.path.insert(0,__import__('os').path.dirname(__file__))
from base import *
import numpy as np
from skimage import measure
# --- solids: each takes points (N,3) and gives the distance to its surface
def ell(c,r):
    c,r=np.array(c,float),np.array(r if hasattr(r,'__len__') else (r,)*3,float)
    def f(p): q=(p-c)/r; k0=np.linalg.norm(q,axis=-1); k1=np.linalg.norm(q/r,axis=-1); return np.where(k1>1e-9,k0*(k0-1)/np.maximum(k1,1e-9),-r.min())
    return f
def cap(a,b,r,r2=None):
    a,b=np.array(a,float),np.array(b,float); r2=r if r2 is None else r2
    def f(p): d=b-a; t=np.clip(((p-a)@d)/(d@d),0,1); return np.linalg.norm(p-a-t[...,None]*d,axis=-1)-(r+(r2-r)*t)
    return f
def tor(c,R,r,sq=(1,1)):
    c=np.array(c,float)
    def f(p): q=p-c; return np.hypot(np.hypot(q[...,0]/sq[0],q[...,1]/sq[1])-R,q[...,2])-r
    return f
def lathe(prof):
    z=np.array([a for _,a in prof],float); r=np.array([a for a,_ in prof],float); zz=np.linspace(z[0],z[-1],160)
    from numpy import interp; rr=interp(zz,z,r); k=np.hanning(41); k/=k.sum(); rr=np.convolve(np.pad(rr,20,'reflect',reflect_type='odd'),k,'valid'); rr=np.maximum(rr,0)
    def f(p): R=np.hypot(p[...,0],p[...,1]); rad=np.interp(p[...,2],zz,rr); return np.maximum((R-rad)*.92,np.maximum(z[0]-p[...,2],p[...,2]-z[-1]))
    return f
def smin(a,b,k): h=np.clip(.5+.5*(b-a)/k,0,1); return b*(1-h)+a*h-k*h*(1-h)
def uni(*fs,k=.05):
    def f(p):
        d=fs[0](p)
        for g in fs[1:]: d=smin(d,g(p),k)
        return d
    return f
def cut(a,b,k=.03): return lambda p: -smin(-a(p),b(p),k)
def both(a,b,k=.03): return lambda p: -smin(-a(p),-b(p),k)
def solid(name,f,lo,hi,m,step=.016):
    ax=[np.arange(lo[i],hi[i]+step,step) for i in range(3)]; g=np.stack(np.meshgrid(*ax,indexing='ij'),-1); d=f(g.reshape(-1,3)).reshape(g.shape[:3])
    v,fc,_,_=measure.marching_cubes(d,0.0,spacing=(step,)*3); v+=np.array(lo); o=mesh(name,v.tolist(),[tuple(int(i) for i in t[::-1]) for t in fc],m,True); return o
# --- materials
def srgb(h): h=h.lstrip('#'); return tuple(((int(h[i:i+2],16)/255+.055)/1.055)**2.4 if int(h[i:i+2],16)>10 else int(h[i:i+2],16)/255/12.92 for i in (0,2,4))
_m={}
def wood(h,grain=.16):
    k=('w',h)
    if k in _m: return _m[k]
    c=srgb(h); m,nt,b=mat('wood'+h,c,.46); L=nt.links; tc=nt.nodes.new('ShaderNodeTexCoord'); mp=nt.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(5.5,5.5,.75); mp.inputs['Rotation'].default_value=(.10,.06,0)
    n=nt.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=2.2; n.inputs['Detail'].default_value=5; n.inputs['Distortion'].default_value=.7; cr=nt.nodes.new('ShaderNodeValToRGB'); cr.color_ramp.elements[0].position=.32; cr.color_ramp.elements[1].position=.68; cr.color_ramp.elements[0].color=(*[v*(1-grain*1.5) for v in c],1); cr.color_ramp.elements[1].color=(*[min(1,v*(1+grain*.6)) for v in c],1)
    L.new(tc.outputs['Object'],mp.inputs[0]); L.new(mp.outputs[0],n.inputs['Vector']); L.new(n.outputs[0],cr.inputs[0]); L.new(cr.outputs[0],b.inputs['Base Color']); b.inputs['Subsurface Weight'].default_value=.06; b.inputs['Subsurface Radius'].default_value=(.3,.15,.08); b.inputs['Subsurface Scale'].default_value=.08; _m[k]=m; return m
def paint(h,rough=.55):
    k=('p',h)
    if k not in _m: _m[k]=mat('paint'+h,srgb(h),rough)[0]
    return _m[k]
def stripes(a,b,n=13):
    k=('s',a,b)
    if k in _m: return _m[k]
    m,nt,bs=mat('stripes',srgb(a),.6); L=nt.links; tc=nt.nodes.new('ShaderNodeTexCoord'); sx=nt.nodes.new('ShaderNodeSeparateXYZ'); mu=nt.nodes.new('ShaderNodeMath'); mu.operation='MULTIPLY'; mu.inputs[1].default_value=n; fr=nt.nodes.new('ShaderNodeMath'); fr.operation='FRACT'; gt=nt.nodes.new('ShaderNodeMath'); gt.operation='GREATER_THAN'; gt.inputs[1].default_value=.62; mx=nt.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'
    L.new(tc.outputs['Object'],sx.inputs[0]); L.new(sx.outputs[2],mu.inputs[0]); L.new(mu.outputs[0],fr.inputs[0]); L.new(fr.outputs[0],gt.inputs[0]); L.new(gt.outputs[0],mx.inputs[0]); mx.inputs[6].default_value=(*srgb(a),1); mx.inputs[7].default_value=(*srgb(b),1); L.new(mx.outputs[2],bs.inputs['Base Color']); _m[k]=m; return m
def fuzzy(h,scale=2.6):
    k=('f',h)
    if k not in _m: _m[k]=pbr('fuzzy'+h,'curly_teddy_natural',scale,tint=srgb(h),bump=1,dist=.03,gain=1.7,sat=.25,Sheen_Weight=.4,Sheen_Roughness=.5)[0]
    return _m[k]
def hairm(h):
    k=('h',h)
    if k in _m: return _m[k]
    m,nt,b=mat('hair'+h,srgb(h),.42); L=nt.links; tc=nt.nodes.new('ShaderNodeTexCoord'); w=nt.nodes.new('ShaderNodeTexWave'); w.bands_direction='X'; w.inputs['Scale'].default_value=7; w.inputs['Distortion'].default_value=2.2; w.inputs['Detail'].default_value=2; bp=nt.nodes.new('ShaderNodeBump'); bp.inputs['Strength'].default_value=.30; bp.inputs['Distance'].default_value=.02; L.new(tc.outputs['Object'],w.inputs['Vector']); L.new(w.outputs[1],bp.inputs['Height']); L.new(bp.outputs[0],b.inputs['Normal']); _m[k]=m; return m
MAPLE,OAK,CHERRY,WALNUT,BIRCH='#D9A877','#B97F4E','#94592F','#6B3D22','#E6C09A'
H=np.array((0,0,1.56))
def at(x,y,z): return tuple(H+np.array((x,y,z)))
FACE=lambda lo=.02: ell(at(0,-.42,-.16+lo),(.33,.30,.40))
def capshape(grow=.045,lo=.02): return cut(ell(at(0,.02,.03),(.37+grow,.36+grow,.40+grow)),FACE(lo))
def curls(n,r,top=-.10,lo=.02,seed=1):
    random.seed(seed); pts=[]
    for i in range(n):
        z=1-(i+.5)/n*1.35; a=i*2.39996; q=math.sqrt(max(0,1-z*z)); p=np.array((math.cos(a)*q*.37,math.sin(a)*q*.36+.03,z*.41+.02))
        if p[2]>top or p[1]>.05: pts.append(ell(H+p,r*random.uniform(.85,1.15)))
    return cut(uni(*pts,k=.035),FACE(lo))
HAIR={
 'side': lambda: uni(capshape(.05,.0),ell(at(.12,-.20,.36),(.27,.19,.11)),k=.08),
 'curly': lambda: curls(64,.115),
 'bun': lambda: uni(capshape(.035,.05),ell(at(0,.12,.54),(.20,.20,.17)),k=.03),
 'crop': lambda: capshape(.028,.05),
 'long': lambda: cut(uni(capshape(.05,.02),ell(at(0,.14,-.38),(.43,.27,.62)),k=.12),cap(at(0,-.42,-.30),at(0,-.30,-1.2),.36,.44),.05),
 'bob': lambda: cut(uni(ell(at(0,.02,.03),(.43,.42,.45)),ell(at(0,.06,-.16),(.45,.36,.34)),k=.10),both(ell(at(0,-.46,-.22),(.30,.34,.33)),lambda p: p[...,2]-(H[2]+.115),.02),.02),
 'braid': lambda: uni(capshape(.045,.04),*[ell(at(.33+.02*i,-.10-.045*i,-.30-.125*i),(.105-.006*i,.10-.006*i,.085)) for i in range(6)],k=.03),
 'puffs': lambda: uni(capshape(.03,.05),ell(at(-.30,.05,.38),.20),ell(at(.30,.05,.38),.20),k=.02),
 'wave': lambda: cut(uni(capshape(.05,.02),ell(at(-.33,.02,-.24),(.15,.24,.34)),ell(at(.33,.02,-.24),(.15,.24,.34)),ell(at(0,.18,-.22),(.36,.20,.36)),k=.09),cap(at(0,-.45,-.1),at(0,-.45,-.7),.30),.03),
 'none': None }
BODY={'plain':[(.0,0),(.44,0),(.475,.05),(.47,.35),(.43,.75),(.35,1.02),(.22,1.17),(.10,1.22)],'line':[(.0,0),(.52,0),(.56,.05),(.50,.40),(.41,.78),(.33,1.02),(.21,1.17),(.10,1.22)],'round':[(.0,0),(.44,0),(.50,.07),(.545,.38),(.50,.78),(.38,1.04),(.23,1.17),(.10,1.22)]}
P=dict(
 Kabir=dict(skin=OAK,hair='side',tone='#231915',top=('fuzzy','#E0A63C'),body='plain'),
 Ravi=dict(skin=CHERRY,hair='curly',tone='#1E1613',top=('stripes','#2F5D5A','#EADFCB'),body='plain',glasses=1),
 Meena=dict(skin=MAPLE,hair='bun',tone='#2A1B14',top=('paint','#A4492E'),body='line',ears=1),
 Arjun=dict(skin=OAK,hair='crop',tone='#241914',beard=1,top=('fuzzy','#5B5652'),body='round',scarf='#C9C0B2'),
 Dev=dict(skin=WALNUT,hair='none',tone='#1C1512',beanie='#8A8F4E',top=('paint','#E7DCC8'),body='plain'),
 Priya=dict(skin=CHERRY,hair='long',tone='#1D1412',top=('paint','#D59483'),body='line',beads=1),
 Sana=dict(skin=BIRCH,hair='bob',tone='#33211A',top=('paint','#33476B'),body='line'),
 Nisha=dict(skin=WALNUT,hair='braid',tone='#191211',top=('fuzzy','#A2AD84'),body='plain',ears=1),
 Imran=dict(skin=MAPLE,hair='side',tone='#8D8880',beard=1,top=('paint','#6B4A34'),body='round',glasses=1),
 Tara=dict(skin=OAK,hair='puffs',tone='#1E1613',top=('stripes','#C9553B','#EADFCB'),body='plain'),
 Asha=dict(skin=OAK,hair='wave',tone='#2B1B14',top=('fuzzy','#F1E7D6'),body='line',ears=1),
 Extra1=dict(skin=MAPLE,hair='crop',tone='#2A1D15',top=('paint','#4F6B4A'),body='plain'),
 Extra2=dict(skin=OAK,hair='none',tone='#1C1512',beanie='#33476B',top=('fuzzy','#E3D8C4'),body='plain'),
 Extra3=dict(skin=WALNUT,hair='curly',tone='#171110',top=('stripes','#33476B','#EADFCB'),body='plain'),
 Extra4=dict(skin=CHERRY,hair='bob',tone='#1D1412',top=('paint','#C08A2E'),body='line',glasses=1),
 Extra5=dict(skin=BIRCH,hair='side',tone='#5A3A22',top=('stripes','#A4492E','#EADFCB'),body='plain'),
 Extra6=dict(skin=CHERRY,hair='crop',tone='#1A1311',top=('paint','#2F5D5A'),body='round',scarf='#D9A545'),
 Extra7=dict(skin=MAPLE,hair='bun',tone='#8D8880',top=('fuzzy','#7C8A93'),body='line',glasses=1),
 Extra8=dict(skin=WALNUT,hair='wave',tone='#191211',top=('paint','#C9553B'),body='line',ears=1),
 Extra9=dict(skin=OAK,hair='puffs',tone='#33211A',top=('fuzzy','#D59483'),body='plain'))
def person(n,only=None):
    d=P[n]; before=set(bpy.data.objects); w=wood(d['skin']); kind,*c=d['top']; topm={'fuzzy':fuzzy,'paint':paint,'stripes':stripes}[kind](*c); hm=hairm(d['tone'])
    body=solid('body',lathe(BODY[d['body']]),(-.62,-.62,-.02),(.62,.62,1.25),topm)
    if kind=='fuzzy':
        t=bpy.data.textures.new('c','CLOUDS'); t.noise_scale=.05; dm=body.modifiers.new('d','DISPLACE'); dm.texture=t; dm.strength=.028; dm.texture_coords='GLOBAL'; solid('collar',tor((0,0,1.155),.155,.055),(-.3,-.3,1.05),(.3,.3,1.26),topm)
    solid('head',uni(cap((0,0,1.05),(0,0,1.35),.125),ell(H,(.37,.355,.395)),ell(at(0,-.365,-.045),(.042,.045,.048)),ell(at(-.375,.02,-.03),(.05,.07,.085)),ell(at(.375,.02,-.03),(.05,.07,.085)),k=.035),(-.46,-.46,1.0),(.46,.46,2.0),w,.013)
    if HAIR[d['hair']]: solid('hair',HAIR[d['hair']](),(-.72,-.62,.55),(.72,.62,2.42),hm,.014)
    if d.get('beard'): solid('beard',cut(ell(at(0,-.02,-.17),(.372,.375,.285)),uni(ell(at(0,-.40,.07),(.30,.24,.24)),ell(at(0,.30,.0),(.6,.32,.6)),k=.03),.03),(-.5,-.5,1.0),(.5,.5,1.8),hm,.012)
    if d.get('beanie'):
        f=fuzzy(d['beanie'],3.4); solid('beanie',cut(ell(at(0,.02,.12),(.405,.395,.40)),lambda p: p[...,2]-(H[2]+.155),.02),(-.6,-.6,1.5),(.6,.6,2.3),f); solid('brim',tor(at(0,.02,.195),.352,.062,(1,.98)),(-.6,-.6,1.5),(.6,.6,1.9),f)
    if d.get('scarf'): f=fuzzy(d['scarf']); solid('scarf',uni(tor((0,-.01,1.17),.215,.092),cap((.13,-.24,1.10),(.17,-.44,.72),.085,.095),k=.05),(-.5,-.62,.55),(.5,.5,1.4),f)
    eye=paint('#17100D',.12)
    for sx in (-1,1): o=ball(at(sx*.135,-.338,.035),.036,eye,20); o.scale=(1,.55,1.12)
    a=[(math.sin(t)*.085,0,-math.cos(t)*.05) for t in np.linspace(-1.0,1.0,13)]; tube([at(x,-.352+abs(x)*.16,-.135+z) for x,_,z in a],.0095,paint({WALNUT:'#C98F74',CHERRY:'#30140D'}.get(d['skin'],'#4A2418'),.5))
    brass=mat('brass',(.83,.55,.22),.25,1)[0]
    if d.get('glasses'):
        for sx in (-1,1): bpy.ops.mesh.primitive_torus_add(major_radius=.098,minor_radius=.0115,major_segments=48,minor_segments=10,location=at(sx*.135,-.372,.03),rotation=(math.pi/2-.05,0,sx*.24)); o=bpy.context.object; o.data.materials.append(brass); o.data.shade_smooth()
        tube([at(-.045,-.392,.045),at(0,-.402,.06),at(.045,-.392,.045)],.0105,brass)
        for sx in (-1,1): tube([at(sx*.228,-.34,.04),at(sx*.37,-.10,.05)],.0095,brass)
    if d.get('ears'):
        for sx in (-1,1): ball(at(sx*.405,-.02,-.135),.036,brass,20)
    if d.get('beads'):
        zs,rs=[a for _,a in BODY[d['body']]],[a for a,_ in BODY[d['body']]]
        for i in range(23): t=math.pi*(i/22*1.16-.08); z=1.125-max(0,math.sin(t))*.15; r=float(np.interp(z,zs,rs))+.012; ball((math.cos(t)*r,-math.sin(t)*r,z),.027,brass,14)
    root=link(bpy.data.objects.new(n,None))
    for o in set(bpy.data.objects)-before-{root}:
        if o.parent is None: o.parent=root
    return root
def lights():
    s=bpy.context.scene; b=s.world.node_tree.nodes['Background']; b.inputs[0].default_value=(.42,.36,.31,1); b.inputs[1].default_value=.30
    area((-3.6,-4.2,5.2),(0,0,1.2),2.0,420,(1,.94,.86)); area((4.6,-3.0,2.6),(0,0,1.1),3.0,70,(1,.88,.76)); r=area((2.2,3.4,4.4),(0,0,1.4),1.4,190,(1,.92,.82)); r.data.use_shadow=False
if __name__=='__main__':
    names=sys.argv[1].split(','); w,h,spp,out=int(sys.argv[2]),int(sys.argv[3]),int(sys.argv[4]),sys.argv[5]
    for n in names:
        _m.clear(); s=start(w,h,spp,'AgX - Medium High Contrast'); s.render.film_transparent=True; s.render.image_settings.color_mode='RGBA'; lights()
        fl=mat('floor',(.118,.088,.064),.9)[0]; f=mesh('floor',[(-9,-9,0),(9,-9,0),(9,9,0),(-9,9,0)],[(0,1,2,3)],fl); f.is_shadow_catcher=True
        person(n); camera((0,-11.0,2.35),(0,0,1.06),150); go(f'{out}/{n}.png')
