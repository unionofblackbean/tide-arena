"""Build the playable Nailong model, painted atlas and review renders in Blender.

blender --background --python Characters/teamA/00/build_nailong.py -- Build/Nailong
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
SKIN = "FFD044"
PALETTE = {
    "skin": SKIN,
    "spine": "CE9037",
    "claw": "9B6136",
    "glove": "F6A824",
    "mitt": "FFDA63",
    "cuff": "39C9A5",
    "rim": "C98B28",
    "egg": "FFF0AF",
    "spot": "E9BC69",
}
# In the three-view reference, a 175 px standing height corresponds to 76 game units.
FACE = (-21.0, 34.0, 42.0, 44.0)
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
    for sign in (-1, 1):
        eye_x = sign * 8.0
        eye_z = 61.2
        paint(head, "DB9E44", oval(x, z, eye_x, eye_z, 4.15, 4.45, 0.15) * 0.58)
        paint(head, "FFF7D5", oval(x, z, eye_x, eye_z, 3.85, 4.14))
        iris_x = eye_x + 0.35
        paint(head, "184336", oval(x, z, iris_x, eye_z + 0.15, 3.34, 3.73, 0.06))
        iris = oval(x, z, iris_x, eye_z + 0.15, 3.05, 3.46)
        paint(head, "438B38", iris)
        paint(head, "8EC543", iris * (1 - smooth(58.2, 62.9, z)))
        paint(head, "142629", oval(x, z, iris_x + 0.15, eye_z + 0.47, 2.31, 2.72))
        paint(head, "FFFDF3", oval(x, z, iris_x - 0.87, eye_z + 1.66, 0.91, 1.03))
        paint(head, "DBF9CE", oval(x, z, iris_x + 1.16, eye_z - 1.26, 0.38, 0.43))
        paint(head, "F7AA4D", oval(x, z, sign * 13.2, 54.0, 3.52, 1.42, 0.65) * 0.52)

    # The smile is a painted line, following the surface when the head rotates.
    mouth_z = 51.9 + 0.11 * x * x + 0.05 * x
    smile = (1 - smooth(2.1, 4.25, abs(x))) * (1 - smooth(0.15, 0.39, abs(z - mouth_z)))
    paint(head, "9A4E24", smile)

    x, z = grid(BELLY)
    belly = oval(x, z, 0, 23.9, 13.3, 14.2, 0.07)
    paint(body, "F6C568", belly)
    paint(body, "FFF2B3", oval(x, z, 0, 24.7, 12.65, 13.35, 0.10))
    paint(body, "FFF7C4", oval(x, z, 0, 27.15, 11.5, 9.55, 0.36) * 0.43)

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


def profile(group, paint, sections, segments=36):
    """Each section is height, horizontal radius, depth radius, x, forward."""
    rings = []
    for z, width, depth, x, forward in sections:
        if width == 0:
            rings.append([(x, -forward, z)])
        else:
            rings.append(
                [
                    (x + width * math.cos(a), -forward - depth * math.sin(a), z)
                    for a in (math.tau * i / segments for i in range(segments))
                ]
            )
    rounded_shell(group, paint, rings)


def bulb(group, paint, center, radii, tilt=0.0, segments=20, bands=12):
    """A rounded volume with an optional tilt in the Y/Z plane."""
    origin = Vector(center)
    rotation = Matrix.Rotation(tilt, 3, "X")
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
    # Reference front: nearly square rounded head, wider at the low cheeks.
    profile(
        "Head",
        "face",
        [
            (40.7, 0, 0, 0, 2.8),
            (41.6, 8.4, 8.2, 0, 3.6),
            (44, 14.9, 13.5, 0, 3.8),
            (47.5, 17.6, 16.0, 0, 3.2),
            (52.0, 18.8, 17.1, 0, 2.4),
            (57.2, 18.9, 17.4, 0, 1.2),
            (62.6, 18.35, 16.7, 0, 0.5),
            (67.3, 16.6, 15.0, 0, 0),
            (71.0, 13.4, 12.2, 0, -0.4),
            (74.0, 9.0, 8.2, 0, -0.7),
            (75.5, 4.9, 4.4, 0, -0.7),
            (76, 0, 0, 0, -0.7),
        ],
        segments=56,
    )
    for depth, z, width in ((12.9, 68.0, 3.3), (15.7, 61.2, 3.6), (16.6, 54.4, 3.35)):
        bulb("Head", "spine", (0, depth, z), (width, 3.55, 2.9), -0.42, 20, 10)

    profile(
        "Body",
        "belly",
        [
            (6.2, 0, 0, 0, 0.5),
            (7.0, 9.1, 10.4, 0, 0.6),
            (9.1, 13.7, 13.8, 0, 1.2),
            (13.5, 17.0, 16.2, 0, 1.9),
            (19, 18.6, 18.0, 0, 2.2),
            (24.7, 19.1, 18.2, 0, 2.3),
            (30, 18.4, 16.6, 0, 1.8),
            (35.3, 16.3, 14.3, 0, 0.5),
            (40.0, 13.2, 11.9, 0, -0.6),
            (45.8, 11.8, 10.9, 0, -0.5),
            (49.6, 8.7, 8.6, 0, 0),
            (50.5, 0, 0, 0, 0),
        ],
        segments=52,
    )
    tail = (
        (10.0, 10.0, 7.5, 8.1),
        (16.0, 9.2, 6.6, 6.9),
        (21.6, 9.7, 5.1, 5.7),
        (26.1, 11.1, 3.7, 4.2),
        (29.4, 13.2, 2.25, 2.8),
        (31.0, 15.6, 0.98, 1.38),
        (31.2, 17.0, 0, 0),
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
    rings.insert(0, [(0, 6.0, 12.0)])
    rounded_shell("Body", "skin", rings)

    for side, sign in (("L", -1), ("R", 1)):
        arm = "Arm" + side
        leg = "Leg" + side
        profile(
            arm,
            "skin",
            [
                (17.4, 0, 0, sign * 23.0, 2.3),
                (18.1, 2.5, 2.9, sign * 23.2, 2.1),
                (20.0, 4.45, 4.85, sign * 23.3, 1.1),
                (23.6, 5.20, 5.8, sign * 23.3, 0.1),
                (28.3, 5.5, 6.35, sign * 21.9, -0.8),
                (34, 5.1, 6.3, sign * 18.8, -0.5),
                (38, 3.9, 4.7, sign * 16.1, 0),
                (40.8, 0, 0, sign * 14.5, 0),
            ],
            segments=28,
        )
        for i in range(3):
            bulb(arm, "claw", (sign * (20.7 + i * 2.45), -4.4, 19.45 + i * 0.35),
                 (1.21, 1.41, 1.68), 0.31, 12, 8)

        profile(
            leg,
            "skin",
            [
                (0, 0, 0, sign * 9.9, 3.2),
                (0.20, 6.4, 8.4, sign * 9.9, 3.2),
                (1.32, 7.3, 9.8, sign * 9.9, 3.45),
                (4.0, 7.6, 9.8, sign * 9.9, 3.2),
                (7.0, 6.9, 8.3, sign * 9.8, 1.7),
                (11.4, 6.2, 7.45, sign * 9.15, 0),
                (15.6, 4.7, 5.5, sign * 8.6, -0.4),
                (17.3, 0, 0, sign * 8.1, -0.4),
            ],
            segments=32,
        )
        for i in range(3):
            bulb(leg, "claw", (sign * 9.9 + (i - 1) * 3.45, -12.35, 2.65),
                 (1.54, 1.75, 1.92), 0.26, 14, 8)


def make_props():
    for name, sign in (("Weapon", 1), ("WeaponL", -1)):
        bulb(name, "cuff", (sign * 23.2, -0.8, 23.4), (5.6, 6.3, 2.8))
        bulb(name, "glove", (sign * 23.9, -4.5, 17.4), (8.15, 8.6, 7.5))
        bulb(name, "mitt", (sign * 23.9, -10.6, 17.9), (6.0, 3.4, 5.15))
        bulb(name, "rim", (sign * 19.0, -7.6, 17.1), (3.1, 3.4, 3.65))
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
    assert abs(min(heights)) < 0.001 and abs(max(heights) - 76) < 0.001
    assert count < 18000, count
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
        json.dumps({"triangles": triangles, "height": 76, "texture_size": [SIZE, SIZE],
                    "parts": list(parts), "roundtrip": True}, indent=2),
        encoding="utf-8",
    )
    print(f"PASS Nailong GLB round trip, {triangles} triangles, {len(parts)} mesh parts")


if __name__ == "__main__":
    main()
