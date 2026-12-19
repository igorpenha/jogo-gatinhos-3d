#!/usr/bin/env python3
"""Reimporta os .glb gerados e confere objetos, animacoes e dimensoes.
Uso: blender --background --python validate_cats_glb.py -- PASTA_DOS_GLB
Lembrete: no glTF/Godot Y e para cima e a frente do gato e -Z."""
import bpy
import os
import sys
from mathutils import Vector

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
folder = argv[0] if argv else '.'
for name in ('minerva', 'sirius', 'dobe'):
    path = os.path.join(folder, f'{name}.glb')
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    meshes = [o for o in bpy.context.scene.objects
              if o.type == 'MESH' and o.name != 'Icosphere']  # artefato do importador
    arms = [o for o in bpy.context.scene.objects if o.type == 'ARMATURE']
    actions = []
    for act in bpy.data.actions:
        fr = act.frame_range
        actions.append(f'{act.name}({fr[0]:.0f}-{fr[1]:.0f})')
    mins = Vector((1e9,) * 3)
    maxs = Vector((-1e9,) * 3)
    dg = bpy.context.evaluated_depsgraph_get()
    for obj in meshes:
        for vert in obj.data.vertices:
            w = obj.matrix_world @ vert.co
            mins = Vector(map(min, mins, w))
            maxs = Vector(map(max, maxs, w))
    size = maxs - mins
    # focinho = ponto mais frontal; no Blender reimportado frente e -Y
    # (equivalente a -Z no Godot). Mostra min.y p/ conferir a orientacao.
    print(f'[validate] {name}.glb {os.path.getsize(path)/1024:.0f} KB '
          f'meshes={len(meshes)} armatures={len(arms)} '
          f'acoes={sorted(actions)}')
    print(f'[validate]   bbox min={tuple(round(v,3) for v in mins)} '
          f'max={tuple(round(v,3) for v in maxs)} '
          f'tamanho XYZ={tuple(round(v,3) for v in size)}')
print('[validate] OK')
