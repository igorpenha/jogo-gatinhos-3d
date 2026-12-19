#!/usr/bin/env python3
"""
Gera os tres gatinhos cartoon do Jogo dos Gatinhos 3D (Minerva, Sirius, Dobe)
no Blender, de forma 100% procedural (sem primitivas cruas: malhas parametricas
deformadas, smooth shading, textura de pelagem gerada e embutida no .glb).

Uso:
  blender --background --python make_cats_blender.py -- [--out PASTA]

Saidas (em PASTA, padrao: ../assets/models relativo a este script):
  minerva.glb / sirius.glb / dobe.glb   (rig + idle/walk/run/jump embutidos)
  cats.blend                            (os tres lado a lado + estudio)
  v3-gatos-blender.png                  (render dos tres)

Convencoes:
  - Blender: Z para cima, gato olhando para +Y, origem no chao entre as patas.
  - O exportador glTF (Y-up) converte +Y do Blender para -Z no glTF/Godot,
    ou seja: no Godot o gato olha para -Z (frente padrao do Godot), Y para cima.
  - Escala em metros: ~0.56 m ate a ponta das orelhas, ~0.72 m de comprimento
    (focinho ate a ponta do rabo curvado).
  - Animacoes (24 fps): idle 2.0s loop, walk 1.0s loop, run ~0.67s loop,
    jump ~0.63s (crouch -> launch -> tuck -> land squash).
"""
import bpy
import math
import os
import sys
from mathutils import Matrix, Vector

FPS = 24
SCALE = 0.92   # escala final: ~0.56 m de altura, ~0.74 m de comprimento

# ---------------------------------------------------------------- utilidades

def srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

def lin(rgb):
    return tuple(srgb_to_linear(c) for c in rgb) + (1.0,)

def hex_rgb(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))

def smoothstep(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)

def hash_noise(x, y):
    n = math.sin(x * 127.1 + y * 311.7) * 43758.5453
    return n - math.floor(n)

# ---------------------------------------------------------------- texturas

def make_fur_texture(name, base_hex, stripe_hex=None, blotch_hex=None,
                     stripe_freq=7.0, stripe_strength=0.85):
    """Textura de pelagem 512x512: listras (tigrado) variam ao longo de U;
    cada peca recebe UVs projetadas no eixo certo (ver set_uv_axis)."""
    size = 1024
    img = bpy.data.images.new(name, size, size, alpha=False)
    img.colorspace_settings.name = 'sRGB'
    base = hex_rgb(base_hex)
    stripe = hex_rgb(stripe_hex) if stripe_hex else base
    blotch = hex_rgb(blotch_hex) if blotch_hex else base
    px = [0.0] * (size * size * 4)
    for j in range(size):
        v = j / size
        for i in range(size):
            u = i / size
            # manchas suaves de pelagem
            bl = 0.5 + 0.5 * math.sin(u * 9.0 + math.sin(v * 7.0) * 2.0) \
                 * math.sin(v * 11.0 + math.sin(u * 5.0) * 2.0)
            bl = smoothstep(0.55, 0.95, bl) * 0.35
            r = base[0] + (blotch[0] - base[0]) * bl
            g = base[1] + (blotch[1] - base[1]) * bl
            b = base[2] + (blotch[2] - base[2]) * bl
            if stripe_hex:
                wob = 0.35 * math.sin(v * 12.0 + math.sin(u * 20.0) * 1.5) \
                      + 0.15 * math.sin(v * 31.0)
                s = math.sin((u * stripe_freq + wob * 0.12) * math.tau)
                mask = smoothstep(0.42, 0.85, s) * stripe_strength
                # listras mais finas secundarias
                s2 = math.sin((u * stripe_freq * 2.7 + wob * 0.2) * math.tau + 1.3)
                mask = max(mask, smoothstep(0.55, 0.95, s2) * stripe_strength * 0.45)
                r += (stripe[0] - r) * mask
                g += (stripe[1] - g) * mask
                b += (stripe[2] - b) * mask
            # grao de pelo
            strand = math.sin(i * 2.7 + math.sin(j * 0.05) * 3.0 + hash_noise(i//2, j//24) * 6.0)
            n = (hash_noise(i, j) - 0.5) * 0.07 \
                + (hash_noise(i // 2, j // 18) - 0.5) * 0.06 \
                + strand * 0.018
            k = (j * size + i) * 4
            px[k] = max(0.0, min(1.0, r + n))
            px[k + 1] = max(0.0, min(1.0, g + n))
            px[k + 2] = max(0.0, min(1.0, b + n))
            px[k + 3] = 1.0
    img.pixels = px
    img.pack()
    return img

def make_material(name, color_hex=None, texture=None, roughness=0.92,
                  emission_hex=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes['Principled BSDF']
    bsdf.inputs['Roughness'].default_value = roughness
    if 'Specular IOR Level' in bsdf.inputs:
        bsdf.inputs['Specular IOR Level'].default_value = 0.35
    if texture is not None:
        tex = mat.node_tree.nodes.new('ShaderNodeTexImage')
        tex.image = texture
        tex.interpolation = 'Linear'
        mat.node_tree.links.new(tex.outputs['Color'],
                                bsdf.inputs['Base Color'])
    elif color_hex:
        bsdf.inputs['Base Color'].default_value = lin(hex_rgb(color_hex))
    if emission_hex:
        for key in ('Emission Color', 'Emission'):
            if key in bsdf.inputs:
                bsdf.inputs[key].default_value = lin(hex_rgb(emission_hex))
                break
        if 'Emission Strength' in bsdf.inputs:
            bsdf.inputs['Emission Strength'].default_value = emission_strength
    return mat

# ---------------------------------------------------------------- geometria
# Acumulador de geometria parametrica: elipsoides deformados, tubos afilados,
# orelhas (cone achatado curvado). Tudo smooth, com UV esferica/projetada.

class Geo:
    def __init__(self):
        self.verts = []
        self.faces = []
        self.uvs = []          # por vertice (convertido p/ loops depois)

    def _add(self, verts, faces, uvs):
        base = len(self.verts)
        self.verts.extend(verts)
        self.uvs.extend(uvs)
        self.faces.extend(tuple(base + i for i in f) for f in faces)

    def ellipsoid(self, center, radii, deform=None, seg=40, rings=28,
                  rot_z=0.0, rot_x=0.0):
        """Esfera parametrica escalada e deformada (deform recebe ponto local
        normalizado (-1..1) e devolve o ponto ajustado)."""
        verts, uvs, faces = [], [], []
        cz, sz = math.cos(rot_z), math.sin(rot_z)
        cx, sx = math.cos(rot_x), math.sin(rot_x)
        for j in range(rings + 1):
            phi = math.pi * j / rings            # 0 topo .. pi base
            for i in range(seg + 1):
                th = math.tau * i / seg
                p = Vector((math.sin(phi) * math.cos(th),
                            math.sin(phi) * math.sin(th),
                            math.cos(phi)))
                if deform:
                    p = deform(p)
                v = Vector((p.x * radii[0], p.y * radii[1], p.z * radii[2]))
                v = Vector((v.x, v.y * cx - v.z * sx, v.y * sx + v.z * cx))
                v = Vector((v.x * cz - v.y * sz, v.x * sz + v.y * cz, v.z))
                verts.append(tuple(v + Vector(center)))
                uvs.append((i / seg, 1.0 - j / rings))
        for j in range(rings):
            for i in range(seg):
                a = j * (seg + 1) + i
                b = a + 1
                c = a + seg + 1
                d = c + 1
                faces.append((a, c, d, b))
        self._add(verts, faces, uvs)
        return self

    def tube(self, points, radii, seg=20, cap_start=True, cap_end=True,
             flatten=1.0):
        """Tubo suave ao longo de pontos (rabo, bigodes, boca, pernas)."""
        pts = [Vector(p) for p in points]
        verts, uvs, faces = [], [], []
        # frames paralelos simples
        tangent = (pts[1] - pts[0]).normalized()
        normal = Vector((1, 0, 0))
        if abs(tangent.dot(normal)) > 0.9:
            normal = Vector((0, 1, 0))
        normal = (normal - tangent * normal.dot(tangent)).normalized()
        total = len(pts)
        for idx, p in enumerate(pts):
            if idx < total - 1:
                tangent = (pts[idx + 1] - p).normalized()
            normal = (normal - tangent * normal.dot(tangent)).normalized()
            binormal = tangent.cross(normal)
            r = radii[idx]
            for i in range(seg + 1):
                th = math.tau * i / seg
                off = (normal * math.cos(th) + binormal * math.sin(th)) * r
                off.z *= flatten
                verts.append(tuple(p + off))
                uvs.append((idx / max(1, total - 1), i / seg))
        for j in range(total - 1):
            for i in range(seg):
                a = j * (seg + 1) + i
                faces.append((a, a + seg + 1, a + seg + 2, a + 1))
        def cap(center, ring_start, flip):
            ci = len(verts)
            verts.append(tuple(center))
            uvs.append((0.5, 0.5))
            for i in range(seg):
                a = ring_start + i
                faces.append((ci, a + 1, a) if flip else (ci, a, a + 1))
        if cap_start:
            cap(pts[0] - (pts[1] - pts[0]).normalized() * radii[0] * 0.7, 0, True)
        if cap_end:
            cap(pts[-1] + (pts[-1] - pts[-2]).normalized() * radii[-1] * 0.9,
                (total - 1) * (seg + 1), False)
        self._add(verts, faces, uvs)
        return self

    def ear(self, base_center, width, height, thick, side=1, tilt=0.32,
            lean_back=0.18, scale=1.0):
        """Orelha: cone achatado de perfil arredondado, ponta levemente curvada."""
        seg, rings = 28, 14
        verts, uvs, faces = [], [], []
        bc = Vector(base_center)
        for j in range(rings + 1):
            t = j / rings
            # perfil: larga na base, afila com barriga, ponta suave
            prof = (1.0 - t) ** 0.62 * (0.72 + 0.28 * math.sin(math.pi * min(1.0, t * 1.6)))
            prof *= (1.0 - smoothstep(0.88, 1.0, t) * 0.85)
            w = width * 0.5 * prof * scale
            th_ = thick * 0.5 * prof * scale
            z = height * t * scale
            # curvatura: ponta inclina para fora e um pouco para tras
            xo = side * tilt * height * t * t * scale
            yo = -lean_back * height * t * t * scale
            for i in range(seg + 1):
                a = math.tau * i / seg
                x = math.cos(a) * w
                y = math.sin(a) * th_
                # frente da orelha levemente concava
                if y > 0:
                    y *= 0.55
                verts.append((bc.x + x + xo, bc.y + y + yo, bc.z + z))
                uvs.append((i / seg, t))
        for j in range(rings):
            for i in range(seg):
                a = j * (seg + 1) + i
                faces.append((a, a + seg + 1, a + seg + 2, a + 1))
        self._add(verts, faces, uvs)
        return self

    def build_object(self, name, material, collection, uv_axis=None,
                     uv_scale=3.0):
        self.verts = [tuple(c * SCALE for c in v) for v in self.verts]
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.verts, [], self.faces)
        mesh.update()
        if uv_axis is not None:
            # UV projetada: U varia ao longo do eixo escolhido (listras
            # perpendiculares a esse eixo), V ao longo de outro eixo.
            ax, ay = uv_axis
            uvs = [(v[ax] * uv_scale + 0.5, v[ay] * uv_scale + 0.5)
                   for v in self.verts]
        else:
            uvs = self.uvs
        uv_layer = mesh.uv_layers.new(name='UVMap')
        for loop in mesh.loops:
            uv_layer.data[loop.index].uv = uvs[loop.vertex_index]
        for poly in mesh.polygons:
            poly.use_smooth = True
        if material:
            mesh.materials.append(material)
        obj = bpy.data.objects.new(name, mesh)
        collection.objects.link(obj)
        return obj

# ---------------------------------------------------------------- configs

CATS = {
    'minerva': dict(
        label='Minerva',
        fur_tex=dict(base_hex='#b9b2ac', stripe_hex='#9c948e',
                     blotch_hex='#c9c2bb', stripe_freq=5.0,
                     stripe_strength=0.28),
        fur_solid='#b9b2ac', accent='#a8a19b', belly='#f5f0e9',
        muzzle='#ece6db', paw='#f5f0e9', nose='#b0705f',
        inner_ear='#ebc0bc', iris='#6d879e', whisker='#ffffff',
        width=0.92, belly_sag=0.008, cheek=0.92, tail_r=0.036,
        leg_len=1.05, ear_accent=False, tail_accent=False,
    ),
    'sirius': dict(
        label='Sirius',
        fur_tex=dict(base_hex='#2b2726', blotch_hex='#4a423e'),
        fur_solid='#2b2726', accent='#201d1c', belly='#2b2726',
        muzzle='#2b2726', paw='#2b2726', nose='#1c1a1a',
        inner_ear='#4e3833', iris='#a3ad55', whisker='#e8e8e8',
        width=1.22, belly_sag=0.040, cheek=1.18, tail_r=0.050,
        leg_len=0.90, ear_accent=False, tail_accent=False,
    ),
    'dobe': dict(
        label='Dobe',
        fur_tex=dict(base_hex='#a8a29c', stripe_hex='#5c5651',
                     blotch_hex='#bab3ac', stripe_freq=6.8,
                     stripe_strength=0.72),
        fur_solid='#a8a29c', accent='#8a847e', belly='#f2ede4',
        muzzle='#e6e0d4', paw='#b4aea7', nose='#a96a52',
        inner_ear='#e7b7a6', iris='#86a068', whisker='#ffffff',
        width=1.0, belly_sag=0.014, cheek=1.0, tail_r=0.040,
        leg_len=1.0, ear_accent=False, tail_accent=False,
    ),
}

# ---------------------------------------------------------------- construcao

def build_cat(key, cfg, collection, offset_x=0.0, yaw=0.0):
    """Constroi um gato (malhas + armature). Retorna (armature, objetos)."""
    W = cfg['width']
    mats = {}
    tex = make_fur_texture(f'{key}_fur', **cfg['fur_tex'])
    mats['fur'] = make_material(f'{key}_fur', texture=tex, roughness=0.94)
    mats['accent'] = make_material(f'{key}_accent', cfg['accent'], roughness=0.94)
    mats['belly'] = make_material(f'{key}_belly', cfg['belly'], roughness=0.95)
    mats['muzzle'] = make_material(f'{key}_muzzle', cfg['muzzle'], roughness=0.95)
    mats['paw'] = make_material(f'{key}_paw', cfg['paw'], roughness=0.95)
    mats['nose'] = make_material(f'{key}_nose', cfg['nose'], roughness=0.35)
    mats['inner_ear'] = make_material(f'{key}_inner_ear', cfg['inner_ear'],
                                      roughness=0.7)
    mats['eye_white'] = make_material(f'{key}_eye_white', '#2a2422',
                                      roughness=0.18)
    mats['iris'] = make_material(f'{key}_iris', cfg['iris'], roughness=0.32)
    mats['pupil'] = make_material(f'{key}_pupil', '#0d0d10', roughness=0.12)
    mats['highlight'] = make_material(f'{key}_highlight', '#ffffff',
                                      roughness=0.1, emission_hex='#ffffff',
                                      emission_strength=0.55)
    mats['mouth'] = make_material(f'{key}_mouth', '#7a5a58', roughness=0.7)
    mats['whisker'] = make_material(f'{key}_whisker', cfg['whisker'],
                                    roughness=0.55)
    mats['lid'] = make_material(f'{key}_lid', cfg['fur_solid'], roughness=0.94)

    parts = []   # (objeto, nome_do_osso)

    def add(name, geo, mat, bone, uv_axis=None, uv_scale=3.0):
        obj = geo.build_object(f'{key}_{name}', mats[mat], collection,
                               uv_axis=uv_axis, uv_scale=uv_scale)
        parts.append((obj, bone))
        return obj

    # ----- corpo: elipsoide deformado (peito estreito, quadril largo,
    #       barriga que cede, costas levemente arqueadas)
    sag = cfg['belly_sag']
    def body_deform(p):
        p = p.copy()
        front = smoothstep(-0.2, 1.0, p.y)          # 1 no peito
        p.x *= 1.0 - 0.16 * front + 0.05 * smoothstep(0.0, -1.0, p.y)
        if p.z < 0:                                  # barriga
            p.z -= sag * 6.0 * (1 - p.y * p.y) * (-p.z)
            p.x *= 1.0 + sag * 2.2 * (-p.z)
        if p.z > 0:                                  # costas
            p.z += 0.05 * math.sin((p.y + 1) * math.pi * 0.5) * p.z
        return p
    g = Geo().ellipsoid((0, -0.02, 0.285), (0.142 * W, 0.245, 0.132),
                        deform=body_deform, seg=48, rings=34)
    add('body', g, 'fur', 'body', uv_axis=(1, 2), uv_scale=2.6)

    # peito/barriga clara (pelucia): elipsoide achatado colado na frente-baixo
    g = Geo().ellipsoid((0, 0.045, 0.275), (0.100 * W, 0.155, 0.098),
                        deform=lambda p: Vector((p.x, p.y, p.z - 0.10 * max(0.0, -p.z))),
                        seg=36, rings=26)
    add('chest', g, 'belly', 'body', uv_axis=(1, 2), uv_scale=2.6)

    # pescoco / juba de pelo ligando cabeca e corpo
    g = Geo().ellipsoid((0, 0.175, 0.350), (0.108 * W, 0.100, 0.100),
                        seg=36, rings=26)
    add('neck', g, 'fur', 'body', uv_axis=(1, 2), uv_scale=2.6)

    # ----- cabeca grande cartoon: bochechas largas, testa arredondada,
    #       rosto levemente achatado na frente
    HC = Vector((0, 0.260, 0.415))     # centro da cabeca
    def head_deform(p):
        p = p.copy()
        cheek = smoothstep(0.35, -0.55, p.z) * (1 - abs(p.y) * 0.35)
        p.x *= 1.0 + 0.10 * cheek * cfg['cheek']
        if p.y > 0.55:                  # achata o rosto
            p.y = 0.55 + (p.y - 0.55) * 0.62
        if p.z < -0.55:                 # queixo menor
            p.x *= 1.0 - 0.18 * smoothstep(-0.55, -1.0, p.z)
        return p
    g = Geo().ellipsoid(tuple(HC), (0.142, 0.122, 0.122),
                        deform=head_deform, seg=48, rings=34)
    add('head', g, 'fur', 'head', uv_axis=(0, 2), uv_scale=3.4)

    # bochechas fofas laterais (tufo de pelo)
    for side, sname in ((-1, 'L'), (1, 'R')):
        g = Geo().ellipsoid((side * 0.118, 0.235, 0.365),
                            (0.058 * cfg['cheek'], 0.070, 0.076),
                            deform=lambda p: Vector((p.x, p.y,
                                                     p.z - 0.22 * max(0.0, -p.z) * (1 - abs(p.x)))),
                            seg=30, rings=22)
        add(f'cheek_{sname}', g, 'fur', 'head', uv_axis=(0, 2), uv_scale=3.4)

    # focinho: duas almofadinhas + queixo
    for side, sname in ((-1, 'L'), (1, 'R')):
        g = Geo().ellipsoid((side * 0.033, 0.356, 0.368), (0.036, 0.028, 0.029),
                            seg=30, rings=22)
        add(f'muzzle_{sname}', g, 'muzzle', 'head')
    g = Geo().ellipsoid((0, 0.348, 0.338), (0.029, 0.026, 0.022),
                        seg=26, rings=18)
    add('chin', g, 'muzzle', 'head')

    # nariz: triangulo arredondado (esfera achatada e afilada embaixo)
    def nose_deform(p):
        p = p.copy()
        if p.z < 0:
            p.x *= 1.0 - 0.55 * (-p.z)
        return p
    g = Geo().ellipsoid((0, 0.388, 0.395), (0.017, 0.011, 0.012),
                        deform=nose_deform, seg=26, rings=18)
    add('nose', g, 'nose', 'head')

    # boca: dois arcos (omega de gato) sob o nariz
    for side, sname in ((-1, 'L'), (1, 'R')):
        pts = []
        for i in range(9):
            t = i / 8
            ang = math.pi * (0.05 + 0.95 * t)
            pts.append((side * (0.003 + 0.024 * math.sin(ang * 0.72)),
                        0.390 - 0.007 * math.sin(ang),
                        0.376 - 0.013 * math.sin(ang) + 0.003 * t))
        g = Geo().tube(pts, [0.0017] * len(pts), seg=8)
        add(f'mouth_{sname}', g, 'mouth', 'head')
    # linhazinha vertical nariz-boca
    g = Geo().tube([(0, 0.391, 0.379), (0, 0.390, 0.372), (0, 0.387, 0.366)],
                   [0.0024] * 3, seg=8)
    add('mouth_center', g, 'mouth', 'head')

    # ----- olhos grandes expressivos: branco + iris + pupila + brilho + palpebra
    for side, sname in ((-1, 'L'), (1, 'R')):
        ex, ey, ez = side * 0.060, 0.360, 0.445
        g = Geo().ellipsoid((ex, ey, ez), (0.027, 0.017, 0.033),
                            seg=34, rings=26, rot_z=side * -0.10)
        add(f'eye_white_{sname}', g, 'eye_white', 'head')
        g = Geo().ellipsoid((ex + side * 0.001, ey + 0.012, ez),
                            (0.023, 0.012, 0.029), seg=30, rings=22,
                            rot_z=side * -0.10)
        add(f'iris_{sname}', g, 'iris', 'head')
        g = Geo().ellipsoid((ex + side * 0.001, ey + 0.022, ez),
                            (0.011, 0.008, 0.016), seg=22, rings=16)
        add(f'pupil_{sname}', g, 'pupil', 'head')
        g = Geo().ellipsoid((ex - side * 0.007, ey + 0.023, ez + 0.011),
                            (0.006, 0.004, 0.006), seg=16, rings=12)
        add(f'highlight_{sname}', g, 'highlight', 'head')
        g = Geo().ellipsoid((ex + side * 0.009, ey + 0.022, ez - 0.013),
                            (0.0035, 0.0025, 0.0035), seg=12, rings=10)
        add(f'highlight2_{sname}', g, 'highlight', 'head')
        # delineado: arco escuro ao redor do olho
        pts = []
        for i in range(25):
            a = math.tau * i / 24
            pts.append((ex + 0.0295 * math.cos(a) + side * 0.004 * math.sin(a),
                        ey + 0.0145,
                        ez + 0.0355 * math.sin(a)))
        g = Geo().tube(pts, [0.0021] * len(pts), seg=8,
                       cap_start=False, cap_end=False)
        add(f'eyeliner_{sname}', g, 'pupil', 'head')
        # palpebra superior: calota de pelagem sobre o topo do olho
        def lid_deform(p, side=side):
            p = p.copy()
            p.z = max(p.z, -0.15)          # corta a parte de baixo
            return p
        g = Geo().ellipsoid((ex, ey - 0.003, ez + 0.012), (0.037, 0.021, 0.044),
                            deform=lid_deform, seg=30, rings=20,
                            rot_z=side * -0.10)
        add(f'lid_{sname}', g, 'fur', 'head', uv_axis=(0, 2), uv_scale=3.4)

    # ----- orelhas com interior rosa
    for side, sname in ((-1, 'L'), (1, 'R')):
        base = (side * 0.088, 0.240, 0.505)
        g = Geo().ear(base, width=0.100, height=0.106, thick=0.036, side=side, tilt=0.16)
        add(f'ear_{sname}', g, 'accent' if cfg['ear_accent'] else 'fur',
            f'ear.{sname}', uv_axis=(0, 2), uv_scale=3.4)
        g = Geo().ear((side * 0.088, 0.250, 0.508), width=0.034, height=0.058,
                      thick=0.020, side=side, tilt=0.30)
        add(f'inner_ear_{sname}', g, 'inner_ear', f'ear.{sname}')

    # ----- bigodes
    for side, sname in ((-1, 'L'), (1, 'R')):
        for i, (dz, droop, spread) in enumerate(
                [(0.012, 0.010, 0.125), (0.0, 0.026, 0.140), (-0.013, 0.044, 0.125)]):
            x0, y0, z0 = side * 0.045, 0.378, 0.372 + dz
            pts = [(x0, y0, z0),
                   (x0 + side * spread * 0.45, y0 + 0.028, z0 - droop * 0.35),
                   (x0 + side * spread * 0.8, y0 + 0.034, z0 - droop * 0.75),
                   (x0 + side * spread, y0 + 0.030, z0 - droop)]
            g = Geo().tube(pts, [0.0013, 0.0011, 0.0009, 0.0006], seg=6)
            add(f'whisker_{sname}{i}', g, 'whisker', 'head')

    # ----- pernas: tubo afilado levemente curvado + pezinho com dedinhos
    LL = cfg['leg_len']
    leg_defs = [
        ('FL', -0.092 * W, 0.125, True), ('FR', 0.092 * W, 0.125, True),
        ('BL', -0.105 * W, -0.140, False), ('BR', 0.105 * W, -0.140, False),
    ]
    for lname, lx, ly, front in leg_defs:
        top_z = 0.255 if front else 0.265
        pts = [(lx, ly, top_z),
               (lx * 1.02, ly + (0.004 if front else -0.010), 0.165),
               (lx, ly + (0.006 if front else 0.002), 0.085),
               (lx, ly + 0.008, 0.038)]
        radii = [0.054, 0.046, 0.038, 0.035] if front else \
                [0.060, 0.052, 0.041, 0.037]
        if not front:
            radii = [r * (1.05 * W) for r in radii]
        g = Geo().tube(pts, radii, seg=24)
        add(f'leg_{lname}', g, 'fur', f'leg.{lname}',
            uv_axis=(2, 0), uv_scale=4.2)
        if front:
            g = Geo().ellipsoid((lx, ly, 0.245), (0.056 * W, 0.072, 0.085),
                                seg=28, rings=20)
            add(f'shoulder_{lname}', g, 'fur', f'leg.{lname}',
                uv_axis=(1, 2), uv_scale=2.6)
        if not front:
            # coxa/haunch arredondada
            g = Geo().ellipsoid((lx * 1.08, ly - 0.015, 0.225),
                                (0.058 * W, 0.095, 0.108),
                                deform=lambda p: Vector((p.x, p.y,
                                                         p.z - 0.15 * max(0.0, -p.z))),
                                seg=34, rings=26)
            add(f'thigh_{lname}', g, 'fur', f'leg.{lname}',
                uv_axis=(1, 2), uv_scale=2.6)
        # pezinho oval + 3 dedinhos
        g = Geo()
        g.ellipsoid((lx, ly + 0.028, 0.030), (0.044, 0.058, 0.032),
                    seg=28, rings=20)
        for dx in (-0.024, 0.0, 0.024):
            g.ellipsoid((lx + dx, ly + 0.072, 0.026), (0.0155, 0.020, 0.021),
                        seg=18, rings=14)
        add(f'paw_{lname}', g, 'paw', f'leg.{lname}')

    # ----- rabo curvo afilado em 3 segmentos (p/ rig)
    tr = cfg['tail_r']
    tail_pts = [(0, -0.185, 0.320), (0, -0.285, 0.330), (0, -0.360, 0.395),
                (0, -0.385, 0.480), (0, -0.360, 0.555), (0, -0.330, 0.585)]
    tail_radii = [tr, tr * 0.97, tr * 0.88, tr * 0.74, tr * 0.55, tr * 0.30]
    seg_ranges = [(0, 2), (1, 3), (2, 6)]
    for si, (a, b) in enumerate(seg_ranges):
        g = Geo().tube(tail_pts[a:b + 1], tail_radii[a:b + 1], seg=22)
        # esferas de junta para nao abrir buraco ao dobrar
        g.ellipsoid(tail_pts[a], (tail_radii[a],) * 3, seg=20, rings=14)
        add(f'tail{si + 1}', g,
            'accent' if cfg['tail_accent'] else 'fur', f'tail{si + 1}',
            uv_axis=(1, 2), uv_scale=4.5)


    # ----- tufos de pelo (silhueta peluda dos avatares, nao plastico liso)
    def tuft_deform(p):
        p = p.copy()
        if p.z < 0:
            p.x *= 1.0 - 0.45 * (-p.z)
            p.y *= 1.0 - 0.30 * (-p.z)
        return p
    # juba/bochechas: tufos apontando para baixo dos lados do rosto
    for side, sname in ((-1, 'L'), (1, 'R')):
        for i, (ty, tz, tr_) in enumerate([(0.285, 0.350, 0.036),
                                           (0.250, 0.332, 0.042),
                                           (0.215, 0.322, 0.039)]):
            g = Geo().ellipsoid((side * 0.128 * cfg['cheek'], ty, tz),
                                (tr_ * 0.75, tr_, tr_ * 1.35),
                                deform=tuft_deform, seg=24, rings=18)
            add(f'ruff_{sname}{i}', g, 'fur', 'head',
                uv_axis=(0, 2), uv_scale=3.4)
    # peito peludo (branco na Minerva/Dobe): tufos em V
    for i, (tx, tz) in enumerate([(0.0, 0.300), (-0.045, 0.330),
                                  (0.045, 0.330), (0.0, 0.360)]):
        g = Geo().ellipsoid((tx * W, 0.168, tz), (0.046, 0.040, 0.066),
                            deform=tuft_deform, seg=24, rings=18)
        add(f'chest_tuft{i}', g, 'belly', 'body', uv_axis=(1, 2), uv_scale=2.6)
    # cauda bem peluda: esferas sobrepostas ao longo da curva
    for i, tp in enumerate(tail_pts[1:]):
        r = tail_radii[i + 1] * 1.10
        g = Geo().ellipsoid(tp, (r, r, r * 1.15), seg=24, rings=18)
        bone = 'tail1' if i == 0 else ('tail2' if i == 1 else 'tail3')
        add(f'tail_fluff{i}', g, 'fur', bone, uv_axis=(1, 2), uv_scale=4.5)

    # ----- armature
    arm_data = bpy.data.armatures.new(f'{key}_rig')
    arm = bpy.data.objects.new(f'{key}_rig', arm_data)
    collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode='EDIT')
    bones_def = [
        ('root',  (0, 0, 0.02),        (0, 0, 0.14),        None),
        ('body',  (0, -0.06, 0.27),    (0, 0.10, 0.33),     'root'),
        ('head',  (0, 0.20, 0.38),     (0, 0.25, 0.50),     'body'),
        ('ear.L', (-0.088, 0.240, 0.505), (-0.108, 0.225, 0.585), 'head'),
        ('ear.R', (0.088, 0.240, 0.505),  (0.108, 0.225, 0.585),  'head'),
        ('leg.FL', (-0.092 * W, 0.125, 0.25), (-0.092 * W, 0.135, 0.03), 'body'),
        ('leg.FR', (0.092 * W, 0.125, 0.25),  (0.092 * W, 0.135, 0.03),  'body'),
        ('leg.BL', (-0.105 * W, -0.140, 0.26), (-0.105 * W, -0.132, 0.03), 'body'),
        ('leg.BR', (0.105 * W, -0.140, 0.26),  (0.105 * W, -0.132, 0.03),  'body'),
        ('tail1', tail_pts[0], tail_pts[1], 'body'),
        ('tail2', tail_pts[1], tail_pts[2], 'tail1'),
        ('tail3', tail_pts[2], tail_pts[5], 'tail2'),
    ]
    for name, head, tail, parent in bones_def:
        eb = arm_data.edit_bones.new(name)
        eb.head = Vector(head) * SCALE
        eb.tail = Vector(tail) * SCALE
        eb.use_deform = True
        if parent:
            eb.parent = arm_data.edit_bones[parent]
            eb.use_connect = False
    bpy.ops.object.mode_set(mode='OBJECT')

    # transformacao de apresentacao (so p/ cena com os tres lado a lado)
    if offset_x or yaw:
        m = Matrix.Translation((offset_x, 0, 0)) @ \
            Matrix.Rotation(yaw, 4, 'Z')
        arm.matrix_world = m

    # skinning rigido: cada peca 100% no seu osso (pelucia cartoon,
    # sem artefatos de deformacao)
    for obj, bone in parts:
        vg = obj.vertex_groups.new(name=bone)
        vg.add(range(len(obj.data.vertices)), 1.0, 'REPLACE')
        mod = obj.modifiers.new('Armature', 'ARMATURE')
        mod.object = arm
        obj.parent = arm
    return arm, [o for o, _ in parts]

# ---------------------------------------------------------------- animacao

def _rest_rot(arm, bone_name):
    return arm.data.bones[bone_name].matrix_local.to_3x3()

def pose_bone(arm, name, rotations=(), offset=(0, 0, 0)):
    """rotations: lista de (eixo_mundo, angulo_rad). Converte p/ espaco local
    do osso, independente do roll."""
    pb = arm.pose.bones[name]
    r_rest = _rest_rot(arm, name)
    r_world = Matrix.Identity(3)
    for axis, ang in rotations:
        r_world = Matrix.Rotation(ang, 3, axis) @ r_world
    r_local = r_rest.inverted() @ r_world @ r_rest
    pb.rotation_mode = 'QUATERNION'
    pb.rotation_quaternion = r_local.to_quaternion()
    pb.location = r_rest.inverted() @ Vector(offset)
    return pb

def key_all(arm, frame):
    for pb in arm.pose.bones:
        pb.keyframe_insert('rotation_quaternion', frame=frame)
        pb.keyframe_insert('location', frame=frame)

def reset_pose(arm):
    for pb in arm.pose.bones:
        pb.rotation_mode = 'QUATERNION'
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.location = (0, 0, 0)
        pb.scale = (1, 1, 1)

def set_linear(action):
    fcurves = []
    if hasattr(action, 'fcurves') and len(action.fcurves):
        fcurves = list(action.fcurves)
    else:
        try:
            for layer in action.layers:
                for strip in layer.strips:
                    fcurves.extend(strip.channelbag.fcurves)
        except Exception:
            pass
    for fc in fcurves:
        for kp in fc.keyframe_points:
            kp.interpolation = 'LINEAR'

def animate(arm, key, prefix=''):
    scene = bpy.context.scene
    scene.render.fps = FPS
    arm.animation_data_create()
    actions = {}

    def new_action(name):
        act = bpy.data.actions.new(prefix + name)
        arm.animation_data.action = act
        # Blender 4.4+/5.x: slotted actions precisam de slot compativel
        try:
            if arm.animation_data.action_slot is None and len(act.slots):
                arm.animation_data.action_slot = act.slots[0]
        except Exception:
            pass
        actions[name] = act
        return act

    # ---- idle (2s, loop): respiracao, cabeca curiosa, rabo balancando
    new_action('idle')
    dur = 48
    for f in range(0, dur + 1, 4):
        t = f / dur
        ph = math.tau * t
        reset_pose(arm)
        pose_bone(arm, 'body', [('X', 0.018 * math.sin(ph * 2))],
                  offset=(0, 0, 0.004 * math.sin(ph * 2)))
        pose_bone(arm, 'head', [('Z', 0.07 * math.sin(ph)),
                                ('X', 0.03 * math.sin(ph * 2 + 0.6))])
        twitch = 0.35 * math.exp(-((t - 0.62) * 14) ** 2)
        pose_bone(arm, 'ear.L', [('X', -twitch)])
        pose_bone(arm, 'ear.R', [('X', 0.05 * math.sin(ph + 1.0))])
        for i, bn in enumerate(('tail1', 'tail2', 'tail3')):
            pose_bone(arm, bn, [('Z', 0.16 * math.sin(ph - i * 0.7)),
                                ('X', 0.05 * math.sin(ph * 2 - i * 0.5))])
        key_all(arm, f)
    set_linear(actions['idle'])

    # ---- walk (1s, loop): diagonal FL+BR / FR+BL
    new_action('walk')
    dur = 24
    for f in range(0, dur + 1, 2):
        ph = math.tau * f / dur
        reset_pose(arm)
        swing = 0.52
        pose_bone(arm, 'leg.FL', [('X', swing * math.sin(ph))])
        pose_bone(arm, 'leg.BR', [('X', swing * 0.92 * math.sin(ph))])
        pose_bone(arm, 'leg.FR', [('X', swing * math.sin(ph + math.pi))])
        pose_bone(arm, 'leg.BL', [('X', swing * 0.92 * math.sin(ph + math.pi))])
        pose_bone(arm, 'body', [('Y', 0.045 * math.sin(ph)),
                                ('X', 0.028 * math.sin(ph * 2))],
                  offset=(0, 0, 0.010 * math.sin(ph * 2) - 0.004))
        pose_bone(arm, 'head', [('X', -0.035 * math.sin(ph * 2)),
                                ('Z', 0.03 * math.sin(ph))],
                  offset=(0, 0, 0.006 * math.sin(ph * 2 + 0.8)))
        pose_bone(arm, 'ear.L', [('X', 0.06 * math.sin(ph * 2))])
        pose_bone(arm, 'ear.R', [('X', 0.06 * math.sin(ph * 2 + 0.4))])
        for i, bn in enumerate(('tail1', 'tail2', 'tail3')):
            pose_bone(arm, bn, [('Z', 0.20 * math.sin(ph - i * 0.8)),
                                ('X', 0.07 * math.sin(ph * 2 - i * 0.6))])
        key_all(arm, f)
    set_linear(actions['walk'])

    # ---- run (~0.67s, loop): galope, pares frente/tras
    new_action('run')
    dur = 16
    for f in range(0, dur + 1, 2):
        ph = math.tau * f / dur
        reset_pose(arm)
        front = 0.85 * math.sin(ph)
        back = 0.85 * math.sin(ph + math.pi * 0.92)
        pose_bone(arm, 'leg.FL', [('X', front)])
        pose_bone(arm, 'leg.FR', [('X', 0.85 * math.sin(ph + 0.18))])
        pose_bone(arm, 'leg.BL', [('X', back)])
        pose_bone(arm, 'leg.BR', [('X', 0.85 * math.sin(ph + math.pi * 0.92 + 0.18))])
        pose_bone(arm, 'body', [('X', 0.13 * math.sin(ph + 0.5))],
                  offset=(0, 0, 0.030 * math.sin(ph + 0.9)))
        pose_bone(arm, 'head', [('X', -0.10 * math.sin(ph + 0.5) - 0.04)])
        pose_bone(arm, 'ear.L', [('X', -0.38 + 0.07 * math.sin(ph * 2))])
        pose_bone(arm, 'ear.R', [('X', -0.38 + 0.07 * math.sin(ph * 2 + 0.5))])
        for i, bn in enumerate(('tail1', 'tail2', 'tail3')):
            pose_bone(arm, bn, [('X', -0.22 - 0.10 * i + 0.09 * math.sin(ph - i * 0.7)),
                                ('Z', 0.10 * math.sin(ph - i * 0.8))])
        key_all(arm, f)
    set_linear(actions['run'])

    # ---- jump (~0.63s): agacha, estica, encolhe patas, pousa amassando
    new_action('jump')
    # (frame, root_z, body_pitch, leg_front, leg_back, head_pitch, tail_x, ear_x)
    keys = [
        (0,  0.000,  0.00,  0.00,  0.00,  0.00, 0.00, 0.00),
        (3, -0.045, -0.16, -0.35,  0.42,  0.14, 0.18, 0.10),   # crouch
        (5,  0.020,  0.20,  0.75, -0.80, -0.16, -0.28, -0.42), # launch stretch
        (8,  0.045,  0.05, -0.55,  0.60, -0.05, 0.12, -0.18),  # airborne tuck
        (11, 0.010, -0.12,  0.55, -0.30,  0.10, -0.05, 0.05),  # reaching down
        (13, -0.040, -0.10, -0.30, 0.35,  0.12, 0.16, 0.22),  # land squash
        (15, 0.000,  0.00,  0.00,  0.00,  0.00, 0.00, 0.00),
    ]
    for frame, rz, bp, lf, lb, hp, tx, ex in keys:
        reset_pose(arm)
        pose_bone(arm, 'root', offset=(0, 0, rz))
        pose_bone(arm, 'body', [('X', bp)])
        pose_bone(arm, 'leg.FL', [('X', lf)])
        pose_bone(arm, 'leg.FR', [('X', lf * 0.92)])
        pose_bone(arm, 'leg.BL', [('X', lb)])
        pose_bone(arm, 'leg.BR', [('X', lb * 0.92)])
        pose_bone(arm, 'head', [('X', hp)])
        pose_bone(arm, 'ear.L', [('X', ex)])
        pose_bone(arm, 'ear.R', [('X', ex)])
        for i, bn in enumerate(('tail1', 'tail2', 'tail3')):
            pose_bone(arm, bn, [('X', tx * (1 + i * 0.35))])
        key_all(arm, frame)
    set_linear(actions['jump'])

    reset_pose(arm)
    arm.animation_data.action = actions['idle']
    return actions

# ---------------------------------------------------------------- cena/render

def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = 'METRIC'
    scene.unit_settings.scale_length = 1.0
    return scene

def export_glb(arm, objects, filepath):
    bpy.ops.object.select_all(action='DESELECT')
    for obj in objects + [arm]:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = arm
    kwargs = dict(filepath=filepath, export_format='GLB', use_selection=True,
                  export_apply=False, export_animations=True,
                  export_yup=True, export_skins=True)
    # parametros que variam entre versoes do exportador
    props = bpy.ops.export_scene.gltf.get_rna_type().properties
    if 'export_animation_mode' in props:
        kwargs['export_animation_mode'] = 'ACTIONS'
    if 'export_force_sampling' in props:
        kwargs['export_force_sampling'] = True
    if 'export_frame_range' in props:
        kwargs['export_frame_range'] = False
    if 'export_nla_strips' in props:
        kwargs['export_nla_strips'] = False
    bpy.ops.export_scene.gltf(**kwargs)

def build_studio(scene):
    world = bpy.data.worlds.new('StudioWorld')
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes['Background']
    bg.inputs[0].default_value = lin(hex_rgb('#cfe0ea'))
    bg.inputs[1].default_value = 0.55

    # chao suave
    g = Geo().ellipsoid((0, 0, -0.06), (3.2, 3.2, 0.06), seg=48, rings=10)
    ground_mat = make_material('studio_ground', '#c9bda6', roughness=0.96)
    ground = g.build_object('studio_ground', ground_mat, scene.collection)
    # tapete colorido sob os gatos
    g = Geo().ellipsoid((0, 0.02, -0.012), (1.55, 0.62, 0.014), seg=48, rings=8)
    rug_mat = make_material('studio_rug', '#5f9c88', roughness=0.98)
    g.build_object('studio_rug', rug_mat, scene.collection)

    def add_light(name, loc, energy, size, color='#ffffff'):
        data = bpy.data.lights.new(name, 'AREA')
        data.energy = energy
        data.shape = 'DISK'
        data.size = size
        data.color = hex_rgb(color)
        obj = bpy.data.objects.new(name, data)
        scene.collection.objects.link(obj)
        obj.location = loc
        direction = Vector((0, 0, 0.3)) - Vector(loc)
        obj.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
        return obj
    add_light('key', (1.8, 2.6, 2.4), 130, 1.6, '#fff2e0')
    add_light('fill', (-2.2, 2.2, 1.2), 45, 2.0, '#dceeff')
    add_light('rim', (-0.6, -2.4, 2.0), 110, 1.2, '#ffffff')

    cam_data = bpy.data.cameras.new('Camera')
    cam_data.lens = 52
    cam = bpy.data.objects.new('Camera', cam_data)
    scene.collection.objects.link(cam)
    cam.location = (0.42, 3.02, 0.82)
    direction = Vector((0, 0.02, 0.30)) - cam.location
    cam.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
    scene.camera = cam

    scene.render.engine = 'BLENDER_EEVEE_NEXT' \
        if 'BLENDER_EEVEE_NEXT' in [e.identifier for e in
                                    bpy.types.RenderSettings.bl_rna
                                    .properties['engine'].enum_items] \
        else 'BLENDER_EEVEE'
    scene.render.resolution_x = 1680
    scene.render.resolution_y = 945
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'PNG'
    try:
        scene.eevee.taa_render_samples = 64
        scene.eevee.use_shadow = True
    except Exception:
        pass
    scene.view_settings.view_transform = 'Standard'
    scene.view_settings.look = 'None'
    scene.view_settings.exposure = 0.0

def cat_bbox(objects):
    mins = Vector((1e9,) * 3)
    maxs = Vector((-1e9,) * 3)
    dg = bpy.context.evaluated_depsgraph_get()
    for obj in objects:
        ev = obj.evaluated_get(dg)
        for corner in ev.bound_box:
            w = ev.matrix_world @ Vector(corner)
            mins = Vector(map(min, mins, w))
            maxs = Vector(map(max, maxs, w))
    return mins, maxs

# ---------------------------------------------------------------- main

def main():
    argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    script_dir = os.path.dirname(os.path.abspath(__file__)) \
        if '__file__' in globals() else os.getcwd()
    out_dir = os.path.normpath(os.path.join(script_dir, '..', 'assets', 'models'))
    if '--out' in argv:
        out_dir = argv[argv.index('--out') + 1]
    os.makedirs(out_dir, exist_ok=True)
    print(f'[cats] Blender {bpy.app.version_string} -> {out_dir}')

    # 1) cada gato sozinho: rig + animacoes + .glb
    for key, cfg in CATS.items():
        scene = reset_scene()
        col = bpy.data.collections.new(cfg['label'])
        scene.collection.children.link(col)
        arm, objects = build_cat(key, cfg, col)
        animate(arm, key)
        bpy.context.view_layer.update()
        mins, maxs = cat_bbox(objects)
        size = maxs - mins
        print(f'[cats] {key}: bbox min={tuple(round(v,3) for v in mins)} '
              f'max={tuple(round(v,3) for v in maxs)} '
              f'tamanho={tuple(round(v,3) for v in size)} '
              f'objetos={len(objects)}')
        path = os.path.join(out_dir, f'{key}.glb')
        export_glb(arm, objects, path)
        print(f'[cats] exportado {path} '
              f'({os.path.getsize(path) / 1024:.0f} KB)')

    # 2) os tres lado a lado: cats.blend + render
    scene = reset_scene()
    layout = [('minerva', 0.72, -0.20), ('sirius', 0.0, -0.34),
              ('dobe', -0.72, -0.24)]
    for key, ox, yaw in layout:
        col = bpy.data.collections.new(CATS[key]['label'])
        scene.collection.children.link(col)
        arm, objects = build_cat(key, CATS[key], col, offset_x=ox, yaw=yaw)
        animate(arm, key, prefix=f'{key}_')
        # pose fofa p/ foto: cabeca levemente inclinada, rabo balancando
        reset_pose(arm)
        pose_bone(arm, 'head', [('Z', 0.06 if key != 'sirius' else -0.05),
                                ('X', 0.03)])
        for i, bn in enumerate(('tail1', 'tail2', 'tail3')):
            pose_bone(arm, bn, [('Z', 0.14 * (1 if key != 'dobe' else -1))])
    build_studio(scene)
    blend_path = os.path.join(out_dir, 'cats.blend')
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f'[cats] salvo {blend_path}')
    scene.render.filepath = os.path.join(out_dir, 'v3-gatos-blender.png')
    bpy.ops.render.render(write_still=True)
    print(f'[cats] render {scene.render.filepath}')
    print('[cats] OK')

if __name__ == '__main__':
    main()
