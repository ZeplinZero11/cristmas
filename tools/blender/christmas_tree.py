"""Генератор главной ёлки лобби для Blender (запуск без интерфейса).

    blender --background --factory-startup --python tools/blender/christmas_tree.py -- [--render] [--export]

Что строит (1 единица Blender = 1 стад Roblox, ось Z вверх):
  Trunk        ствол с корневым расширением
  Core         тёмный внутренний конус: сквозь ветки не видно неба
  FoliageLow / FoliageMid / FoliageTop
               лапы из «пучков» хвои, разбиты по высоте, чтобы каждая
               часть была меньше лимита Roblox (20 000 треугольников)
  Snow         снег на верхней стороне части лап
  Star         объёмная пятиконечная звезда

Игрушки и лампочки гирлянды в FBX не входят: их ставит игра (они
появляются по мере выполнения общего заказа и мигают). Точки для них
находятся лучами к поверхности хвои и записываются в
src/server/Map/ChristmasTreeLayout.luau — поэтому игрушка всегда висит
на ветке, а не в воздухе.
"""

import json
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(ROOT, "build", "blender")
LAYOUT_PATH = os.path.join(ROOT, "src", "server", "Map", "ChristmasTreeLayout.luau")

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
DO_RENDER = "--render" in ARGS
DO_EXPORT = "--export" in ARGS

SEED = 20261213
rng = random.Random(SEED)

# --- Пропорции ------------------------------------------------------------
H = 60.0             # верх хвои
H0 = 7.5             # первая мутовка (ниже виден ствол)
R_BASE = 17.0        # длина нижних лап
WHORLS = 20
TRI_LIMIT = 19000


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def new_object(name, bm):
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    for poly in mesh.polygons:
        poly.use_smooth = True
    return obj


def tri_count(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def jitter(verts, amount, center):
    for v in verts:
        offset = v.co - center
        v.co = center + offset * (1 + rng.uniform(-amount, amount))


def clump(bm, center, size, direction, subdivisions=1, rough=0.22):
    """Пучок хвои: сплюснутый и вытянутый вдоль лапы икосаэдр."""
    yaw = math.atan2(direction.y, direction.x)
    pitch = math.atan2(direction.z, math.hypot(direction.x, direction.y))
    rot = Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(-pitch, 4, "Y")
    scale = Matrix.Diagonal((size.x, size.y, size.z, 1))
    mat = Matrix.Translation(center) @ rot @ scale
    verts = bmesh.ops.create_icosphere(bm, subdivisions=subdivisions, radius=1.0, matrix=mat)["verts"]
    jitter(verts, rough, center)
    # Кончики хвои чуть вниз: лапа «тяжёлая».
    for v in verts:
        if v.co.z < center.z:
            v.co.z -= size.z * 0.15
    return verts


def lathe(bm, profile, segments, noise=0.0):
    """Тело вращения по профилю [(z, r)], с шумом радиуса."""
    rings = []
    for z, r in profile:
        ring = []
        for i in range(segments):
            a = i / segments * math.tau
            rr = r * (1 + rng.uniform(-noise, noise)) if r > 0 else 0
            ring.append(bm.verts.new((math.cos(a) * rr, math.sin(a) * rr, z)))
        rings.append(ring)
    for k in range(len(rings) - 1):
        a, b = rings[k], rings[k + 1]
        for i in range(segments):
            j = (i + 1) % segments
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    return rings


def envelope(z):
    """Радиус силуэта ёлки на высоте z (по кончикам лап)."""
    t = max(0.0, min(1.0, (z - H0) / (H - H0)))
    return R_BASE * (1 - t) ** 0.92 + 1.0


def build_tree():
    trunk_bm = bmesh.new()
    lathe(trunk_bm, [(0, 3.4), (0.8, 2.6), (2.5, 2.2), (H * 0.55, 1.4), (H * 0.95, 0.35)], 14, noise=0.05)
    trunk = new_object("Trunk", trunk_bm)

    core_bm = bmesh.new()
    profile = []
    for k in range(13):
        z = H0 - 0.5 + (H - 1.5 - H0) * k / 12
        profile.append((z, max(0.4, envelope(z) * 0.5)))
    lathe(core_bm, profile, 26, noise=0.12)
    core = new_object("Core", core_bm)

    # Хвоя собирается в две группы: тёмная середина лап и светлые кончики.
    # Каждая группа режется на части по лимиту треугольников Roblox.
    groups = {"Inner": [bmesh.new()], "Tips": [bmesh.new()]}

    def bucket(group, need):
        current = groups[group][-1]
        if sum(len(f.verts) - 2 for f in current.faces) + need > TRI_LIMIT:
            current = bmesh.new()
            groups[group].append(current)
        return current

    snow_bm = bmesh.new()
    golden = math.pi * (3 - math.sqrt(5))

    for w in range(WHORLS):
        t = w / (WHORLS - 1)
        z = H0 + (H - 2.5 - H0) * (t ** 0.93)
        length = envelope(z) * rng.uniform(0.92, 1.04)
        count = max(5, round(6 + 7 * (1 - t)))
        base_angle = w * golden * 3
        for b in range(count):
            a = base_angle + b / count * math.tau + rng.uniform(-0.15, 0.15)
            d = Vector((math.cos(a), math.sin(a), 0))
            side = Vector((-d.y, d.x, 0))
            seg = max(2, round(length / 2.1))
            prev = None
            for s_i in range(seg + 1):
                s = 0.18 + 0.82 * s_i / seg
                # Лапа: сначала чуть вверх, к середине провисает, кончик поднят.
                droop = 0.05 if t < 0.15 else 0.10
                drop = length * (droop * s - 0.32 * s * s + 0.15 * s ** 3)
                p = d * (length * s) + Vector((0, 0, z + drop))
                p += Vector((rng.uniform(-0.25, 0.25), rng.uniform(-0.25, 0.25), 0))
                direction = ((p - prev) if prev is not None else d).normalized()
                prev = p
                girth = 1.0 + 0.12 * length * max(0.25, 1 - abs(s - 0.42) * 1.5) + 0.3
                # Кончик лапы вытянут и заострён: силуэт ёлки «колючий».
                stretch = 1.35 + (0.9 if s_i == seg else 0)
                size = Vector((girth * stretch, girth * 0.95, girth * 0.55))
                is_tip = s > 0.68
                group = "Tips" if is_tip else "Inner"
                clump(bucket(group, 80), p, size, direction)
                # Боковые веточки: заполняют просветы между лапами.
                if 0.3 < s < 0.95:
                    for sign in (-1, 1):
                        twig_len = (0.15 * length * (1.1 - s) + 1.0) * rng.uniform(0.8, 1.15)
                        twig_dir = (direction * 1.2 + side * sign * 0.8).normalized()
                        twig_dir.z -= 0.12
                        q = p + twig_dir * twig_len
                        tsize = Vector((girth * 0.95, girth * 0.7, girth * 0.42))
                        clump(bucket(group, 20), q, tsize, twig_dir, subdivisions=0, rough=0.3)
                        if is_tip and rng.random() < 0.35:
                            clump(snow_bm, q + Vector((0, 0, tsize.z * 0.55)),
                                  Vector((tsize.x * 0.7, tsize.y * 0.7, tsize.z * 0.35)), twig_dir, rough=0.1)
                if s > 0.4 and rng.random() < 0.55:
                    snow_size = Vector((size.x * 0.72, size.y * 0.72, size.z * 0.36))
                    clump(snow_bm, p + Vector((0, 0, size.z * 0.5)), snow_size, direction, rough=0.12)

    objects = [trunk, core]
    for group, meshes in groups.items():
        for i, bm in enumerate(meshes):
            objects.append(new_object("%s%d" % (group, i + 1), bm))
    snow = new_object("Snow", snow_bm)
    objects.append(snow)

    # Звезда: десять лучей в плоскости XZ, объём за счёт двух вершин.
    star_bm = bmesh.new()
    star_z = H + 3.2
    outer, inner, depth = 4.6, 1.9, 1.5
    ring = []
    for i in range(10):
        a = math.pi / 2 + i * math.pi / 5
        r = outer if i % 2 == 0 else inner
        ring.append(star_bm.verts.new((math.cos(a) * r, 0, star_z + math.sin(a) * r)))
    front = star_bm.verts.new((0, -depth, star_z))
    back = star_bm.verts.new((0, depth, star_z))
    for i in range(10):
        j = (i + 1) % 10
        star_bm.faces.new((front, ring[j], ring[i]))
        star_bm.faces.new((back, ring[i], ring[j]))
    star = new_object("Star", star_bm)
    for poly in star.data.polygons:
        poly.use_smooth = False
    objects.append(star)
    return objects, star_z


def bvh_for(objects):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    bm = bmesh.new()
    for obj in objects:
        tmp = bmesh.new()
        tmp.from_object(obj, depsgraph)
        tmp.transform(obj.matrix_world)
        mesh = bpy.data.meshes.new("tmp")
        tmp.to_mesh(mesh)
        bm.from_mesh(mesh)
        bpy.data.meshes.remove(mesh)
        tmp.free()
    tree = BVHTree.FromBMesh(bm)
    bm.free()
    return tree


def surface_point(bvh, angle, z):
    """Луч снаружи к оси ствола: первая точка на хвое."""
    origin = Vector((math.cos(angle) * (R_BASE + 10), math.sin(angle) * (R_BASE + 10), z))
    direction = Vector((-math.cos(angle), -math.sin(angle), 0))
    hit, normal, _, _ = bvh.ray_cast(origin, direction, R_BASE + 12)
    return hit, normal


def place_decorations(bvh):
    ornaments = []
    attempts = 0
    min_gap = 3.6
    while len(ornaments) < 96 and attempts < 6000:
        attempts += 1
        z = H0 + 0.5 + (H - 5 - H0) * math.sqrt(rng.random()) if rng.random() < 0.15 else rng.uniform(H0 + 0.5, H - 4)
        angle = rng.uniform(0, math.tau)
        hit, normal = surface_point(bvh, angle, z)
        if hit is None:
            continue
        radius = rng.choice((0.9, 1.1, 1.1, 1.35, 1.6)) * (1.15 - 0.45 * (z - H0) / (H - H0))
        # Шар наполовину утоплен в хвою: висит на ветке, а не парит рядом.
        outward = Vector((normal.x, normal.y, 0)).normalized() if normal.length > 0 else Vector((math.cos(angle), math.sin(angle), 0))
        center = hit + outward * radius * 0.35 - Vector((0, 0, radius * 0.3))
        if any((center - Vector(o["p"])).length < min_gap + o["r"] + radius for o in ornaments):
            continue
        ornaments.append({"p": tuple(center), "r": radius})

    # Порядок появления: снизу вверх с небольшим перемешиванием —
    # по мере общего заказа ёлка наряжается от подножия к звезде.
    ornaments.sort(key=lambda o: o["p"][2] + rng.uniform(-4, 4))

    bulbs = []
    turns = 6.5
    steps = 150
    for i in range(steps):
        u = i / (steps - 1)
        z = H0 + 0.8 + (H - 4.5 - H0) * u
        angle = u * turns * math.tau
        hit, normal = surface_point(bvh, angle, z)
        if hit is None:
            continue
        outward = Vector((math.cos(angle), math.sin(angle), 0))
        p = hit + outward * 0.25
        if bulbs and (p - Vector(bulbs[-1])).length < 1.6:
            continue
        bulbs.append(tuple(p))
    return ornaments, bulbs


def to_roblox(p):
    # Blender (Z вверх) -> Roblox (Y вверх). Проверено по импорту в Studio
    # (центры частей): 3D Importer поворачивает FBX на 180° вокруг вертикали,
    # поэтому x -> -x, а Blender Y -> Roblox Z.
    return (-p[0], p[2], p[1])


def write_layout(ornaments, bulbs, star_z):
    def v3(p):
        x, y, z = to_roblox(p)
        return "Vector3.new(%.2f, %.2f, %.2f)" % (x, y, z)

    lines = [
        "-- СГЕНЕРИРОВАНО tools/blender/christmas_tree.py — не править руками.",
        "-- Координаты в стадах относительно основания ствола, ёлка высотой Height.",
        "-- Ornaments идут в порядке появления (снизу вверх).",
        "return {",
        "\tHeight = %.2f," % H,
        "\tStarHeight = %.2f," % star_z,
        "\tOrnaments = {",
    ]
    for o in ornaments:
        lines.append("\t\t{ Position = %s, Radius = %.2f }," % (v3(o["p"]), o["r"]))
    lines.append("\t},")
    lines.append("\tBulbs = {")
    for b in bulbs:
        lines.append("\t\t%s," % v3(b))
    lines.append("\t},")
    lines.append("}")
    with open(LAYOUT_PATH, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")


def material(name, color, rough=0.8, metal=0.0, emission=None, strength=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if emission:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1)
        bsdf.inputs["Emission Strength"].default_value = strength
    return mat


def srgb(r, g, b):
    def lin(c):
        c /= 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(r), lin(g), lin(b))


def setup_preview(objects, ornaments, bulbs):
    mats = {
        "Trunk": material("Bark", srgb(84, 56, 38), 0.9),
        "Core": material("Deep", srgb(16, 44, 30), 0.9),
        "Inner": material("Fir", srgb(28, 76, 48), 0.85),
        "Tips": material("FirTips", srgb(44, 104, 64), 0.85),
        "Snow": material("Snow", srgb(240, 246, 255), 0.6),
        "Star": material("Star", srgb(255, 205, 90), 0.3, 1.0, srgb(255, 200, 90), 4.0),
    }
    for obj in objects:
        key = obj.name.rstrip("0123456789")
        obj.data.materials.append(mats[key])

    palette = [srgb(196, 30, 58), srgb(230, 176, 60), srgb(200, 210, 225), srgb(40, 80, 160), srgb(130, 30, 90)]
    orn_mats = [material("Orn%d" % i, c, 0.18, 0.85) for i, c in enumerate(palette)]
    for i, o in enumerate(ornaments):
        bpy.ops.mesh.primitive_uv_sphere_add(radius=o["r"], location=o["p"], segments=16, ring_count=8)
        bpy.context.object.data.materials.append(orn_mats[i % len(orn_mats)])
    bulb_mat = material("Bulb", srgb(255, 220, 150), 0.4, 0, srgb(255, 210, 140), 12.0)
    for p in bulbs:
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.35, location=p, segments=8, ring_count=4)
        bpy.context.object.data.materials.append(bulb_mat)

    bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, 0))
    bpy.context.object.data.materials.append(material("Floor", srgb(200, 190, 170), 0.6))

    scene = bpy.context.scene
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (*srgb(20, 26, 48), 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.6
    scene.world = world

    sun = bpy.data.lights.new("Sun", "SUN")
    sun.energy = 2.2
    sun_obj = bpy.data.objects.new("Sun", sun)
    sun_obj.rotation_euler = (math.radians(55), 0, math.radians(-30))
    scene.collection.objects.link(sun_obj)

    fill = bpy.data.lights.new("Fill", "AREA")
    fill.energy = 60000
    fill.size = 40
    fill.color = srgb(255, 200, 150)
    fill_obj = bpy.data.objects.new("Fill", fill)
    fill_obj.location = (0, -60, 20)
    fill_obj.rotation_euler = (math.radians(80), 0, 0)
    scene.collection.objects.link(fill_obj)

    cam = bpy.data.cameras.new("Cam")
    cam.lens = 50
    cam_obj = bpy.data.objects.new("Cam", cam)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 900
    scene.render.resolution_y = 1200
    scene.view_settings.view_transform = "AgX"
    return cam_obj


def render_views(cam_obj):
    views = {
        "front": ((0, -118, 30), (0, 0, 31)),
        "angle": ((80, -80, 52), (0, 0, 30)),
        "close": ((18, -34, 14), (0, 0, 14)),
    }
    for name, (loc, target) in views.items():
        cam_obj.location = loc
        direction = Vector(target) - Vector(loc)
        cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        bpy.context.scene.render.filepath = os.path.join(OUT_DIR, "preview_%s.png" % name)
        bpy.ops.render.render(write_still=True)


def export_fbx(objects):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.ops.export_scene.fbx(
        filepath=os.path.join(OUT_DIR, "ChristmasTree.fbx"),
        use_selection=True,
        object_types={"MESH"},
        axis_forward="-Z",
        axis_up="Y",
        apply_unit_scale=True,
        bake_space_transform=True,
        mesh_smooth_type="FACE",
        use_mesh_modifiers=True,
        add_leaf_bones=False,
    )


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    clear_scene()
    objects, star_z = build_tree()
    for obj in objects:
        n = tri_count(obj)
        print("TREE| %-11s %6d tris%s" % (obj.name, n, "  <-- OVER LIMIT" if n > TRI_LIMIT else ""))
    bvh = bvh_for([o for o in objects if o.name.startswith(("Inner", "Tips")) or o.name == "Core"])
    ornaments, bulbs = place_decorations(bvh)
    print("TREE| ornaments=%d bulbs=%d" % (len(ornaments), len(bulbs)))
    write_layout(ornaments, bulbs, star_z)
    if DO_EXPORT:
        export_fbx(objects)
        print("TREE| exported", os.path.join(OUT_DIR, "ChristmasTree.fbx"))
    if DO_RENDER:
        cam = setup_preview(objects, ornaments, bulbs)
        render_views(cam)
        print("TREE| rendered previews to", OUT_DIR)


main()
