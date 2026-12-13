"""Набор сказочных деталей «Златозимья» для Blender (запуск без интерфейса).

    blender --background --factory-startup --python tools/blender/fairytale_kit.py -- [--render] [--export]

Каждая деталь строится в начале координат: основание на z = 0, «лицо»
смотрит в -Y (в Roblox это LookVector). 1 единица = 1 стад.

Имя объекта: <Деталь>_<Материал>. Материал (Gold, Marble, Iron, Wood,
Ruby, Glass, Leaves, White, Velvet, Snow, WoodDark) игра задаёт сама:
в FBX материалов нет. Части одной детали собираются в модель по префиксу.

Точки, которые нужны коду (свечи люстры, стекло фонаря), пишутся в
src/server/Map/FairytaleKitLayout.luau.
"""

import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(ROOT, "build", "blender")
LAYOUT_PATH = os.path.join(ROOT, "src", "server", "Map", "FairytaleKitLayout.luau")
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
DO_RENDER = "--render" in ARGS
DO_EXPORT = "--export" in ARGS

rng = random.Random(1213)
TRI_LIMIT = 19000
OBJECTS = []
LAYOUT = {}


# --- Геометрия ----------------------------------------------------------------

def new_object(name, bm, smooth=True):
    mesh = bpy.data.meshes.new(name)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    # Треугольники и наружные нормали: невыпуклые многоугольники (борт саней)
    # иначе выворачиваются и рисуются чёрными.
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    for poly in mesh.polygons:
        poly.use_smooth = smooth
    OBJECTS.append(obj)
    return obj


def lathe(bm, profile, segments=24, flutes=0, flute_depth=0.0, offset=Vector()):
    """Тело вращения по профилю [(z, r)]; flutes — каннелюры колонны."""
    rings = []
    for z, r, *rest in profile:
        fluted = rest[0] if rest else False
        ring = []
        for i in range(segments):
            a = i / segments * math.tau
            rr = r
            if fluted and flutes:
                rr = r * (1 - flute_depth * (0.5 + 0.5 * math.cos(a * flutes)))
            ring.append(bm.verts.new(offset + Vector((math.cos(a) * rr, math.sin(a) * rr, z))))
        rings.append(ring)
    for k in range(len(rings) - 1):
        a, b = rings[k], rings[k + 1]
        for i in range(segments):
            j = (i + 1) % segments
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if profile[0][1] > 0:
        bm.faces.new(list(reversed(rings[0])))
    if profile[-1][1] > 0:
        bm.faces.new(rings[-1])


def tube(bm, points, radius, segments=10, closed=False, radius_fn=None, square=False):
    """Труба вдоль ломаной с параллельным переносом рамки (без перекрутов)."""
    pts = [Vector(p) for p in points]
    n = len(pts)
    tangents = []
    for i in range(n):
        if closed:
            t = pts[(i + 1) % n] - pts[(i - 1) % n]
        elif i == 0:
            t = pts[1] - pts[0]
        elif i == n - 1:
            t = pts[-1] - pts[-2]
        else:
            t = pts[i + 1] - pts[i - 1]
        tangents.append(t.normalized())
    ref = Vector((0, 0, 1)) if abs(tangents[0].z) < 0.9 else Vector((1, 0, 0))
    normal = tangents[0].cross(ref).normalized()
    rings = []
    segs = 4 if square else segments
    for i in range(n):
        if i > 0:
            axis = tangents[i - 1].cross(tangents[i])
            if axis.length > 1e-6:
                angle = tangents[i - 1].angle(tangents[i])
                normal = (Matrix.Rotation(angle, 3, axis.normalized()) @ normal).normalized()
        binormal = tangents[i].cross(normal)
        r = radius_fn(i / max(1, n - 1)) if radius_fn else radius
        ring = []
        for k in range(segs):
            a = k / segs * math.tau + (math.pi / 4 if square else 0)
            ring.append(bm.verts.new(pts[i] + (normal * math.cos(a) + binormal * math.sin(a)) * r))
        rings.append(ring)
    count = n if closed else n - 1
    for i in range(count):
        a, b = rings[i], rings[(i + 1) % n]
        for k in range(segs):
            j = (k + 1) % segs
            bm.faces.new((a[k], a[j], b[j], b[k]))
    if not closed:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])


def box(bm, center, size, rot=None):
    mat = Matrix.Translation(Vector(center)) @ (rot or Matrix.Identity(4)) @ Matrix.Diagonal((*size, 1))
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat)


def sphere(bm, center, size, subdiv=2):
    mat = Matrix.Translation(Vector(center)) @ Matrix.Diagonal((*size, 1))
    return bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0, matrix=mat)["verts"]


def arc(center, radius, a0, a1, steps, plane="XZ"):
    pts = []
    for i in range(steps + 1):
        a = a0 + (a1 - a0) * i / steps
        if plane == "XZ":
            pts.append(Vector(center) + Vector((math.cos(a) * radius, 0, math.sin(a) * radius)))
        else:  # YZ
            pts.append(Vector(center) + Vector((0, math.cos(a) * radius, math.sin(a) * radius)))
    return pts


def scroll(center, r0, turns, steps, plane="XZ", start=0.0, direction=1):
    """Спираль-завиток (волюта)."""
    pts = []
    for i in range(steps + 1):
        u = i / steps
        a = start + direction * u * turns * math.tau
        r = r0 * (1 - 0.82 * u)
        if plane == "XZ":
            pts.append(Vector(center) + Vector((math.cos(a) * r, 0, math.sin(a) * r)))
        else:
            pts.append(Vector(center) + Vector((0, math.cos(a) * r, math.sin(a) * r)))
    return pts


# --- Детали ----------------------------------------------------------------------

def column_profile(height, radius, base=1.0, fluted=True):
    h = height
    return [
        (0, radius * 1.65), (base * 0.7, radius * 1.65), (base * 0.7, radius * 1.45),
        (base, radius * 1.35), (base * 1.25, radius * 1.15),
        (base * 1.3, radius, fluted), (h - base * 1.6, radius * 0.9, fluted),
        (h - base * 1.55, radius * 1.05), (h - base * 1.2, radius * 1.05),
        (h - base * 1.1, radius * 1.3), (h - base * 0.55, radius * 1.55),
        (h - base * 0.5, radius * 1.75), (h, radius * 1.75),
    ]


def build_arch():
    """Портал станции: две колонны, двойная арка, замковый камень, завитки."""
    marble, gold = bmesh.new(), bmesh.new()
    half, col_h, r = 11.0, 18.0, 1.15
    for side in (-1, 1):
        lathe(marble, column_profile(col_h, r), 20, flutes=10, flute_depth=0.14, offset=Vector((side * half, 0, 0)))
        box(gold, (side * half, 0, 0.35), (4.2, 4.2, 0.7))
        tube(gold, scroll((side * (half + 2.2), 0, col_h - 2.4), 1.4, 1.3, 26, start=math.pi if side > 0 else 0, direction=-side), 0.28)
    tube(gold, arc((0, 0, col_h + 0.2), half, 0, math.pi, 40), 0.95)
    tube(gold, arc((0, 0, col_h + 0.2), half + 2.1, 0, math.pi, 44), 0.45)
    for i in range(1, 12):
        a = i / 12 * math.pi
        inner = Vector((math.cos(a) * (half + 0.6), 0, col_h + 0.2 + math.sin(a) * (half + 0.6)))
        outer = Vector((math.cos(a) * (half + 1.9), 0, col_h + 0.2 + math.sin(a) * (half + 1.9)))
        tube(gold, [inner, outer], 0.22, 6)
    box(gold, (0, 0, col_h + half + 1.4), (2.4, 2.2, 3.2), Matrix.Rotation(math.radians(45), 4, "Y"))
    sphere(gold, (0, 0, col_h + half + 4.1), (1.2, 1.2, 1.2))
    new_object("Arch_Marble", marble)
    new_object("Arch_Gold", gold)


def build_frame(name, w, h):
    """Резная рама: профиль, розетки по углам, гребень со звездой наверху."""
    gold = bmesh.new()
    hw, hh = w / 2 + 0.9, h / 2 + 0.9
    loop = [(-hw, 0, -hh), (hw, 0, -hh), (hw, 0, hh), (-hw, 0, hh)]
    tube(gold, loop, 0.95, closed=True, square=True)
    loop2 = [(-hw - 1.3, 0.25, -hh - 1.3), (hw + 1.3, 0.25, -hh - 1.3), (hw + 1.3, 0.25, hh + 1.3), (-hw - 1.3, 0.25, hh + 1.3)]
    tube(gold, loop2, 0.42, closed=True, segments=8)
    for sx in (-1, 1):
        for sz in (-1, 1):
            sphere(gold, (sx * (hw + 0.6), -0.4, sz * (hh + 0.6)), (1.5, 0.8, 1.5))
    crest_w = min(w * 0.42, 14)
    for side in (-1, 1):
        pts = []
        for i in range(25):
            u = i / 24
            x = side * (crest_w * (1 - u) + 1.2)
            z = hh + 1.0 + math.sin(u * math.pi) * 2.2 + u * 1.6
            pts.append((x, 0, z))
        tube(gold, pts, 0.42)
        tube(gold, scroll((side * (crest_w + 1.6), 0, hh + 2.4), 1.3, 1.2, 22, start=0 if side > 0 else math.pi, direction=side), 0.3)
    # Звезда-навершие.
    star = []
    for i in range(10):
        a = math.pi / 2 + i * math.pi / 5
        rr = 2.2 if i % 2 == 0 else 0.95
        star.append(gold.verts.new((math.cos(a) * rr, 0, hh + 5.4 + math.sin(a) * rr)))
    front = gold.verts.new((0, -0.8, hh + 5.4))
    back = gold.verts.new((0, 0.8, hh + 5.4))
    for i in range(10):
        j = (i + 1) % 10
        gold.faces.new((front, star[j], star[i]))
        gold.faces.new((back, star[i], star[j]))
    # Опоры-балясины до пола (рама стоит, а не висит).
    new_object(name + "_Gold", gold)
    LAYOUT[name] = {"InnerW": w, "InnerH": h}


def build_post():
    """Резной столбик-балясина высотой 17 (опора рам и табло)."""
    wood, gold = bmesh.new(), bmesh.new()
    prof = [(0, 1.6), (0.8, 1.6), (0.9, 1.2), (2.2, 0.85), (3.2, 1.25), (4.0, 0.8),
            (12.5, 0.65, True), (13.4, 1.0), (14.2, 0.7), (16.2, 0.95), (17, 0.95)]
    lathe(wood, prof, 16, flutes=8, flute_depth=0.18)
    for z in (0.85, 3.6, 13.8):
        lathe(gold, [(z - 0.25, 1.15), (z + 0.25, 1.15)], 16)
    new_object("Post_WoodDark", wood)
    new_object("Post_Gold", gold)


def build_lamp():
    """Кованый фонарь высотой 14: база, витой столб, кронштейны, фонарь-клетка."""
    iron, glass = bmesh.new(), bmesh.new()
    prof = [(0, 1.5), (0.6, 1.5), (0.8, 1.1), (1.6, 0.75), (2.0, 0.95), (2.4, 0.45),
            (10.6, 0.32, True), (11.0, 0.55), (11.3, 0.4)]
    lathe(iron, prof, 12, flutes=6, flute_depth=0.25)
    for side in (-1, 1):
        tube(iron, scroll((side * 1.1, 0, 9.2), 1.0, 1.1, 20, start=math.pi if side > 0 else 0, direction=-side), 0.12, 6)
    base_z, top_z, hw = 11.3, 14.0, 0.95
    for sx in (-1, 1):
        for sy in (-1, 1):
            tube(iron, [(sx * hw, sy * hw, base_z), (sx * hw * 1.25, sy * hw * 1.25, top_z)], 0.1, 6)
    box(iron, (0, 0, base_z), (2.3, 2.3, 0.3))
    roof = [(top_z, 1.75), (top_z + 0.25, 1.75), (top_z + 1.4, 0.35), (top_z + 1.6, 0.2), (top_z + 2.0, 0.0)]
    lathe(iron, roof, 4)
    sphere(iron, (0, 0, top_z + 2.15), (0.32, 0.32, 0.32), 1)
    lathe(glass, [(base_z + 0.15, 0.85), (top_z - 0.05, 1.12)], 4)
    new_object("Lamp_Iron", iron)
    new_object("Lamp_Glass", glass, smooth=False)
    LAYOUT["LampLight"] = (0, 0, (base_z + top_z) / 2)


def build_sleigh():
    """Сани: корпус с завитком спереди, бархатное сиденье, золотые полозья."""
    body, gold, velvet = bmesh.new(), bmesh.new(), bmesh.new()
    # Профиль борта в плоскости YZ (перёд саней — к -Y).
    side = [(5.4, 1.0), (5.8, 2.5), (6.0, 4.5), (5.7, 6.0), (5.0, 6.6), (4.0, 6.4), (3.4, 5.2),
            (2.6, 4.3), (1.0, 3.8), (-1.0, 3.7), (-2.6, 3.9), (-3.8, 4.4), (-4.8, 5.2), (-5.6, 5.9),
            (-6.4, 6.0), (-7.0, 5.5), (-7.0, 4.6), (-6.5, 3.6), (-6.0, 2.4), (-5.2, 1.5), (-4.0, 1.0)]
    hw = 3.6
    verts_l = [body.verts.new((-hw, y, z)) for y, z in side]
    verts_r = [body.verts.new((hw, y, z)) for y, z in side]
    body.faces.new(list(reversed(verts_l)))
    body.faces.new(verts_r)
    n = len(side)
    for i in range(n):
        j = (i + 1) % n
        body.faces.new((verts_l[i], verts_l[j], verts_r[j], verts_r[i]))
    # Завиток на носу и окантовка бортов.
    for sx in (-hw - 0.15, hw + 0.15):
        tube(gold, [(sx, y, z) for y, z in side[1:17]], 0.22, 8)
        tube(gold, scroll((sx, -6.0, 4.6), 1.0, 1.25, 26, plane="YZ", start=math.pi * 0.5, direction=1), 0.24, 8)
    box(velvet, (0, 1.6, 4.0), (hw * 1.8, 3.4, 0.8))
    box(velvet, (0, 3.4, 5.0), (hw * 1.8, 0.8, 2.2), Matrix.Rotation(math.radians(-12), 4, "X"))
    # Полозья: прямые, с высоким завитком спереди.
    for sx in (-hw + 0.4, hw - 0.4):
        pts = [(sx, 6.5, 0.45), (sx, 3.0, 0.4), (sx, -3.0, 0.4), (sx, -6.0, 0.6)]
        curl = scroll((sx, -6.6, 2.0), 1.5, 1.15, 24, plane="YZ", start=-math.pi / 2, direction=-1)
        tube(gold, pts + [tuple(p) for p in curl[1:]], 0.32, 8)
        for y in (-3.6, 0.0, 3.6):
            tube(gold, [(sx, y, 0.5), (sx * 0.98, y, 1.4)], 0.2, 6)
    new_object("Sleigh_Ruby", body, smooth=False)
    new_object("Sleigh_Gold", gold)
    new_object("Sleigh_Velvet", velvet)


def build_column():
    """Колонна зала высотой 34: мрамор с каннелюрами, золотые кольца."""
    marble, gold = bmesh.new(), bmesh.new()
    lathe(marble, column_profile(34, 1.6, base=1.8), 24, flutes=12, flute_depth=0.12)
    for z in (2.3, 30.6):
        lathe(gold, [(z - 0.3, 1.95), (z + 0.3, 1.95)], 24)
    new_object("Column_Marble", marble)
    new_object("Column_Gold", gold)


def build_bench():
    """Скамейка: деревянные рейки на кованых ножках с завитками."""
    wood, iron = bmesh.new(), bmesh.new()
    for i in range(5):
        box(wood, (0, -0.9 + i * 0.45, 1.9), (8, 0.36, 0.22))
    for i in range(3):
        box(wood, (0, 1.25, 2.6 + i * 0.55), (8, 0.22, 0.4), Matrix.Rotation(math.radians(-14), 4, "X"))
    for sx in (-3.4, 3.4):
        tube(iron, [(sx, -1.2, 0.0), (sx, -1.0, 1.8), (sx, 1.2, 1.8), (sx, 1.4, 0.0)], 0.12, 6)
        tube(iron, [(sx, 1.2, 1.8), (sx, 1.55, 3.8)], 0.12, 6)
        tube(iron, scroll((sx, -1.4, 2.4), 0.55, 1.2, 16, plane="YZ", start=0, direction=1), 0.09, 6)
    new_object("Bench_Wood", wood)
    new_object("Bench_Iron", iron)


def build_chandelier():
    """Люстра: золотой ствол и 8 рожков со свечами (свечи и огонь — в игре)."""
    gold = bmesh.new()
    lathe(gold, [(0, 0.0), (0.4, 0.9), (1.2, 1.25), (2.0, 0.6), (3.6, 0.35), (4.6, 0.7), (5.0, 0.3), (6.5, 0.2)], 16)
    candles = []
    for i in range(8):
        a = i / 8 * math.tau
        d = Vector((math.cos(a), math.sin(a), 0))
        pts = [d * 0.8 + Vector((0, 0, 1.4)), d * 2.6 + Vector((0, 0, 0.9)), d * 4.2 + Vector((0, 0, 1.3)), d * 4.8 + Vector((0, 0, 2.2))]
        tube(gold, pts, 0.16, 6)
        tip = d * 4.8 + Vector((0, 0, 2.2))
        lathe(gold, [(tip.z, 0.25), (tip.z + 0.3, 0.55), (tip.z + 0.45, 0.55)], 10, offset=Vector((tip.x, tip.y, 0)))
        candles.append((tip.x, tip.y, tip.z + 0.45))
    tube(gold, arc((0, 0, 1.3), 3.2, 0, math.tau, 48, "XZ") if False else [
        (math.cos(k / 48 * math.tau) * 3.0, math.sin(k / 48 * math.tau) * 3.0, 1.0) for k in range(48)], 0.12, 6, closed=True)
    new_object("Chandelier_Gold", gold)
    LAYOUT["ChandelierCandles"] = candles


def build_candy_cane():
    """Леденцовая трость высотой 10 с красной спиралью."""
    white, stripe = bmesh.new(), bmesh.new()
    path = [Vector((0, 0, z)) for z in (0, 2, 4, 6, 7.5)]
    path += [Vector((-1.4 + math.cos(a) * 1.4, 0, 7.5 + math.sin(a) * 1.4)) for a in [i / 16 * math.pi for i in range(1, 17)]]
    path.append(Vector((-2.8, 0, 6.6)))
    # Сгущаем путь для плавной спирали.
    def densify(points, per):
        out = []
        for i in range(len(points) - 1):
            for k in range(per):
                out.append(points[i].lerp(points[i + 1], k / per))
        out.append(points[-1])
        return out

    tube(white, densify(path, 4), 0.5, 12)
    # Спираль строится по очень частым точкам: иначе её хорды уходят
    # внутрь трости и полоса видна «бусинами».
    dense = densify(path, 24)
    # Спираль: параллельный перенос рамки вдоль того же пути.
    length = 0.0
    helix = []
    normal = Vector((1, 0, 0))
    for i in range(len(dense)):
        if i > 0:
            length += (dense[i] - dense[i - 1]).length
        t = (dense[min(i + 1, len(dense) - 1)] - dense[max(i - 1, 0)]).normalized()
        normal = (normal - t * normal.dot(t)).normalized()
        binormal = t.cross(normal)
        a = length / 1.6 * math.tau
        helix.append(dense[i] + (normal * math.cos(a) + binormal * math.sin(a)) * 0.46)
    tube(stripe, helix, 0.17, 6)
    new_object("CandyCane_White", white)
    new_object("CandyCane_Ruby", stripe)


def build_wreath():
    """Венок: кольцо из хвойных пучков и красный бант."""
    leaves, bow = bmesh.new(), bmesh.new()
    for i in range(36):
        a = i / 36 * math.tau
        for layer in range(2):
            rr = 2.6 + layer * 0.7 + rng.uniform(-0.2, 0.2)
            c = Vector((math.cos(a) * rr, rng.uniform(-0.3, 0.3), math.sin(a) * rr + 3.6))
            v = sphere(leaves, c, (0.75, 0.5, 0.55), 1)
            for vert in v:
                vert.co += Vector((rng.uniform(-0.12, 0.12), rng.uniform(-0.12, 0.12), rng.uniform(-0.12, 0.12)))
    for side in (-1, 1):
        tube(bow, [(side * 0.2, -0.6, 0.8), (side * 1.6, -0.7, 1.6), (side * 1.9, -0.7, 0.5), (side * 0.3, -0.6, 0.6)], 0.32, 8, closed=True)
        tube(bow, [(side * 0.2, -0.6, 0.6), (side * 0.8, -0.65, -0.8), (side * 1.1, -0.6, -1.6)], 0.22, 6)
    sphere(bow, (0, -0.7, 0.7), (0.55, 0.45, 0.5), 1)
    new_object("Wreath_Leaves", leaves)
    new_object("Wreath_Ruby", bow)


def build_window():
    """Арочное окно 10x18: рама с переплётом и стекло."""
    wood, glass = bmesh.new(), bmesh.new()
    hw, h = 5.0, 13.0
    outline = [(-hw, 0, 0), (-hw, 0, h)] + [tuple(p) for p in arc((0, 0, h), hw, math.pi, 0, 24)] + [(hw, 0, 0)]
    tube(wood, outline, 0.45, 8, square=True)
    tube(wood, [(-hw, 0, 0), (hw, 0, 0)], 0.5, 8, square=True)
    tube(wood, [(0, 0, 0), (0, 0, h + hw)], 0.22, 6, square=True)
    for z in (h * 0.36, h * 0.72):
        tube(wood, [(-hw, 0, z), (hw, 0, z)], 0.2, 6, square=True)
    box(wood, (0, -0.4, -0.4), (2 * hw + 2, 1.6, 0.8))
    poly = [(-hw, 0.15, 0), (hw, 0.15, 0)] + [tuple(p + Vector((0, 0.15, 0))) for p in arc((0, 0, h), hw, 0, math.pi, 24)]
    verts = [glass.verts.new(p) for p in poly]
    glass.faces.new(verts)
    new_object("Window_WoodDark", wood)
    new_object("Window_Glass", glass, smooth=False)


def build_dome_rib():
    """Ребро купола: дуга от стены (r=110, z=40) к кольцу (r=12, z=78), смотрит в -Y."""
    iron, gold = bmesh.new(), bmesh.new()
    pts = []
    for i in range(41):
        u = i / 40
        r = 110 - 98 * math.sin(u * math.pi / 2)
        z = 40 + 38 * (1 - math.cos(u * math.pi / 2)) ** 0.8
        pts.append((0, -r, z))
    tube(iron, pts, 0.9, 6, square=True)
    for i in range(4, 40, 6):
        p = Vector(pts[i])
        sphere(gold, p + Vector((0, 0, -0.9)), (0.7, 0.7, 0.7), 1)
    new_object("DomeRib_Iron", iron)
    new_object("DomeRib_Gold", gold)
    ring = bmesh.new()
    tube(ring, [(math.cos(k / 64 * math.tau) * 12, math.sin(k / 64 * math.tau) * 12, 78) for k in range(64)], 1.2, 8, closed=True)
    sphere(ring, (0, 0, 86), (2.4, 2.4, 2.4), 2)
    tube(ring, [(0, 0, 78), (0, 0, 84)], 0.5, 8)
    for k in range(8):
        a = k / 8 * math.tau
        tube(ring, [(math.cos(a) * 12, math.sin(a) * 12, 78), (math.cos(a) * 1.6, math.sin(a) * 1.6, 84)], 0.35, 6)
    new_object("DomeCrown_Gold", ring)


# --- Сборка, превью, экспорт -----------------------------------------------------

def write_layout():
    lines = [
        "-- СГЕНЕРИРОВАНО tools/blender/fairytale_kit.py — не править руками.",
        "-- Координаты в Roblox относительно точки опоры детали (основание, центр).",
        "return {",
    ]

    def v3(p):
        x, y, z = p
        return "Vector3.new(%.3f, %.3f, %.3f)" % (-x, z, y)

    lines.append("\tLampLight = %s," % v3(LAYOUT["LampLight"]))
    lines.append("\tChandelierCandles = {")
    for p in LAYOUT["ChandelierCandles"]:
        lines.append("\t\t%s," % v3(p))
    lines.append("\t},")
    for key in ("Frame_Board", "Frame_Map", "Frame_Sign"):
        lines.append("\t%s = { InnerW = %.1f, InnerH = %.1f }," % (key, LAYOUT[key]["InnerW"], LAYOUT[key]["InnerH"]))
    lines.append("}")
    with open(LAYOUT_PATH, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")


def srgb(r, g, b):
    def lin(c):
        c /= 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(r), lin(g), lin(b), 1)


PREVIEW_COLORS = {
    "Gold": (srgb(222, 180, 70), 0.25, 1.0), "Marble": (srgb(236, 230, 220), 0.35, 0),
    "Iron": (srgb(40, 40, 46), 0.5, 0.8), "Wood": (srgb(120, 80, 50), 0.7, 0),
    "WoodDark": (srgb(72, 44, 30), 0.7, 0), "Ruby": (srgb(170, 20, 36), 0.3, 0),
    "Glass": (srgb(255, 214, 140), 0.1, 0), "Leaves": (srgb(30, 80, 48), 0.8, 0),
    "White": (srgb(245, 245, 240), 0.3, 0), "Velvet": (srgb(120, 16, 40), 0.9, 0),
}


def preview():
    mats = {}
    for key, (color, rough, metal) in PREVIEW_COLORS.items():
        m = bpy.data.materials.new(key)
        m.use_nodes = True
        bsdf = m.node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Base Color"].default_value = color
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = metal
        if key == "Glass":
            bsdf.inputs["Emission Color"].default_value = color
            bsdf.inputs["Emission Strength"].default_value = 3
        mats[key] = m
    offsets = {"Arch": (0, 0), "Frame": (34, 0), "Post": (-18, -8), "Lamp": (-24, -8), "Sleigh": (0, -20),
               "Column": (-34, 0), "Bench": (14, -22), "Chandelier": (26, -20), "CandyCane": (-12, -22),
               "Wreath": (-20, -22), "Window": (50, 0), "DomeRib": (0, 0), "DomeCrown": (0, 0)}
    for obj in OBJECTS:
        prefix, mat = obj.name.split("_", 1)
        obj.data.materials.append(mats.get(mat, mats["Gold"]))
        if prefix == "Frame":
            continue
        if prefix in ("DomeRib", "DomeCrown"):
            obj.hide_render = True
            continue
        ox, oy = offsets.get(prefix, (0, 0))
        obj.location = (ox, oy, 0)
    for obj in OBJECTS:
        if obj.name.startswith("Frame_"):
            obj.hide_render = obj.name != "Frame_Map_Gold"
            obj.location = (36, 6, 16)
    scene = bpy.context.scene
    world = bpy.data.worlds.new("W")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = srgb(24, 30, 52)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.8
    scene.world = world
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 3
    sun.rotation_euler = (math.radians(50), 0, math.radians(-35))
    scene.collection.objects.link(sun)
    bpy.ops.mesh.primitive_plane_add(size=300)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = 1400, 800
    shots = {
        "kit_preview": ((14, -130, 48), (6, -8, 10)),
        "kit_sleigh": ((16, -46, 9), (0, -20, 3)),
        "kit_small": ((-6, -52, 10), (-14, -18, 4)),
    }
    for name, (loc, target) in shots.items():
        cam.location = loc
        cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(OUT_DIR, name + ".png")
        bpy.ops.render.render(write_still=True)
    for obj in OBJECTS:
        obj.location = (0, 0, 0)


def export():
    bpy.ops.object.select_all(action="DESELECT")
    for obj in OBJECTS:
        obj.location = (0, 0, 0)
        obj.select_set(True)
    bpy.ops.export_scene.fbx(
        filepath=os.path.join(OUT_DIR, "FairytaleKit.fbx"), use_selection=True, object_types={"MESH"},
        axis_forward="-Z", axis_up="Y", apply_unit_scale=True, bake_space_transform=True,
        mesh_smooth_type="FACE", add_leaf_bones=False,
    )


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build_arch()
    build_frame("Frame_Board", 56, 26)
    build_frame("Frame_Map", 46, 22)
    build_frame("Frame_Sign", 24, 6)
    build_post()
    build_lamp()
    build_sleigh()
    build_column()
    build_bench()
    build_chandelier()
    build_candy_cane()
    build_wreath()
    build_window()
    build_dome_rib()
    for obj in OBJECTS:
        tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
        print("KIT| %-20s %6d tris%s" % (obj.name, tris, "  <-- OVER" if tris > TRI_LIMIT else ""))
    write_layout()
    if DO_EXPORT:
        export()
        print("KIT| exported")
    if DO_RENDER:
        preview()
        print("KIT| rendered")


main()
