"""Build 21号 黑心腐竹脏小豆 from the doodle card: yellow crown, sad face, pointed ears, black stick body, flatbread and whip."""
from pathlib import Path
from math import sin, cos, pi, copysign
from mathutils import Vector
import bpy, bmesh, shutil

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / 'Build/card_models'
OUT.mkdir(parents=True, exist_ok=True)
ink = '17171c'
ivory = 'fff8e8'
crown = 'ffda20'
bread = 'f4702b'
bread_hi = 'ff913f'
sesame = 'ffe14a'

parts = {}


def part(name):
    global active
    active = parts.setdefault(name, ([], [], []))


def to_blender(p):
    x, y, z = p
    return (x, -z, y)


def mesh(verts, faces, col, smooth=True):
    v, f, attr = active
    start = len(v)
    v.extend(to_blender(q) for q in verts)
    for face in faces:
        f.append([start + i for i in face])
        attr.append((col, smooth))


def bridge(v, n, col, smooth=True):
    faces = [list(range(n)), list(range(len(v) - n, len(v)))]
    for k in range(0, len(v) - n, n):
        for i in range(n):
            a, b = k + i, k + (i + 1) % n
            faces.append([a, b, b + n, a + n])
    mesh(v, faces, col, smooth)


def ball(col, x, y, z, a, b, c, n=20):
    rows = []
    for i in range(n // 2 + 1):
        t = (2 * i / n - 0.5) * (pi - 0.05)
        w = max(0.08, cos(t))
        rows.append((y + b * sin(t), w))
    v = []
    for yy, w in rows:
        for i in range(n):
            a2 = i * 2 * pi / n
            v.append((x + a * w * sin(a2), yy, z + c * w * cos(a2)))
    bridge(v, n, col)


def rod(col, a, b, r, s=None, n=12):
    a = Vector(a)
    b = Vector(b)
    axis = (b - a).normalized()
    u = axis.orthogonal().normalized()
    w = u.cross(axis)
    v = [tuple(Vector(q) + (cos(i * 2 * pi / n) * u + sin(i * 2 * pi / n) * w) * rad)
         for q, rad in [(a, r), (b, r if s is None else s)] for i in range(n)]
    bridge(v, n, col)


def box(col, x, y, z, a, b, c):
    v = []
    for dy in (-b, b):
        for dz in (-c, c):
            for dx in (-a, a):
                v.append((x + dx, y + dy, z + dz))
    # 6 closed faces of a box
    v = [(x - a, y - b, z - c), (x + a, y - b, z - c), (x + a, y + b, z - c), (x - a, y + b, z - c),
         (x - a, y - b, z + c), (x + a, y - b, z + c), (x + a, y + b, z + c), (x - a, y + b, z + c)]
    faces = [[0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [2, 3, 7, 6], [1, 2, 6, 5], [3, 0, 4, 7]]
    mesh(v, faces, col, False)


def plate(col, xy, z, r):
    v = [(x, y, z + d) for d in (-r, r) for x, y in xy]
    bridge(v, len(xy), col, False)


def surf_z(x, y, cx=0.0, cy=55.5, rx=12.5, ry=12.0, rz=11.5):
    q = 1.0 - ((x - cx) / rx) ** 2 - ((y - cy) / ry) ** 2
    return rz * (max(0.0, q) ** 0.5)


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat = bpy.data.materials.new('Enamel')
    mat.use_nodes = True
    src = mat.node_tree.nodes.new('ShaderNodeVertexColor')
    src.layer_name = 'Tint'
    mat.node_tree.links.new(src.outputs[0], mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])

    # 身体：黑色线条躯干与四肢
    part('Body')
    rod(ink, (0, 20.0, 0), (0, 44.0, 0), 0.62)
    part('Head')
    ball(ivory, 0, 55.5, 0, 12.5, 12.0, 11.5, 32)
    # 尖耳：两侧扁三角，带深色描边
    plate(ivory, [(9.8, 51.5), (10.8, 62.5), (22.8, 62.0)], 0.0, 2.0)
    plate(ivory, [(-9.8, 51.5), (-22.8, 62.0), (-10.8, 62.5)], 0.0, 2.0)
    # 五齿黄冠，坐在头顶
    box(crown, 0, 63.5, 0.5, 11.5, 2.5, 3.0)
    peaks = [(-9.8, 77.0), (-5.0, 80.5), (0.0, 83.0), (5.0, 80.5), (9.8, 77.0)]
    for px, top in peaks:
        w = 2.4
        plate(crown, [(px - w, 65.0), (px + w, 65.0), (px + 1.5, top), (px - 1.5, top)], 0.5, 3.0)

    part('Face')
    for sx in (-4.7, 4.7):
        ez = surf_z(sx, 57.2) + 0.15
        ball(ink, sx, 57.2, ez, 1.15, 1.0, 0.65, 12)
    mouth = [(-4.8, 47.6), (-3.2, 50.4), (0.0, 51.5), (3.2, 50.4), (4.8, 47.6)]
    pts = [(x, y, surf_z(x, y) + 0.35) for x, y in mouth]
    for a, b in zip(pts, pts[1:]):
        rod(ink, a, b, 0.52, n=10)
    for p in pts:
        ball(ink, p[0], p[1], p[2], 0.52, 0.52, 0.52, 10)

    # 手臂：自然下垂外展，出招时绕肩旋转；双手为小圆点
    for s, side in [(-1, 'L'), (1, 'R')]:
        part('Arm' + side)
        sh = (s * 1.1, 42.6, 0)
        hand = (s * 15.2, 30.4, 1.8)
        rod(ink, sh, hand, 0.62, 0.58)
        ball(ink, hand[0], hand[1], hand[2], 1.2, 1.2, 1.2, 12)

    # 腿：细黑线岔开，脚端小圆点
    for s, side in [(-1, 'L'), (1, 'R')]:
        part('Leg' + side)
        hip = (s * 1.8, 20.0, 0)
        foot = (s * 9.2, 1.8, 0.2)
        rod(ink, hip, foot, 0.65, 0.55)
        ball(ink, foot[0], foot[1], foot[2], 1.45, 0.95, 1.55, 12)

    # 右手道具：红橙大饼（芝麻黄点）
    part('Weapon')
    cx, cy, cz = 25.2, 33.5, 5.0
    ball(bread, cx, cy, cz, 10.6, 2.3, 7.7, 28)
    ball(bread_hi, cx, cy + 1.9, cz, 8.4, 0.9, 5.9, 24)
    seeds = [(-5.2, -2.4), (-2.0, 1.2), (1.4, -3.2), (4.4, 0.6), (-3.3, 3.0),
             (2.9, 3.1), (6.0, -2.0), (-6.4, 0.8), (0.0, 0.0)]
    for dx, dz in seeds:
        ball(sesame, cx + dx, cy + 2.85, cz + dz, 1.2, 0.55, 0.85, 10)

    # 左手道具：带矩形柄和刺的弯鞭
    part('WeaponL')
    hx, hy, hz = -15.2, 30.4, 1.8
    rod(ink, (hx + 0.2, hy, hz), (hx - 8.8, hy + 0.8, hz), 1.45, 1.35, 10)
    box('2a2a33', hx - 8.8, hy + 0.8, hz, 2.0, 2.3, 1.9)
    lash = [(-24.0, 31.2, 1.8), (-29.5, 30.2, 2.0), (-34.0, 25.0, 2.0),
            (-35.8, 17.0, 1.4), (-34.2, 9.5, 0.7), (-34.8, 2.4, 0.2)]
    for a, b in zip(lash, lash[1:]):
        rod(ink, a, b, 0.58, 0.5, 10)
    for p in lash:
        ball(ink, p[0], p[1], p[2], 0.62, 0.62, 0.62, 10)
    for i, (tx, ty, dx, dy) in enumerate([(-30.4, 29.5, -2.8, 0.8), (-34.0, 25.0, -2.6, 0.2),
                                          (-35.6, 18.0, -2.8, -0.4), (-34.6, 11.0, -2.8, -0.5),
                                          (-34.5, 5.0, -2.6, -0.7)]):
        rod(ink, (tx, ty, 1.2), (tx + dx, ty + dy, 1.2), 0.34, 0.22, 8)

    for name, (v, f, attr) in parts.items():
        m = bpy.data.meshes.new('CH_21_' + name)
        m.from_pydata(v, [], f)
        m.materials.append(mat)
        uv = m.uv_layers.new()
        color = m.color_attributes.new(name='Tint', domain='CORNER', type='BYTE_COLOR')
        uv = m.uv_layers.active
        for poly, (t, smooth) in zip(m.polygons, attr):
            poly.use_smooth = smooth
            rgba = tuple(i / 255 for i in bytes.fromhex(t)) + (1.0,)
            for j in poly.loop_indices:
                uv.data[j].uv = (.5, .5)
                color.data[j].color_srgb = rgba
        bm = bmesh.new()
        bm.from_mesh(m)
        assert all(e.is_manifold for e in bm.edges), name
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.to_mesh(m)
        bm.free()
        obj = bpy.data.objects.new(name, m)
        bpy.context.collection.objects.link(obj)

    target = ROOT / 'Characters/export/21.glb'
    bpy.ops.export_scene.gltf(filepath=str(target), export_format='GLB', export_vertex_color='ACTIVE',
                              export_image_format='AUTO', export_animations=False, export_yup=True)
    shutil.copyfile(target, ROOT / 'Arena/actors/21.glb')
    for obj in bpy.context.scene.objects:
        if obj.name.startswith('Weapon'):
            obj.hide_set(True)
            obj.hide_render = True
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / '21.blend'))
    print('BUILT 21', target)


build()