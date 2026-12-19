"""Build Nailong, a warm-yellow round-headed harbor dragon brawler, with an embedded painted atlas.

blender --background --factory-startup --python Characters/teamA/00/build_nailong.py -- Build/NailongV2
"""

import argparse
import json
import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

SIZE = 1024
PANEL = 512
TILE = 128
SKIN = "FFD94A"
PALETTE = {
    "skin": SKIN,
    "shade": "F5B42F",
    "cream": "FFF4CC",
    "cheek": "FFB25A",
    "glove": "FFC53F",
    "cuff": "FFF4CC",
    "mitt": "FFF8E0",
    "claw": "FFF8E0",
    "egg": "FFF4DA",
    "spot": "FFD055",
    "rim": "E8962B",
    "boot": "F5B42F",
    "toe": "FFF4CC",
}
FACE = (-25.0, 34.0, 50.0, 45.0)
BELLY = (-25.0, 0.0, 50.0, 53.0)
GEOMETRY_PARTS = {}


def rgb(hex_color):
    return np.array([int(hex_color[i : i + 2], 16) / 255 for i in (0, 2, 4)])


def smooth(low, high, value):
    unit = np.clip((value - low) / (high - low), 0, 1)
    return unit * unit * (3 - 2 * unit)


def oval(x, z, cx, cz, rx, rz, falloff=0.08):
    distance = np.hypot((x - cx) / rx, (z - cz) / rz)
    return 1 - smooth(1 - falloff, 1 + falloff, distance)


def grid(bounds):
    x, z, width, height = bounds
    sample = (np.arange(PANEL) + 0.5) / PANEL
    return np.meshgrid(x + sample * width, z + sample * height)


def paint_atlas(output):
    pixels = np.ones((SIZE, SIZE, 4), dtype=np.float32)
    base = rgb(SKIN)
    pixels[:, :, :3] = base
    head = pixels[:PANEL, :PANEL, :3]
    body = pixels[:PANEL, PANEL:, :3]

    def paint(target, color, opacity):
        target[:] += (rgb(PALETTE.get(color, color)) - target) * opacity[..., None]

    x, z = grid(FACE)
    # 圆头光洁的暖黄脸：没有口鼻凸块和腮帮；下脸柔和高光过渡。
    paint(head, "FFE57A", oval(x, z, 0.0, 51.0, 13.0, 9.0, 0.7) * 0.28)
    paint(head, "F7BE3C", oval(x, z, 0.0, 39.2, 18.0, 3.8, 0.5) * 0.55)
    for sign in (-1, 1):
        # 绿色大眼：深绿外圈、翠绿虹膜、深色瞳孔与白色高光
        eye_x = sign * 9.6
        eye_z = 57.0
        paint(head, "2F3D21", oval(x, z, eye_x, eye_z, 5.75, 6.55))
        paint(head, "8BE095", oval(x, z, eye_x, eye_z, 4.55, 5.25))
        paint(head, "52B96C", oval(x, z, eye_x, eye_z - 0.9, 3.75, 3.95) * 0.78)
        paint(head, "1E2A18", oval(x, z, eye_x + sign * 0.15, eye_z + 0.1, 3.0, 3.45))
        paint(head, "FFFDF2", oval(x, z, eye_x - 1.25, eye_z + 2.0, 1.65, 1.8))
        paint(head, "FFFDF2", oval(x, z, eye_x + 1.3, eye_z - 1.8, 0.72, 0.72))
        paint(head, "C9F5B8", oval(x, z, eye_x + sign * 1.3, eye_z - 2.1, 0.62, 0.5) * 0.8)
        # 细眼睑线与小眉弧
        lid_z = eye_z + 5.2 - 0.1 * sign * (x - eye_x)
        upper_lid = (1 - smooth(0.25, 0.85, abs(z - lid_z))) * (1 - smooth(4.9, 6.1, abs(x - eye_x)))
        paint(head, "3A3216", upper_lid * 0.95)
        paint(head, "E0A233", oval(x, z, eye_x + sign * 0.2, 66.0, 3.8, 0.62) * 0.85)
        paint(head, "FFB35C", oval(x, z, sign * 16.4, 49.0, 4.1, 2.5, 0.45) * 0.42)
    # 小弯嘴：向上弯起的微笑弧线
    mouth_z = 46.9 + 0.085 * x * x
    smile = (1 - smooth(2.8, 3.9, abs(x))) * (1 - smooth(0.22, 0.52, abs(z - mouth_z)))
    paint(head, "4A3A1E", smile)
    for sign in (-1, 1):
        paint(head, "4A3A1E", oval(x, z, sign * 3.7, 47.75, 0.55, 0.5))

    x, z = grid(BELLY)
    # 浅肚皮：柔和的大椭圆奶油色，边缘浅黄过渡，保留腹部横向分层。
    guard = np.sqrt((x / 16.2) ** 2 + ((z - 23.5) / 20.5) ** 2)
    paint(body, "F7C64A", 1 - smooth(0.9, 1.06, guard))
    paint(body, "FFF4CC", 1 - smooth(0.78, 0.98, guard))
    paint(body, "FFFBE8", oval(x, z, -2.5, 26.0, 8.5, 11.0, 0.55) * 0.5)
    for height in (14.0, 21.0, 28.0):
        seam = 1 - smooth(0.12, 0.36, abs(z - height - 0.018 * x * x))
        paint(body, "F2D898", seam * (1 - smooth(0.66, 0.86, guard)) * 0.8)

    for index, tint in enumerate(PALETTE.values()):
        row, column = divmod(index, 8)
        u = column * TILE
        v = PANEL + row * TILE
        pixels[v : v + TILE, u : u + TILE, :3] = rgb(tint)

    image = bpy.data.images.new("Nailong_BaseColor", width=SIZE, height=SIZE, alpha=False)
    image.colorspace_settings.name = "sRGB"
    image.pixels.foreach_set(pixels.ravel())
    image.filepath_raw = str(output / "Nailong_BaseColor.png")
    image.file_format = "PNG"
    image.save()
    image.pack()
    return image


def material(image):
    mat = bpy.data.materials.new("Nailong painted color")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    shader = nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = 0.8
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = image
    texture.interpolation = "Linear"
    nodes.active = texture
    mat.node_tree.links.new(texture.outputs["Color"], shader.inputs["Base Color"])
    return mat


def uv_for(vertex, paint, front):
    if paint in ("face", "belly") and front:
        x, _, z = vertex
        x0, z0, width, height = FACE if paint == "face" else BELLY
        panel_x = 0 if paint == "face" else PANEL
        u = np.clip((x - x0) / width, 0.008, 0.992)
        v = np.clip((z - z0) / height, 0.008, 0.992)
        return (panel_x + PANEL * u) / SIZE, PANEL * v / SIZE
    swatch = "skin" if paint in ("face", "belly") else paint
    row, column = divmod(list(PALETTE).index(swatch), 8)
    return (column + 0.5) * TILE / SIZE, (PANEL + (row + 0.5) * TILE) / SIZE


def rounded_shell(group, paint, rings):
    vertices = []
    faces = []
    slices = []
    for ring in rings:
        slices.append(list(range(len(vertices), len(vertices) + len(ring))))
        vertices.extend(ring)
    for lower, upper in zip(slices, slices[1:]):
        segments = max(len(lower), len(upper))
        for i in range(segments):
            j = (i + 1) % segments
            if len(lower) == 1:
                faces.append((lower[0], upper[i], upper[j]))
            elif len(upper) == 1:
                faces.append((lower[i], upper[0], lower[j]))
            else:
                faces.append((lower[i], upper[i], upper[j], lower[j]))
    data = bpy.data.meshes.new(group)
    data.from_pydata(vertices, [], faces)
    data.update()
    bm = bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(data)
    bm.free()
    uv = data.uv_layers.new(name="BaseColor")
    for polygon in data.polygons:
        polygon.use_smooth = True
        for loop in polygon.loop_indices:
            position = data.vertices[data.loops[loop].vertex_index].co
            uv.data[loop].uv = uv_for(position, paint, polygon.center.y < 0)
    obj = bpy.data.objects.new(group, data)
    geometry.objects.link(obj)
    obj.data.materials.append(atlas_material)
    GEOMETRY_PARTS.setdefault(group, []).append(obj)


def profile(group, paint, sections, segments=36, roundness=1.0):
    rings = []
    for z, width, depth, x, forward in sections:
        if width == 0:
            rings.append([(x, -forward, z)])
        else:
            rings.append(
                [
                    (x + width * math.copysign(abs(math.cos(a)) ** roundness, math.cos(a)),
                     -forward - depth * math.copysign(abs(math.sin(a)) ** roundness, math.sin(a)),
                     z)
                    for a in (math.tau * i / segments for i in range(segments))
                ]
            )
    rounded_shell(group, paint, rings)


def bulb(group, paint, center, radii, tilt=0.0, segments=20, bands=12, yaw=0.0):
    origin = Vector(center)
    rotation = Matrix.Rotation(yaw, 3, "Z") @ Matrix.Rotation(tilt, 3, "X")
    sections = []
    for row in range(bands + 1):
        latitude = math.pi * row / bands - math.pi / 2
        points = 1 if row in (0, bands) else segments
        section = []
        for column in range(points):
            angle = math.tau * column / points
            local = Vector(
                (
                    radii[0] * math.cos(latitude) * math.cos(angle),
                    radii[1] * math.cos(latitude) * math.sin(angle),
                    radii[2] * math.sin(latitude),
                )
            )
            section.append(origin + rotation @ local)
        sections.append(section)
    rounded_shell(group, paint, sections)


def make_actor():
    # 光洁的大圆头：没有耳朵、头顶圆珠、口鼻凸块和腮帮凸块，轮廓是一条连续的圆弧。
    profile(
        "Head", "face",
        [
            (37.6, 0, 0, 0, 0.4),
            (38.4, 12.6, 11.4, 0, 1.6),
            (40.4, 18.6, 15.8, 0, 2.6),
            (43.6, 22.4, 18.8, 0, 3.0),
            (48.0, 24.3, 20.5, 0, 2.8),
            (53.0, 24.6, 20.8, 0, 2.0),
            (58.5, 24.0, 20.3, 0, 1.2),
            (64.0, 22.4, 19.0, 0, 0.4),
            (69.2, 19.6, 16.6, 0, -0.2),
            (73.6, 15.2, 12.8, 0, -0.6),
            (76.8, 9.2, 7.6, 0, -0.8),
            (78.6, 3.8, 3.0, 0, -1.0),
            (79.0, 0, 0, 0, -1.0),
        ],
        segments=60, roundness=0.98,
    )

    profile(
        "Body", "belly",
        [
            (6.2, 0, 0, 0, 0.0),
            (7.2, 10.6, 10.6, 0, 0.0),
            (10.0, 14.8, 14.2, 0, 0.5),
            (14.6, 18.2, 16.2, 0, 1.1),
            (20.4, 20.2, 17.2, 0, 1.5),
            (26.8, 20.8, 17.4, 0, 1.4),
            (33.2, 18.8, 15.4, 0, 0.6),
            (38.2, 15.0, 11.8, 0, -0.2),
            (42.2, 10.2, 8.0, 0, -0.4),
            (43.6, 0, 0, 0, -0.4),
        ],
        segments=52, roundness=0.91,
    )
    # 小尾巴：短粗向上微卷的尾尖。
    tail = (
        (8.2, 15.0, 5.8, 5.4), (13.0, 15.6, 5.0, 4.8),
        (17.2, 16.6, 3.9, 3.9), (20.4, 18.0, 2.8, 2.8),
        (22.3, 19.6, 1.6, 1.7), (23.2, 20.8, 0, 0),
    )
    rings = [
        [(0, y, z)] if width == 0 else
        [(width * math.cos(a), y, z + height * math.sin(a)) for a in (math.tau * i / 24 for i in range(24))]
        for y, z, width, height in tail
    ]
    rings.insert(0, [(0, 6.0, 13.4)])
    rounded_shell("Body", "skin", rings)
    bulb("Body", "shade", (0.0, 22.6, 21.0), (2.6, 2.8, 2.9), 0.2, 20, 10)

    for side, sign in (("L", -1), ("R", 1)):
        arm = "Arm" + side
        leg = "Leg" + side
        # 短手从肩部向外弧形伸出：肩根仍接在躯干上，肘部以下与圆身体留出清楚空隙，手掌独立成一团。
        profile(
            arm, "skin",
            [
                (22.6, 0, 0, sign * 30.8, 3.6),
                (24.4, 4.0, 4.4, sign * 30.7, 3.4),
                (27.6, 5.0, 5.2, sign * 29.8, 2.5),
                (31.2, 5.2, 5.7, sign * 27.2, 1.7),
                (35.0, 4.8, 5.3, sign * 22.8, 0.8),
                (37.6, 3.9, 4.3, sign * 18.6, 0.2),
                (39.2, 2.6, 2.8, sign * 16.2, 0.0),
            ],
            segments=28, roundness=0.95,
        )
        bulb(arm, "skin", (sign * 32.0, -2.8, 24.8), (5.8, 5.8, 4.2), 0.1, 24, 10)
        bulb(arm, "shade", (sign * 32.0, -4.8, 24.0), (4.6, 4.6, 3.4), 0.1, 20, 9)
        for i in range(3):
            bulb(arm, "claw", (sign * 32.0 + (i - 1) * 2.9, -7.4, 23.2), (1.5, 2.0, 2.4), 0.42, 14, 8, (i - 1) * 0.25)

        profile(
            leg, "boot",
            [
                (0.0, 0, 0, sign * 9.6, 4.4),
                (0.25, 6.4, 8.0, sign * 9.7, 4.2),
                (1.8, 7.8, 9.8, sign * 9.7, 4.0),
                (5.0, 7.5, 9.0, sign * 9.6, 2.8),
                (8.4, 6.4, 7.0, sign * 9.4, 1.2),
                (10.8, 4.4, 4.8, sign * 9.1, 0.3),
                (11.4, 0, 0, sign * 9.1, 0.2),
            ],
            segments=32, roundness=0.9,
        )
        for i in range(3):
            bulb(leg, "toe", (sign * 9.6 + (i - 1) * 3.0, -11.8, 3.7), (1.9, 2.1, 2.6), 0.16, 16, 8)


def make_props():
    # 奶拳：暖黄拳套 + 奶油色袖口与掌垫；左右各一，套在已外移的独立手掌外侧。
    for name, sign in (("Weapon", 1), ("WeaponL", -1)):
        bulb(name, "cuff", (sign * 31.4, -0.8, 29.6), (5.6, 6.2, 3.2))
        bulb(name, "glove", (sign * 33.8, -4.8, 24.0), (8.4, 8.8, 8.0), 0.05, 28, 14)
        bulb(name, "rim", (sign * 34.0, -11.2, 23.8), (6.4, 3.8, 5.4), 0.05, 22, 10)
        bulb(name, "mitt", (sign * 34.0, -13.4, 23.8), (4.9, 1.5, 3.7), 0.05, 20, 10)
        bulb(name, "glove", (sign * 27.4, -7.0, 23.8), (4.2, 4.6, 5.6), 0.1, 22, 10, sign * 0.3)
        for i in range(3):
            bulb(name, "mitt", (sign * 33.8 + (i - 1) * 3.2, -11.4, 19.2), (1.9, 2.4, 2.7), 0.15, 14, 8)
    # 奶蛋：奶油色蛋壳配暖黄斑点，握在右掌外侧。
    profile(
        "WeaponSkill", "egg",
        [
            (11.3, 0, 0, 35.4, 9.8),
            (12.2, 3.7, 3.55, 35.4, 9.9),
            (14.1, 5.7, 5.45, 35.4, 9.9),
            (17.4, 6.2, 5.9, 35.4, 9.9),
            (20.4, 5.75, 5.55, 35.4, 9.9),
            (23.9, 4.0, 3.9, 35.4, 9.9),
            (26.1, 2.25, 2.2, 35.4, 9.9),
            (27, 0, 0, 35.4, 9.9),
        ],
        segments=28,
    )
    for center, radii in (
        ((33.4, -15.1, 19.1), (1.42, 0.6, 1.68)),
        ((38.6, -14.28, 17.4), (1.16, 0.6, 1.28)),
        ((36.4, -15.1, 21.0), (0.85, 0.54, 1.05)),
        ((34.8, -14.9, 14.4), (0.95, 0.5, 0.85)),
    ):
        bulb("WeaponSkill", "spot", center, radii, segments=12, bands=8)


def join_parts():
    joined = {}
    for name, objects in GEOMETRY_PARTS.items():
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objects:
            obj.select_set(True)
        obj = objects[0]
        bpy.context.view_layer.objects.active = obj
        if len(objects) > 1:
            bpy.ops.object.join()
        obj.name = obj.data.name = name
        joined[name] = obj
    bpy.ops.object.select_all(action="DESELECT")
    return joined


def make_review(output, parts):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.render.resolution_x = 600
    scene.render.resolution_y = 520
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"
    shade = scene.display.shading
    shade.light = "STUDIO"
    shade.color_type = "TEXTURE"
    shade.show_cavity = True
    shade.cavity_type = "BOTH"
    shade.show_object_outline = True
    shade.object_outline_color = (0.025, 0.036, 0.08)
    scene.display.render_aa = "8"
    data = bpy.data.cameras.new("Review camera")
    camera = bpy.data.objects.new("Review camera", data)
    scene.collection.objects.link(camera)
    scene.camera = camera
    data.type = "ORTHO"
    data.ortho_scale = 105
    data.clip_end = 800
    named_views = (
        ("front", 0, 0, ()),
        ("45", 37, 12, ()),
        ("side", 90, 0, ()),
        ("back", 180, 0, ()),
        ("game", 12, 53.48, ()),
        ("punch", 28, 31, ("Weapon",)),
        ("egg", 28, 31, ("WeaponSkill",)),
        ("guard", 28, 31, ("Weapon", "WeaponL")),
    )
    render_directory = output / "preview"
    render_directory.mkdir(exist_ok=True)
    for name, azimuth, elevation, visible_props in named_views:
        for part_name, obj in parts.items():
            obj.hide_render = part_name.startswith("Weapon") and part_name not in visible_props
            obj.hide_set(obj.hide_render)
            obj.matrix_world = Matrix.Identity(4)
        if visible_props:
            for hand in ("L", "R"):
                if hand == "L" and "WeaponL" not in visible_props:
                    continue
                pivot = Vector((16 if hand == "R" else -16, 0, 35))
                rotation = Matrix.Rotation(-0.92 if name == "punch" else -0.68, 4, "X")
                pose = Matrix.Translation(pivot) @ rotation @ Matrix.Translation(-pivot)
                parts["Arm" + hand].matrix_world = pose
                for prop in visible_props:
                    if (prop == "WeaponL") == (hand == "L"):
                        parts[prop].matrix_world = pose
        azimuth, elevation = map(math.radians, (azimuth, elevation))
        direction = Vector((math.sin(azimuth) * math.cos(elevation),
                            -math.cos(azimuth) * math.cos(elevation), math.sin(elevation)))
        camera.location = Vector((0, 0, 38.5)) + 260 * direction
        camera.rotation_euler = (-direction).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = str(render_directory / (name + ".png"))
        bpy.ops.render.render(write_still=True)
    # 224 px 透明全身头像（空手，正面偏 12°）
    for part_name, obj in parts.items():
        obj.hide_render = part_name.startswith("Weapon")
        obj.hide_set(obj.hide_render)
        obj.matrix_world = Matrix.Identity(4)
    scene.render.resolution_x = 448
    scene.render.resolution_y = 448
    azimuth, elevation = map(math.radians, (12, 6))
    direction = Vector((math.sin(azimuth) * math.cos(elevation),
                        -math.cos(azimuth) * math.cos(elevation), math.sin(elevation)))
    camera.location = Vector((0, 0, 38.0)) + 260 * direction
    camera.rotation_euler = (-direction).to_track_quat("-Z", "Y").to_euler()
    data.ortho_scale = 96
    scene.render.filepath = str(output / "Nailong_Portrait_448.png")
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(camera, do_unlink=True)
    for obj in parts.values():
        obj.matrix_world = Matrix.Identity(4)
        obj.hide_set(False)
        obj.hide_render = False


def validate(parts):
    expected = {"Body", "Head", "ArmL", "ArmR", "LegL", "LegR", "Weapon", "WeaponL", "WeaponSkill"}
    assert set(parts) == expected, list(parts)
    count = 0
    for obj in parts.values():
        assert obj.type == "MESH" and len(obj.data.uv_layers) == 1, obj.name
        assert not obj.data.validate(verbose=True), obj.name
        obj.data.calc_loop_triangles()
        assert min(triangle.area for triangle in obj.data.loop_triangles) > 0.00001, obj.name
        count += len(obj.data.loop_triangles)
    actor = [obj for name, obj in parts.items() if not name.startswith("Weapon")]
    heights = [vertex.co.z for obj in actor for vertex in obj.data.vertices]
    assert abs(min(heights)) < 0.001 and 77.5 <= max(heights) <= 79.5, (min(heights), max(heights))
    assert count < 24000, count
    return count


def roundtrip(output, triangles):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(output / "00.glb"))
    parts = {obj.name: obj for obj in bpy.context.scene.objects if obj.type == "MESH"}
    assert validate(parts) == triangles
    for obj in parts.values():
        textures = [node.image for slot in obj.material_slots
                    for node in slot.material.node_tree.nodes if node.type == "TEX_IMAGE"]
        assert len(textures) == 1 and tuple(textures[0].size) == (SIZE, SIZE), obj.name


def main():
    args = argparse.ArgumentParser()
    args.add_argument("output", type=Path)
    args.add_argument("--skip-render", action="store_true")
    options = args.parse_args(sys.argv[sys.argv.index("--") + 1 :])
    output = options.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    global geometry, atlas_material
    geometry = bpy.data.collections.new("Nailong")
    bpy.context.scene.collection.children.link(geometry)
    atlas_material = material(paint_atlas(output))
    make_actor()
    make_props()
    parts = join_parts()
    triangles = validate(parts)
    if not options.skip_render:
        make_review(output, parts)
    bpy.ops.export_scene.gltf(filepath=str(output / "00.glb"), export_yup=True, export_animations=False)
    for name, obj in parts.items():
        obj.hide_set(name.startswith("Weapon"))
        obj.hide_render = obj.hide_get()
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(output / "Nailong.blend"))
    roundtrip(output, triangles)
    (output / "validation.json").write_text(
        json.dumps({"name": "Nailong", "triangles": triangles, "height": 79, "texture_size": [SIZE, SIZE],
                    "parts": list(parts), "roundtrip": True,
                    "shoulder_axes": {"ArmL": [-16, 35, 0], "ArmR": [16, 35, 0]}}, indent=2),
        encoding="utf-8",
    )
    print(f"PASS Nailong GLB round trip, {triangles} triangles, {len(parts)} mesh parts")


if __name__ == "__main__":
    main()