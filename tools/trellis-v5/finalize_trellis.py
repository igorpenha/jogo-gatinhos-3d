import bpy, math, os, sys
from mathutils import Vector, Matrix
argv=sys.argv[sys.argv.index('--')+1:]
name, SRC_FILE, OUT = argv[0], argv[1], argv[2]
os.makedirs(OUT, exist_ok=True)
TARGET_H = {"minerva":0.63,"sirius":0.61,"dobe":0.65}[name]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC_FILE)
meshes=[o for o in bpy.context.scene.objects if o.type=='MESH']
# keep largest mesh, bake world transform into it, drop helpers/empties
ob=max(meshes,key=lambda o: len(o.data.polygons)); ob.name=name
mw=ob.matrix_world.copy(); ob.parent=None; ob.matrix_world=Matrix.Identity(4)
ob.data.transform(mw); ob.data.update()
for o in list(bpy.context.scene.objects):
    if o is not ob: bpy.data.objects.remove(o,do_unlink=True)
bpy.context.view_layer.update(); bpy.context.view_layer.objects.active=ob; ob.select_set(True)
def bbox(obj):
    bb=[obj.matrix_world @ Vector(c) for c in obj.bound_box]
    return bb
bb=bbox(ob)
h=max(v.z for v in bb)-min(v.z for v in bb)
s=TARGET_H/h
ob.data.transform(Matrix.Scale(s,4))
ob.data.update(); bpy.context.view_layer.update()
bb=bbox(ob)
cx=(min(v.x for v in bb)+max(v.x for v in bb))/2
cy=(min(v.y for v in bb)+max(v.y for v in bb))/2
zmin=min(v.z for v in bb)
ob.data.transform(Matrix.Translation((-cx,-cy,-zmin)))
ob.data.update(); bpy.context.view_layer.update()
bb=bbox(ob)
W=max(v.x for v in bb)-min(v.x for v in bb)
D=max(v.y for v in bb)-min(v.y for v in bb)
H=max(v.z for v in bb)-min(v.z for v in bb)
print(f"DIMS {name} W={W:.3f} D={D:.3f} H={H:.3f} faces={len(ob.data.polygons)}")

# gentle corrective smoothing to round the flat back slab
sm=ob.modifiers.new("smooth","CORRECTIVE_SMOOTH"); sm.factor=0.35; sm.iterations=6
bpy.context.view_layer.objects.active=ob
bpy.ops.object.modifier_apply(modifier=sm.name)
# decimate
target_faces=60000
if len(ob.data.polygons)>target_faces:
    mod=ob.modifiers.new("dec","DECIMATE")
    mod.ratio=target_faces/len(ob.data.polygons)
    mod.use_collapse_triangulate=True
    bpy.context.view_layer.objects.active=ob
    bpy.ops.object.modifier_apply(modifier=mod.name)
# smooth
for p in ob.data.polygons: p.use_smooth=True
print("faces after decimate", len(ob.data.polygons))

# keep original TRELLIS PBR material; just ensure not too glossy/metallic in game light
for mat in ob.data.materials:
    if mat and mat.use_nodes:
        for n in mat.node_tree.nodes:
            if n.type=='BSDF_PRINCIPLED':
                if 'Roughness' in n.inputs and not n.inputs['Roughness'].links:
                    n.inputs['Roughness'].default_value=0.9
                if 'Metallic' in n.inputs and not n.inputs['Metallic'].links:
                    n.inputs['Metallic'].default_value=0.0
print("materials",[m.name if m else None for m in ob.data.materials])

# ---------- armature ----------
# Front assumed -Y (checked in render; flip via env FRONT_FLIP=1 -> rotate mesh 180 Z before rig)
if os.environ.get("FRONT_FLIP")=="1":
    ob.data.transform(Matrix.Rotation(math.pi,4,'Z')); ob.data.update(); bpy.context.view_layer.update()
    print("front flipped")

arm_data=bpy.data.armatures.new(name+"_arm")
arm=bpy.data.objects.new("Armature", arm_data)
bpy.context.scene.collection.objects.link(arm)
bpy.context.view_layer.objects.active=arm
bpy.ops.object.mode_set(mode='EDIT')
# bone: name, head, tail, parent  (all pointing mostly +Z for consistent local axes)
hw=W/2
bones_def=[
 ("root",  (0,0,0.01),        (0,0,0.16*H), None),
 ("hips",  (0,0,0.14*H),      (0,0,0.34*H), "root"),
 ("chest", (0,0,0.34*H),      (0,0,0.58*H), "hips"),
 ("head",  (0,0,0.58*H),      (0,0,0.86*H), "chest"),
 ("ear.L", (-0.42*hw,0,0.86*H), (-0.55*hw,0,1.02*H), "head"),
 ("ear.R", ( 0.42*hw,0,0.86*H), ( 0.55*hw,0,1.02*H), "head"),
 ("arm.L", (-0.52*hw,-0.30*D,0.46*H), (-0.52*hw,-0.30*D,0.62*H), "chest"),
 ("arm.R", ( 0.52*hw,-0.30*D,0.46*H), ( 0.52*hw,-0.30*D,0.62*H), "chest"),
 ("leg.L", (-0.62*hw,0.02*D,0.24*H), (-0.62*hw,0.02*D,0.42*H), "root"),
 ("leg.R", ( 0.62*hw,0.02*D,0.24*H), ( 0.62*hw,0.02*D,0.42*H), "root"),
 ("tail",  (0,0.38*D,0.10*H), (0,0.52*D,0.30*H), "root"),
]
eb={}
for bn,head,tail,parent in bones_def:
    b=arm_data.edit_bones.new(bn); b.head=head; b.tail=tail; b.use_connect=False
    eb[bn]=b
for bn,head,tail,parent in bones_def:
    if parent: eb[bn].parent=eb[parent]
bpy.ops.object.mode_set(mode='OBJECT')

# ---------- weights by region ----------
def sstep(a,b,x):
    t=max(0.0,min(1.0,(x-a)/(b-a))); return t*t*(3-2*t)
def gauss(x,mu,sig): return math.exp(-((x-mu)**2)/(2*sig*sig))
groups={bn: ob.vertex_groups.new(name=bn) for bn,_,_,_ in bones_def}
for v in ob.data.vertices:
    x,y,z=v.co.x, v.co.y, v.co.z
    hn=z/H; xn=x/max(hw,1e-6); yn=y/max(D/2,1e-6)  # front yn negative
    w={}
    w["head"]=sstep(0.60,0.72,hn)
    w["ear.L"]=sstep(0.86,0.94,hn)*sstep(-0.15,-0.55,xn) if xn<0 else 0
    w["ear.R"]=sstep(0.86,0.94,hn)*sstep(0.15,0.55,xn) if xn>0 else 0
    front=sstep(0.05,-0.45,yn)
    arm_zone=front*sstep(0.62,0.45,hn)*(1-sstep(0.02,0.10,hn)*0.0)
    w["arm.L"]=arm_zone*sstep(-0.05,-0.45,xn) if xn<0 else 0
    w["arm.R"]=arm_zone*sstep(0.05,0.45,xn) if xn>0 else 0
    leg_zone=sstep(0.34,0.20,hn)*sstep(-0.55,0.1,yn)
    w["leg.L"]=leg_zone*sstep(-0.25,-0.7,xn) if xn<0 else 0
    w["leg.R"]=leg_zone*sstep(0.25,0.7,xn) if xn>0 else 0
    w["tail"]=sstep(0.45,0.85,yn)*sstep(0.42,0.22,hn)
    w["chest"]=gauss(hn,0.46,0.17)*(1-w["head"])
    w["hips"]=gauss(hn,0.24,0.15)
    w["root"]=0.18
    # head/ears dominate top
    if hn>0.72:
        for k in ("chest","hips","arm.L","arm.R","leg.L","leg.R","tail"): w[k]*=0.05
    items=sorted([(k,val) for k,val in w.items() if val>0.01], key=lambda kv:-kv[1])[:4]
    tot=sum(val for _,val in items) or 1.0
    for k,val in items:
        groups[k].add([v.index], val/tot, 'REPLACE')
mod=ob.modifiers.new("Armature","ARMATURE"); mod.object=arm
ob.parent=arm

# ---------- animations ----------
scene=bpy.context.scene
scene.render.fps=24
def key(bone, frame, rot=(0,0,0), loc=(0,0,0), scale=(1,1,1)):
    pb=arm.pose.bones[bone]
    pb.rotation_mode='XYZ'
    pb.rotation_euler=(math.radians(rot[0]),math.radians(rot[1]),math.radians(rot[2]))
    pb.location=loc; pb.scale=scale
    pb.keyframe_insert("rotation_euler",frame=frame)
    pb.keyframe_insert("location",frame=frame)
    pb.keyframe_insert("scale",frame=frame)
def reset_pose():
    for pb in arm.pose.bones:
        pb.rotation_mode='XYZ'; pb.rotation_euler=(0,0,0); pb.location=(0,0,0); pb.scale=(1,1,1)
def make_action(aname, frames, fn):
    reset_pose()
    act=bpy.data.actions.new(aname)
    arm.animation_data_create(); arm.animation_data.action=act
    for f in frames: fn(f)
    return act

# idle 48f loop
def idle_fn(f):
    t=(f-1)/48*2*math.pi
    key("root",f,rot=(0,0,1.2*math.sin(t)),loc=(0,0,0.004*math.sin(2*t)))
    key("chest",f,scale=(1+0.015*math.sin(2*t),1+0.015*math.sin(2*t),1))
    key("head",f,rot=(2*math.sin(2*t),0,3*math.sin(t)))
    key("ear.L",f,rot=(0,0,4*max(0,math.sin(3*t))))
    key("ear.R",f,rot=(0,0,-4*max(0,math.sin(3*t+1))))
    key("tail",f,rot=(0,0,10*math.sin(t)))
    key("arm.L",f); key("arm.R",f); key("leg.L",f); key("leg.R",f); key("hips",f)
make_action("idle",[1,13,25,37,49],idle_fn)
# walk 24f: waddle-hop
def walk_fn(f):
    t=(f-1)/24*2*math.pi
    key("root",f,rot=(6,0,7*math.sin(t)),loc=(0,0,0.028*abs(math.sin(t))))
    key("hips",f,rot=(0,0,-4*math.sin(t)))
    key("chest",f,rot=(0,0,3*math.sin(t)))
    key("head",f,rot=(-4+3*math.sin(2*t),0,-4*math.sin(t)))
    key("arm.L",f,rot=(20*math.sin(t),0,4))
    key("arm.R",f,rot=(-20*math.sin(t),0,-4))
    key("leg.L",f,rot=(14*math.sin(t+0.6),0,0))
    key("leg.R",f,rot=(-14*math.sin(t+0.6),0,0))
    key("ear.L",f,rot=(-6+3*math.sin(2*t),0,0)); key("ear.R",f,rot=(-6-3*math.sin(2*t),0,0))
    key("tail",f,rot=(0,0,14*math.sin(t)))
make_action("walk",[1,7,13,19,25],walk_fn)
# run 18f: bigger hops
def run_fn(f):
    t=(f-1)/18*2*math.pi
    key("root",f,rot=(13,0,6*math.sin(t)),loc=(0,0,0.055*abs(math.sin(t))))
    key("hips",f,rot=(0,0,-4*math.sin(t)))
    key("chest",f,rot=(4,0,3*math.sin(t)))
    key("head",f,rot=(-8+4*math.sin(2*t),0,-3*math.sin(t)))
    key("arm.L",f,rot=(34*math.sin(t),0,6))
    key("arm.R",f,rot=(-34*math.sin(t),0,-6))
    key("leg.L",f,rot=(24*math.sin(t+0.6),0,0))
    key("leg.R",f,rot=(-24*math.sin(t+0.6),0,0))
    key("ear.L",f,rot=(-16,0,0)); key("ear.R",f,rot=(-16,0,0))
    key("tail",f,rot=(-10,0,16*math.sin(t)))
make_action("run",[1,6,10,15,19],run_fn)
# jump 20f: crouch -> stretch -> tuck -> land
def jump_fn(f):
    poses={1:(0,0,0,0),5:(-4,-0.03,18,10),9:(6,0.05,-30,-14),13:(4,0.03,-18,-8),17:(-5,-0.025,16,8),20:(0,0,0,0)}
    pitch,z,armr,legr=poses[f]
    key("root",f,rot=(pitch,0,0),loc=(0,0,z),scale=(1,1,1-0.10 if f in (5,17) else (1.07 if f==9 else 1)))
    key("head",f,rot=(-pitch*0.7,0,0))
    key("arm.L",f,rot=(armr,0,10)); key("arm.R",f,rot=(armr,0,-10))
    key("leg.L",f,rot=(legr,0,0)); key("leg.R",f,rot=(legr,0,0))
    key("ear.L",f,rot=(-14 if f in (9,13) else 0,0,0)); key("ear.R",f,rot=(-14 if f in (9,13) else 0,0,0))
    key("tail",f,rot=(-12 if f in (9,13) else 0,0,0))
    key("chest",f); key("hips",f)
make_action("jump",[1,5,9,13,17,20],jump_fn)

# push actions to NLA so glTF exports all
arm.animation_data.action=None
for aname in ("idle","walk","run","jump"):
    track=arm.animation_data.nla_tracks.new(); track.name=aname
    strip=track.strips.new(aname,1,bpy.data.actions[aname])
reset_pose()
for track in arm.animation_data.nla_tracks: track.mute=True
scene.frame_set(1)
bpy.context.view_layer.update()

# ---------- render check ----------
scene.render.engine='BLENDER_EEVEE'
scene.render.resolution_x=640; scene.render.resolution_y=640
world=bpy.data.worlds.new("w"); scene.world=world; world.use_nodes=True
world.node_tree.nodes["Background"].inputs[0].default_value=(0.5,0.5,0.5,1)
world.node_tree.nodes["Background"].inputs[1].default_value=0.9
ld=bpy.data.lights.new("sun",'SUN'); ld.energy=2.6
lo=bpy.data.objects.new("sun",ld); scene.collection.objects.link(lo); lo.rotation_euler=(math.radians(50),0,math.radians(25))
cam=bpy.data.objects.new("cam",bpy.data.cameras.new("cam")); scene.collection.objects.link(cam); scene.camera=cam
def look_at(obj,target): obj.rotation_euler=(Vector(target)-obj.location).to_track_quat('-Z','Y').to_euler()
rdir=os.path.join(OUT,"renders"); os.makedirs(rdir,exist_ok=True)
for label,ang in [("front",0),("threeq",35),("side",90),("back",180)]:
    r=H*2.1; a=math.radians(ang)
    cam.location=(r*math.sin(a),-r*math.cos(a),H*0.60); look_at(cam,(0,0,H*0.47))
    scene.render.filepath=os.path.join(rdir,f"{name}-{label}.png")
    bpy.ops.render.render(write_still=True)

# remove render helpers before export
for o in (cam,lo): bpy.data.objects.remove(o,do_unlink=True)
bpy.ops.object.select_all(action='DESELECT')
ob.select_set(True); arm.select_set(True)
bpy.context.view_layer.objects.active=arm
out_glb=os.path.join(OUT,f"{name}.glb")
bpy.ops.export_scene.gltf(filepath=out_glb, export_format='GLB', use_selection=True,
    export_apply=True, export_animations=True, export_nla_strips=True,
    export_image_format='AUTO', export_yup=True)
print("EXPORT_OK",out_glb,os.path.getsize(out_glb))
