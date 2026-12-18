"""Build Chaotuan, a reef-dragon brawler, with an embedded painted atlas.

blender --background --python Characters/teamA/00/build_chaotuan.py -- Build/Chaotuan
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
SKIN = "36BDAA"
PALETTE = {
    "skin": SKIN,
    "deep_teal": "196B7E",
    "foam": "B9F2D7",
    "coral": "FB816F",
    "sash": "DC6255",
    "strap": "973E49",
    "gold": "FFBE57",
    "claw": "63D8C1",
    "boot": "243F61",
    "glove": "257B94",
    "mitt": "5BE1BC",
    "cuff": "E49C4E",
    "rim": "233A5F",
    "egg": "AEF6DE",
    "spot": "48C5B6",
}
# Native game units and feet-on-floor origin, shared with the rigid part rig.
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
        target[:] += (rgb(color) - target) * opacity[..., None]

    x, z = grid(FACE)
    muzzle = oval(x, z, 0, 48.5, 15.0, 7.0, 0.19)
    paint(head, "81DCBE", muzzle)
    for sign in (-1, 1):
        eye_x = sign * 9.9
        eye_z = 56.65
        slope = (x - eye_x) * sign * 0.21
        paint(head, "13536A", oval(x, z - slope, eye_x, eye_z, 6.0, 4.75))
        paint(head, "FFF6D8", oval(x, z - slope, eye_x, eye_z - 0.12, 5.05, 3.78))
        iris_x = eye_x - sign * 0.55
        paint(head, "86523C", oval(x, z, iris_x, eye_z, 3.45, 3.75))
        paint(head, "F8AA3D", oval(x, z, iris_x, eye_z - 0.22, 2.88, 3.19))
        paint(head, "223352", oval(x, z, iris_x, eye_z + 0.12, 1.68, 2.47))
        paint(head, "FFFDF3", oval(x, z, iris_x - 0.78, eye_z + 1.30, 0.84, 0.88))
        paint(head, "146E79", oval(x, z - slope, eye_x - sign * 0.9, 62.9, 4.45, 0.86))
        for j in range(3):
            pigment = oval(x, z, sign * (13.1 + j * 1.55), 49.8 + j * 0.64, 0.52, 0.50)
            paint(head, "1F8992", pigment)
        paint(head, "226A76", oval(x, z, sign * 2.7, 50.6, 0.53, 0.38))

    mouth_z = 46.7 + 0.14 * x * x + 0.04 * x
    smile = (1 - smooth(2.3, 4.3, abs(x))) * (1 - smooth(0.13, 0.41, abs(z - mouth_z)))
    paint(head, "235A65", smile)

    x, z = grid(BELLY)
    guard = np.maximum(abs(x) / 13.4, abs(z - 27.5) / 14) + 0.30 * abs(x * (z - 27.5)) / 170
    paint(body, "268E8B", 1 - smooth(0.87, 1.02, guard))
    paint(body, "B5E9CC", 1 - smooth(0.75, 0.90, guard))
    for height in (25.8, 30.2):
        seam = 1 - smooth(0.15, 0.44, abs(z - height - 0.022 * x * x))
        paint(body, "69BFB3", seam * (1 - smooth(0.74, 0.90, guard)))
    crest = abs(x) / 5.0 + abs(z - 35.0) / 4.0
    paint(body, "196E7E", 1 - smooth(0.82, 1.04, crest))
    paint(body, "ECC577", 1 - smooth(0.59, 0.81, crest))

    for index, tint in enumerate(PALETTE.values()):
        row, column = divmod(index, 8)
        u = column * TILE
        v = PANEL + row * TILE
        pixels[v : v + TILE, u : u + TILE, :3] = rgb(tint)

    image = bpy.data.images.new("Chaotuan_BaseColor", width=SIZE, height=SIZE, alpha=False)
    image.colorspace_settings.name = "sRGB"
    image.pixels.foreach_set(pixels.ravel())
    image.filepath_raw = str(output / "Chaotuan_BaseColor.png")
    image.file_format = "PNG"
    image.save()
    image.pack()
    return image


def material(image):
    mat = bpy.data.materials.new("Chaotuan painted color")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    shader = nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = 0.79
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
    """Close a set of cross-sections with single-vertex end caps."""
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
    """Each section is height, horizontal radius, depth radius, x, forward."""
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
    """A rounded volume with an optional tilt in the Y/Z plane."""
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
    # Flattened muzzle, swept crown and paired sail fins make a wide reef-dragon silhouette.
    profile(
        "Head", "face",
        [
            (39.5, 0, 0, 0, 1.1),
            (40.7, 10.4, 7.8, 0, 3.6),
            (43.0, 15.7, 11.6, 0, 5.0),
            (46.8, 19.6, 15.7, 0, 6.0),
            (51.4, 20.9, 16.8, 0, 4.4),
            (56.7, 19.9, 15.7, 0, 1.9),
            (61.8, 17.8, 14.6, 0, -0.1),
            (65.9, 14.0, 11.9, -0.4, -1.7),
            (68.5, 9.4, 8.3, -0.6, -2.1),
            (69.7, 4.8, 4.5, -0.8, -2.2),
            (70.1, 0, 0, -0.8, -2.2),
        ],
        segments=56, roundness=0.81,
    )
    profile(
        "Head", "deep_teal",
        [
            (62.7, 0, 0, -0.9, -3.3),
            (64.0, 6.0, 9.0, -0.8, -3.8),
            (69.1, 6.3, 10.8, -0.9, -6.4),
            (73.0, 4.8, 8.3, -1.0, -9.0),
            (76.1, 2.5, 4.8, -1.0, -11.4),
            (79.0, 0, 0, -1.2, -13.8),
        ],
        segments=26, roundness=0.83,
    )
    bulb("Head", "foam", (-1.1, 8.4, 70.0), (2.55, 7.5, 2.4), -0.34, 22, 10)
    for sign in (-1, 1):
        for x, y, z, radii, tilt, yaw in (
            (22.8, 3.4, 53.2, (8.8, 4.0, 4.75), -0.3, 0.46),
            (19.4, 5.2, 47.3, (6.4, 3.2, 3.25), 0.19, 0.42),
        ):
            bulb("Head", "deep_teal", (sign * x, y, z), radii, tilt, 24, 10, sign * yaw)
            bulb("Head", "coral", (sign * (x + 1.25), y - 2.0, z + 0.12),
                 (radii[0] * 0.76, radii[1] * 0.68, radii[2] * 0.71), tilt, 22, 10, sign * yaw)
        bulb("Head", "foam", (sign * 11.6, 11.2, 62.9), (4.1, 2.0, 1.15), -0.25, 16, 8, sign * 0.4)

    profile(
        "Body", "belly",
        [
            (6.5, 0, 0, 0, 0.0),
            (7.4, 8.7, 9.9, 0, 0.0),
            (10.1, 12.7, 12.7, 0, 0.4),
            (14.1, 15.2, 14.5, 0, 0.8),
            (20.0, 17.5, 16.1, 0, 1.3),
            (26.5, 19.6, 16.8, 0, 1.6),
            (33.5, 19.7, 15.6, 0, 0.8),
            (39.5, 16.5, 12.9, 0, 0.0),
            (44.2, 11.9, 10.2, 0, -0.4),
            (49.4, 8.6, 7.7, 0, -0.4),
            (50.4, 0, 0, 0, -0.4),
        ],
        segments=50, roundness=0.85,
    )
    # Harbour-patrol sash, brass clasp and throat scarf are worn gear.
    profile(
        "Body", "sash",
        [
            (12.1, 0, 0, 0, 0.5),
            (12.8, 14.6, 14.6, 0, 0.7),
            (15.1, 16.15, 15.9, 0, 0.8),
            (18.6, 17.3, 16.5, 0, 1.06),
            (20.4, 17.9, 16.35, 0, 1.22),
            (21.1, 0, 0, 0, 1.22),
        ],
        segments=44, roundness=0.86,
    )
    bulb("Body", "strap", (0, -17.3, 16.8), (6.15, 2.7, 4.25), 0.0, 22, 10)
    bulb("Body", "gold", (0, -19.4, 16.9), (4.35, 1.6, 3.0), 0.0, 24, 10)
    bulb("Body", "glove", (0, -20.7, 17.0), (1.88, 0.75, 1.95), 0.0, 14, 8)
    bulb("Body", "sash", (-15.0, 1.7, 15.0), (7.3, 4.2, 4.9), 0.21, 24, 12, 0.48)
    bulb("Body", "sash", (-18.2, 3.6, 11.6), (5.9, 2.65, 2.8), 0.18, 18, 8, 0.28)
    profile(
        "Body", "strap",
        [
            (39.0, 0, 0, 0, -0.1),
            (40.0, 15.7, 12.95, 0, -0.1),
            (42.8, 14.4, 12.2, 0, -0.4),
            (44.9, 11.7, 10.25, 0, -0.8),
            (45.6, 0, 0, 0, -0.8),
        ],
        segments=40, roundness=0.96,
    )
    bulb("Body", "coral", (2.4, -11.3, 41.2), (6.1, 2.6, 2.35), 0.11, 24, 10, -0.22)

    tail = (
        (9.0, 12.35, 7.7, 5.1), (15.0, 11.7, 6.2, 5.2),
        (21.0, 11.2, 4.6, 4.45), (26.0, 13.35, 3.65, 3.65),
        (30.4, 16.6, 2.86, 2.50), (33.65, 18.0, 1.7, 1.86),
        (35.5, 19.0, 0, 0),
    )
    rings = [
        [(0, y, z)]
        if width == 0
        else [
            (width * math.cos(a), y, z + height * math.sin(a))
            for a in (math.tau * i / 24 for i in range(24))
        ]
        for y, z, width, height in tail
    ]
    rings.insert(0, [(0, 6.0, 12.4)])
    rounded_shell("Body", "deep_teal", rings)
    for sign in (-1, 1):
        bulb("Body", "skin", (sign * 4.3, 34.5, 20.5), (6.6, 3.45, 2.75),
             0.26, 24, 11, sign * 0.44)
        bulb("Body", "foam", (sign * 7.1, 36.7, 21.25), (3.5, 2.3, 1.35),
             0.26, 18, 9, sign * 0.44)

    for side, sign in (("L", -1), ("R", 1)):
        arm = "Arm" + side
        leg = "Leg" + side
        profile(
            arm, "skin",
            [
                (16.6, 0, 0, sign * 23.0, 1.8),
                (18.1, 3.2, 3.8, sign * 23.2, 2.1),
                (20.2, 4.9, 5.6, sign * 23.6, 1.0),
                (24.8, 5.4, 5.9, sign * 23.5, 0.0),
                (29.0, 5.65, 6.25, sign * 21.9, -0.5),
                (34.0, 5.25, 6.1, sign * 19.25, -0.45),
                (38.2, 3.7, 4.65, sign * 16.4, -0.05),
                (40.6, 0, 0, sign * 14.6, 0),
            ],
            segments=28, roundness=0.89,
        )
        bulb(arm, "deep_teal", (sign * 20.0, 0.2, 34.3), (5.6, 6.7, 5.25), 0.13, 24, 10)
        bulb(arm, "gold", (sign * 23.85, -0.45, 25.6), (5.65, 6.04, 1.45), 0.05, 24, 10)
        for i in range(3):
            bulb(arm, "claw", (sign * (20.5 + i * 2.6), -4.68, 19.35 + i * 0.23),
                 (1.34, 1.49, 1.56), 0.32, 12, 8)

        profile(
            leg, "boot",
            [
                (0, 0, 0, sign * 9.4, 4.1),
                (0.20, 6.0, 7.2, sign * 9.55, 3.94),
                (1.4, 7.3, 9.5, sign * 9.6, 3.94),
                (4.2, 7.55, 9.9, sign * 9.65, 3.5),
                (7.1, 6.98, 7.9, sign * 9.5, 1.85),
                (11.7, 6.15, 6.9, sign * 9.05, 0.5),
                (15.2, 4.72, 5.5, sign * 8.3, -0.35),
                (16.0, 0, 0, sign * 8.0, -0.35),
            ],
            segments=32, roundness=0.78,
        )
        bulb(leg, "glove", (sign * 9.6, -8.3, 4.25), (6.95, 5.15, 3.4), 0.12, 24, 10)
        for i in (-1, 1):
            bulb(leg, "foam", (sign * 9.6 + i * 2.45, -12.8, 3.55),
                 (1.15, 1.0, 1.35), 0.26, 14, 8)

def make_props():
    for name, sign in (("Weapon", 1), ("WeaponL", -1)):
        bulb(name, "cuff", (sign * 23.2, -0.8, 23.4), (5.6, 6.3, 2.8))
        bulb(name, "glove", (sign * 23.9, -4.5, 17.4), (8.15, 8.6, 7.5))
        bulb(name, "rim", (sign * 23.9, -10.6, 17.9), (6.4, 3.86, 5.3))
        bulb(name, "mitt", (sign * 23.9, -13.45, 17.9), (4.9, 1.42, 3.58))
        bulb(name, "gold", (sign * 19.0, -7.6, 17.1), (3.1, 3.4, 3.65))
        for i in range(3):
            bulb(name, "mitt", (sign * (20.8 + i * 3.1), -10.8, 13.2),
                 (1.85, 2.35, 2.55), 0.15, 12, 8)

    profile(
        "WeaponSkill",
        "egg",
        [
            (11.3, 0, 0, 23.6, 9.8),
            (12.2, 3.7, 3.55, 23.6, 9.9),
            (14.1, 5.7, 5.45, 23.6, 9.9),
            (17.4, 6.2, 5.9, 23.6, 9.9),
            (20.4, 5.75, 5.55, 23.6, 9.9),
            (23.9, 4.0, 3.9, 23.6, 9.9),
            (26.1, 2.25, 2.2, 23.6, 9.9),
            (27, 0, 0, 23.6, 9.9),
        ],
        segments=28,
    )
    for center, radii in (
        ((21.6, -15.1, 18.9), (1.38, 0.6, 1.63)),
        ((26.8, -14.28, 17.4), (1.13, 0.6, 1.24)),
        ((24.6, -15.1, 20.5), (0.81, 0.54, 1.02)),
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
    assert abs(min(heights)) < 0.001 and abs(max(heights) - 79) < 0.001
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
    geometry = bpy.data.collections.new("Chaotuan")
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
    bpy.ops.wm.save_as_mainfile(filepath=str(output / "Chaotuan.blend"))
    roundtrip(output, triangles)
    (output / "validation.json").write_text(
        json.dumps({"triangles": triangles, "height": 79, "texture_size": [SIZE, SIZE],
                    "parts": list(parts), "roundtrip": True}, indent=2),
        encoding="utf-8",
    )
    print(f"PASS Chaotuan GLB round trip, {triangles} triangles, {len(parts)} mesh parts")


if __name__ == "__main__":
    main()
