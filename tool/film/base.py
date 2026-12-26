import bpy, math, sys, random, bmesh
from mathutils import Vector, Matrix
def start(w,h,spp,look='AgX - Medium High Contrast'):
    bpy.ops.wm.read_factory_settings(use_empty=True); s=bpy.context.scene; s.render.engine='CYCLES'; s.cycles.device='CPU'; s.cycles.samples=spp; s.cycles.use_denoising=True; s.cycles.max_bounces=6
    try: s.cycles.denoiser='OPENIMAGEDENOISE'
    except Exception as e: print(e)
    s.render.resolution_x=w; s.render.resolution_y=h; s.render.resolution_percentage=100; s.render.image_settings.file_format='PNG'
    s.view_settings.view_transform='AgX'
    try: s.view_settings.look=look
    except Exception as e: print('look',e)
    s.world=bpy.data.worlds.new('w'); s.world.use_nodes=True; return s
def link(o): bpy.context.scene.collection.objects.link(o); return o
def mat(name,color,rough=.8,metal=0,**k):
    m=bpy.data.materials.new(name); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(*color,1); b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
    for a,v in k.items():
        n=a.replace('_',' ')
        if n in b.inputs: b.inputs[n].default_value=v
    return m,m.node_tree,b
def area(loc,target,size,power,color=(1,1,1),size_y=None,spread=None):
    l=bpy.data.lights.new('a','AREA'); l.energy=power; l.color=color; l.size=size
    if size_y: l.shape='RECTANGLE'; l.size_y=size_y
    if spread is not None: l.spread=math.radians(spread)
    o=link(bpy.data.objects.new('a',l)); o.location=loc; o.rotation_euler=(Vector(target)-Vector(loc)).to_track_quat('-Z','Y').to_euler(); return o
def camera(loc,target,lens,shift=(0,0)):
    c=bpy.data.cameras.new('c'); c.lens=lens; c.shift_x,c.shift_y=shift; o=link(bpy.data.objects.new('c',c)); o.location=loc; o.rotation_euler=(Vector(target)-Vector(loc)).to_track_quat('-Z','Y').to_euler(); bpy.context.scene.camera=o; return o
def mesh(name,verts,faces,material=None,smooth=False):
    me=bpy.data.meshes.new(name); me.from_pydata(verts,[],faces); me.update(); o=link(bpy.data.objects.new(name,me))
    if material: me.materials.append(material)
    if smooth: me.shade_smooth()
    return o
def noise_bump(nt,b,scales,strength=.3,dist=.02):
    nx=None
    for sc,w in scales:
        n=nt.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=sc; n.inputs['Detail'].default_value=8
        bp=nt.nodes.new('ShaderNodeBump'); bp.inputs['Strength'].default_value=strength*w; bp.inputs['Distance'].default_value=dist
        tc=nt.nodes.new('ShaderNodeTexCoord'); nt.links.new(tc.outputs['Object'],n.inputs['Vector']); nt.links.new(n.outputs[0],bp.inputs['Height'])
        if nx: nt.links.new(nx.outputs['Normal'],bp.inputs['Normal'])
        nx=bp
    nt.links.new(nx.outputs['Normal'],b.inputs['Normal'])
def backdrop(material,front=-9,back=3.2,r=2.6,top=9,half=14):
    prof=[(front,0)]+[(back-r+r*math.sin(a),r-r*math.cos(a)) for a in [i*math.pi/2/24 for i in range(25)]]+[(back,top)]
    v=[(x,y,z) for x in (-half,half) for y,z in prof]; n=len(prof); return mesh('bg',v,[(i,i+1,n+i+1,n+i) for i in range(n-1)],material,True)
import os
PH=os.path.dirname(os.path.abspath(__file__))+'/textures/'
def img(path,linear=False):
    i=bpy.data.images.load(path,check_existing=True)
    if linear: i.colorspace_settings.name='Non-Color'
    return i
import os
def pic(i,m):
    for e in ('jpg','png'):
        p=f'{PH}{i}/{m}.{e}'
        if os.path.exists(p): return p
def pbr(name,tex,scale=1,box=True,tint=None,rough=1,bump=.5,dist=.02,gain=1,sat=1,rot=(0,0,0),**k):
    "Photo-scanned material laid on by position, so nothing needs unwrapping"
    m,nt,b=mat(name,(.5,.5,.5),.8,0,**k); L=nt.links
    tc=nt.nodes.new('ShaderNodeTexCoord'); mp=nt.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(scale,)*3 if not isinstance(scale,tuple) else scale; mp.inputs['Rotation'].default_value=rot; L.new(tc.outputs['Object'],mp.inputs[0])
    def t(n,lin):
        p=pic(tex,n)
        if not p: return None
        x=nt.nodes.new('ShaderNodeTexImage'); x.image=img(p,lin)
        if box: x.projection='BOX'; x.projection_blend=.25
        L.new(mp.outputs[0],x.inputs[0]); return x
    d=t('Diffuse',False); hs=nt.nodes.new('ShaderNodeHueSaturation'); hs.inputs['Saturation'].default_value=sat; hs.inputs['Value'].default_value=gain; L.new(d.outputs[0],hs.inputs['Color']); c=hs.outputs[0]
    if tint:
        mx=nt.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'; mx.blend_type='MULTIPLY'; mx.inputs[0].default_value=1; L.new(c,mx.inputs[6]); mx.inputs[7].default_value=(*tint,1); c=mx.outputs[2]
    L.new(c,b.inputs['Base Color'])
    r=t('Rough',True)
    if r: mm=nt.nodes.new('ShaderNodeMath'); mm.operation='MULTIPLY'; mm.inputs[1].default_value=rough; mm.use_clamp=True; L.new(r.outputs[0],mm.inputs[0]); L.new(mm.outputs[0],b.inputs['Roughness'])
    h=t('Displacement',True)
    if h: bp=nt.nodes.new('ShaderNodeBump'); bp.inputs['Strength'].default_value=bump; bp.inputs['Distance'].default_value=dist; L.new(h.outputs[0],bp.inputs['Height']); L.new(bp.outputs[0],b.inputs['Normal'])
    return m,nt,b
def bake(o):
    "Apply modifiers and hand back the plain mesh"
    dg=bpy.context.evaluated_depsgraph_get(); me=bpy.data.meshes.new_from_object(o.evaluated_get(dg)); o.modifiers.clear(); o.data=me; return o
def go(out): bpy.context.scene.render.filepath=out; bpy.ops.render.render(write_still=True)
_as={}
def asset(i,only=None):
    "A free model as a reusable group, standing on the ground at its own origin"
    k=(i,only)
    if k in _as: return _as[k]
    p=f'{PH}{i}/{i}.blend'; before=set(bpy.data.images)
    with bpy.data.libraries.load(p,link=False) as (a,b): b.objects=a.objects
    c=bpy.data.collections.new(i+(only or ''))
    for o in b.objects:
        if o and o.type in('MESH','EMPTY','CURVE') and (not only or only in o.name): c.objects.link(o)
    for im in set(bpy.data.images)-before:
        n=os.path.basename(im.filepath.replace('\\','/'))
        for r,_,fs in os.walk(PH+i):
            if n in fs: im.filepath=os.path.join(r,n); im.reload(); break
    _as[k]=c; return c
def size(c):
    bpy.context.view_layer.update(); pts=[o.matrix_world@Vector(v) for o in c.objects if o.type=='MESH' for v in o.bound_box]; return [round(f(p[i] for p in pts),2) for f in(min,max) for i in range(3)] if pts else None
def put(c,loc,rz=0,sc=1,tilt=0):
    e=link(bpy.data.objects.new(c.name,None)); e.instance_type='COLLECTION'; e.instance_collection=c; e.location=loc; e.rotation_euler=(tilt,0,math.radians(rz)); e.scale=(sc,)*3; return e
def sky(light,seen,turn,power=1,tint=(1,1,1),seen_gain=1,seen_turn=None):
    "Lit by the measured sky, with the sharp photo of the same sky behind"
    s=bpy.context.scene; nt=s.world.node_tree; nt.nodes.clear(); L=nt.links; out=nt.nodes.new('ShaderNodeOutputWorld'); mix=nt.nodes.new('ShaderNodeMixShader'); lp=nt.nodes.new('ShaderNodeLightPath'); tc=nt.nodes.new('ShaderNodeTexCoord')
    def env(path,g,tn):
        mp=nt.nodes.new('ShaderNodeMapping'); mp.inputs['Rotation'].default_value=(0,0,math.radians(tn)); L.new(tc.outputs['Generated'],mp.inputs[0]); e=nt.nodes.new('ShaderNodeTexEnvironment'); e.image=img(path); L.new(mp.outputs[0],e.inputs[0]); m=nt.nodes.new('ShaderNodeMix'); m.data_type='RGBA'; m.blend_type='MULTIPLY'; m.inputs[0].default_value=1; L.new(e.outputs[0],m.inputs[6]); m.inputs[7].default_value=(*tint,1); b=nt.nodes.new('ShaderNodeBackground'); L.new(m.outputs[2],b.inputs[0]); b.inputs[1].default_value=g; return b
    L.new(env(light,power,turn).outputs[0],mix.inputs[1]); L.new(env(seen,seen_gain,turn if seen_turn is None else seen_turn).outputs[0],mix.inputs[2]); L.new(lp.outputs['Is Camera Ray'],mix.inputs[0]); L.new(mix.outputs[0],out.inputs[0])
def glow(name,color,power):
    m=bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree; nt.nodes.clear(); e=nt.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value=(*color,1); e.inputs[1].default_value=power; o=nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(e.outputs[0],o.inputs[0]); return m
def lamp(loc,power,color=(1,.62,.30),r=.06):
    l=bpy.data.lights.new('p','POINT'); l.energy=power; l.color=color; l.shadow_soft_size=r; o=link(bpy.data.objects.new('p',l)); o.location=loc; return o
def ball(loc,r,m,seg=16):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg,ring_count=seg//2,radius=r,location=loc); o=bpy.context.object; o.data.materials.append(m); o.data.shade_smooth(); return o
def box(x0,x1,y0,y1,z0,z1,m,bev=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=((x0+x1)/2,(y0+y1)/2,(z0+z1)/2)); o=bpy.context.object; o.scale=(x1-x0,y1-y0,z1-z0); bpy.ops.object.transform_apply(scale=True); o.data.materials.append(m)
    if bev: b=o.modifiers.new('b','BEVEL'); b.width=bev; b.segments=3
    return o
def tube(pts,r,m):
    c=bpy.data.curves.new('t','CURVE'); c.dimensions='3D'; c.bevel_depth=r; c.bevel_resolution=2; sp=c.splines.new('POLY'); sp.points.add(len(pts)-1)
    for i,p in enumerate(pts): sp.points[i].co=(*p,1)
    o=link(bpy.data.objects.new('t',c)); c.materials.append(m); return o
def hills(y,x0,x1,h0,h1,m,seed=0,n=260):
    random.seed(seed); ph=[random.random()*6.28 for _ in range(7)]
    f=lambda x: sum(math.sin(x*k*.013+p)/ (1+i*.8) for i,(k,p) in enumerate(zip((1,2.3,3.9,7.1,13,23,41),ph)))
    xs=[x0+(x1-x0)*i/n for i in range(n+1)]; v=[(x,y,-3) for x in xs]+[(x,y,h0+(h1-h0)*max(0,.5+.28*f(x))) for x in xs]; return mesh('hill',v,[(i,i+1,n+i+2,n+i+1) for i in range(n)],m)
