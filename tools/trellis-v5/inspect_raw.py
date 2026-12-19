import bpy, math, os, sys
from mathutils import Vector
# args: outdir file1 label1 file2 label2 ...
argv=sys.argv[sys.argv.index('--')+1:]
out=argv[0]; os.makedirs(out,exist_ok=True)
pairs=list(zip(argv[1::2],argv[2::2]))
for path,label in pairs:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    meshes=[o for o in bpy.context.scene.objects if o.type=='MESH']
    dg=bpy.context.evaluated_depsgraph_get(); mins=Vector((1e9,)*3); maxs=Vector((-1e9,)*3)
    for o in meshes:
        for v in o.data.vertices:
            w=o.matrix_world@v.co; mins=Vector(map(min,mins,w)); maxs=Vector(map(max,maxs,w))
    size=maxs-mins; center=(mins+maxs)/2
    print(f"INSPECT {label} meshes={len(meshes)} faces={sum(len(o.data.polygons) for o in meshes)} mins={tuple(round(v,3) for v in mins)} maxs={tuple(round(v,3) for v in maxs)} size={tuple(round(v,3) for v in size)}")
    scene=bpy.context.scene
    scene.render.engine='BLENDER_EEVEE'; scene.render.resolution_x=512; scene.render.resolution_y=512
    scene.render.film_transparent=False
    world=bpy.data.worlds.new('w'); scene.world=world; world.use_nodes=True
    world.node_tree.nodes['Background'].inputs[0].default_value=(0.45,0.45,0.45,1)
    world.node_tree.nodes['Background'].inputs[1].default_value=1.0
    ld=bpy.data.lights.new('sun','SUN'); ld.energy=3
    lo=bpy.data.objects.new('sun',ld); scene.collection.objects.link(lo); lo.rotation_euler=(math.radians(50),0,math.radians(25))
    cam=bpy.data.objects.new('cam',bpy.data.cameras.new('cam')); scene.collection.objects.link(cam); scene.camera=cam
    def look(t): cam.rotation_euler=(Vector(t)-cam.location).to_track_quat('-Z','Y').to_euler()
    R=max(size)*2.0
    # Blender: front of glTF model usually faces -Y after import? render 4 sides named by camera position
    for view,ang in [('cam-negY',0),('cam-posX',90),('cam-posY',180),('cam-negX',270)]:
        a=math.radians(ang)
        cam.location=(center.x+R*math.sin(a), center.y-R*math.cos(a), center.z+size.z*0.05)
        look(center)
        scene.render.filepath=os.path.join(out,f'{label}-{view}.png')
        bpy.ops.render.render(write_still=True)
print('INSPECT_OK')
