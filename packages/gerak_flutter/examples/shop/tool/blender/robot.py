"""The Wind-up Robot: a tin toy robot in a Santa hat, with a key on its back.

Parts: 'body' (the torso; its origin at the hips) is a child of the root and carries 'head' (its
origin at the neck), 'armL' and 'armR' (their origins at the shoulders) and 'key' (its origin where
its axle meets the back; the axle runs along +Y, so the key turns about it). 'legL' and 'legR'
(their origins at the hips) are children of the root, so the feet stay on the floor when the body
sways. 'L' is the arm or leg at -X. The body and the head take the paint; the Santa hat is part of
'head' and keeps its own red and white.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import toybox as t  # noqa: E402

SILVER = 0xB8C2CC  # the first colourway; the app repaints 'paint' meshes per colourway
GUNMETAL = 0x737D88
RUBBER = 0x2E2E33
GLASS = 0x23303A
CREAM = 0xF5F2EC
RED = 0xD7322E  # the one accent: the hat and a chest light
FUR = 0xFBFAF7

HIP_Z = 0.36  # the hips above the floor: the origin of 'body', 'legL' and 'legR'
TORSO_HEIGHT = 0.42  # hips to neck
TORSO_HALF_WIDTH = 0.27
TORSO_HALF_DEPTH = 0.18
SHOULDER_X = TORSO_HALF_WIDTH + 0.065
SHOULDER_Z = 0.34  # above the hips
LEG_X = 0.14
KEY_Z = 0.23  # the key's axle, above the hips
HEAD_SIZE = (0.44, 0.34, 0.28)
FACE_Y = -HEAD_SIZE[1] / 2  # the head's front
EYE_X = 0.105
EYE_RADIUS = 0.074
EYE_Z = 0.2  # above the neck
HAT_Z = 0.322  # the hat's brim, above the neck


def _at(origin, x=0.0, y=0.0, z=0.0):
    return (origin[0] + x, origin[1] + y, origin[2] + z)


def _object(name, bm, location, mat, parent, angle=180):
    """A mesh object made from [bm], placed at [location] (world) under [parent]."""
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = location
    return t._finish(obj, name, mat, parent, angle=angle)


def _rings_of(bm, rows, close_start=True, close_end=True):
    """Faces between consecutive rings of verts, each ring a closed loop; caps the ends."""
    sides = len(rows[0])
    for a, b in zip(rows, rows[1:]):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    if close_start:
        bm.faces.new(list(reversed(rows[0])))
    if close_end:
        bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)


def domes(name, spots, mat, parent, origin, radius=0.02, flat=0.55):
    """Rivets: little squashed balls, one mesh. [spots] are (world point, axis of the face's
    normal: 0, 1 or 2)."""
    bm = bmesh.new()
    for spot, axis in spots:
        scale = [1.0, 1.0, 1.0]
        scale[axis] = flat
        m = Matrix.Translation(Vector(spot) - Vector(origin)) @ Matrix.Diagonal((*scale, 1.0))
        bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=5, radius=radius, matrix=m)
    return _object(name, bm, origin, mat, parent)


def ribbed(bottom, top, radius, ribs, groove=0.009, per_rib=5):
    """A lathe profile: a rod from [bottom] to [top] with [ribs] soft rings round it."""
    points = [(0.0, bottom)]
    n = ribs * per_rib
    for i in range(n + 1):
        u = i / n
        r = radius - groove * (1 - math.cos(2 * math.pi * ribs * u)) / 2
        points.append((r, bottom + (top - bottom) * u))
    points.append((0.0, top))
    return points


def lumpy_ball(name, radius, location, mat, parent, lumps=0.07, segments=18, rings=12):
    """A fluffy ball: a sphere with soft lumps."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=rings, radius=radius)
    for v in bm.verts:
        n = v.co.normalized()
        bump = math.sin(7 * n.x + 1.3) * math.sin(7 * n.y + 0.7) * math.sin(7 * n.z + 2.1)
        v.co = n * radius * (1 + lumps * bump)
    return _object(name, bm, location, mat, parent)


def furry_loop(name, half_x, half_y, tube, location, mat, parent, steps=40, sides=10):
    """A fur trim: a soft, lumpy tube round an ellipse of half-axes [half_x], [half_y]."""
    bm = bmesh.new()
    rows = []
    for j in range(steps):
        th = 2 * math.pi * j / steps
        centre = Vector((half_x * math.cos(th), half_y * math.sin(th), 0))
        out = Vector((half_y * math.cos(th), half_x * math.sin(th), 0)).normalized()
        row = []
        for k in range(sides):
            ph = 2 * math.pi * k / sides
            lump = 1 + 0.09 * math.sin(13 * th) * math.cos(2 * ph + 3 * th) \
                + 0.05 * math.sin(29 * th + 1.7)
            off = (out * math.cos(ph) + Vector((0, 0, 1)) * math.sin(ph)) * tube * lump
            row.append(bm.verts.new(centre + off))
        rows.append(row)
    for j in range(steps):
        a, b = rows[j], rows[(j + 1) % steps]
        for k in range(sides):
            bm.faces.new((a[k], b[k], b[(k + 1) % sides], a[(k + 1) % sides]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _object(name, bm, location, mat, parent)


def floppy_cone(name, spine, radius, location, mat, parent, steps=20, sides=20):
    """A Santa hat's crown: a tube swept along the quadratic curve [spine] (three points), its
    cross-section an ellipse that shrinks from [radius] (half-x, half-y) at the brim to a point."""
    p0, p1, p2 = (Vector(p) for p in spine)
    bm = bmesh.new()
    rows = []
    side_axis = Vector((0, 1, 0))
    for j in range(steps + 1):
        u = j / steps
        centre = (1 - u) ** 2 * p0 + 2 * u * (1 - u) * p1 + u ** 2 * p2
        tangent = (2 * (1 - u) * (p1 - p0) + 2 * u * (p2 - p1)).normalized()
        across = side_axis.cross(tangent).normalized()
        deep = tangent.cross(across).normalized()
        shrink = (1 - u) ** 1.15 + 0.12 * u * (1 - u)
        a = radius[0] * shrink + 0.018 * u
        b = radius[1] * shrink + 0.018 * u
        row = []
        for k in range(sides):
            ph = 2 * math.pi * k / sides
            row.append(bm.verts.new(centre + across * (a * math.cos(ph)) + deep * (b * math.sin(ph))))
        rows.append(row)
    _rings_of(bm, rows)
    return _object(name, bm, location, mat, parent)


def claw(name, radius, tube, location, mat, parent, gap=70, steps=16, sides=8):
    """A pincer hand: a ring in the X-Z plane with a gap of [gap] degrees at the bottom, its ends
    rounded off."""
    bm = bmesh.new()
    rows = []
    start = -90 + gap / 2
    sweep = 360 - gap
    for j in range(steps + 1):
        th = math.radians(start + sweep * j / steps)
        centre = Vector((radius * math.cos(th), 0, radius * math.sin(th)))
        out = Vector((math.cos(th), 0, math.sin(th)))
        row = []
        for k in range(sides):
            ph = 2 * math.pi * k / sides
            row.append(bm.verts.new(centre + (out * math.cos(ph) + Vector((0, 1, 0)) *
                                              math.sin(ph)) * tube))
        rows.append(row)
    _rings_of(bm, rows)
    obj = _object(name, bm, location, mat, parent)
    for end, th in (('start', start), ('end', start + sweep)):
        r = math.radians(th)
        tip = Vector(location) + Vector((radius * math.cos(r), 0, radius * math.sin(r)))
        t.sphere(f'{name} {end}', tube * 1.15, tuple(tip), mat, parent, segments=10, rings=5)
    return obj


def merge_by_material(parts):
    """Joins each part's meshes that share a material into one mesh, so the toy draws in fewer
    calls. Paint meshes stay as they are."""
    for part in parts:
        groups = {}
        for child in part.children:
            if child.type == 'MESH' and not child.name.startswith('paint'):
                groups.setdefault(child.data.materials[0].name, []).append(child)
        for mat_name, objs in groups.items():
            if len(objs) < 2:
                continue
            bpy.ops.object.select_all(action='DESELECT')
            for obj in objs:
                obj.select_set(True)
            bpy.context.view_layer.objects.active = objs[0]
            bpy.ops.object.convert(target='MESH')
            bpy.ops.object.join()
            merged = bpy.context.view_layer.objects.active
            merged.name = f'{part.name} {mat_name}'
            merged.data.name = merged.name


t.reset()
paint = t.material('paint', SILVER, roughness=0.3, metallic=0.3)
steel = t.material('gunmetal', GUNMETAL, roughness=0.35, metallic=0.6)
rubber = t.material('rubber', RUBBER, roughness=0.8)
glass = t.material('glass', GLASS, roughness=0.15)
cream = t.material('cream', CREAM, roughness=0.35)
red = t.material('red', RED, roughness=0.35)
velvet = t.material('hat red', RED, roughness=0.75)
fur = t.material('hat fur', FUR, roughness=0.95)

# The body: its origin at the hips.
BODY = (0.0, 0.0, HIP_Z)
body = t.pivot('body', BODY)
t.box('hips', (0.44, 0.3, 0.14), _at(BODY, z=0.01), steel, body, round=0.05)
t.box('paint torso', (2 * TORSO_HALF_WIDTH, 2 * TORSO_HALF_DEPTH, 0.37), _at(BODY, z=0.235),
      paint, body, round=0.07)

# The chest: a dark glass panel in a gunmetal frame, a dial and two lights.
front = -TORSO_HALF_DEPTH
t.box('chest frame', (0.36, 0.03, 0.23), _at(BODY, y=front, z=0.245), steel, body, round=0.03)
t.box('chest panel', (0.32, 0.03, 0.19), _at(BODY, y=front - 0.008, z=0.245), glass, body,
      round=0.025)
t.cylinder('chest dial', 0.05, 0.02, _at(BODY, -0.065, front - 0.02, 0.245), cream, body,
           rotation=(90, 0, 0), round=0.006, vertices=20)
needle = math.radians(35)
t.box('chest needle', (0.012, 0.008, 0.05),
      _at(BODY, -0.065 + 0.02 * math.sin(needle), front - 0.032, 0.245 + 0.02 * math.cos(needle)),
      rubber, body, round=0.003, rotation=(0, 35, 0))
t.sphere('chest light', 0.032, _at(BODY, 0.075, front - 0.018, 0.285), red, body,
         scale=(1, 0.6, 1), segments=16, rings=8)
t.sphere('chest button', 0.032, _at(BODY, 0.075, front - 0.018, 0.205), cream, body,
         scale=(1, 0.6, 1), segments=16, rings=8)
# A boss on the back for the key to turn in.
t.cylinder('key boss', 0.05, 0.02, _at(BODY, 0, TORSO_HALF_DEPTH, KEY_Z), steel, body,
           rotation=(90, 0, 0), round=0.006, vertices=20)

# Rivets on the front, back and sides.
spots = []
for sx in (-1, 1):
    for z in (0.1, 0.385):
        spots.append((_at(BODY, sx * 0.215, -TORSO_HALF_DEPTH, z), 1))
        spots.append((_at(BODY, sx * 0.215, TORSO_HALF_DEPTH, z), 1))
        for sy in (-1, 1):
            spots.append((_at(BODY, sx * TORSO_HALF_WIDTH, sy * 0.11, z), 0))
domes('body rivets', spots, steel, body, BODY)

# The head: its origin at the neck.
HEAD = _at(BODY, z=TORSO_HEIGHT)
head = t.pivot('head', HEAD, body)
t.lathe('neck', ribbed(-0.02, 0.07, 0.072, 2, groove=0.012), steel, head, location=HEAD, steps=16)
t.box('paint head', HEAD_SIZE, _at(HEAD, z=0.05 + HEAD_SIZE[2] / 2), paint, head, round=0.07)
for side, sx in (('L', -1), ('R', 1)):
    x = sx * EYE_X
    t.torus(f'eye rim{side}', EYE_RADIUS + 0.004, 0.018, _at(HEAD, x, FACE_Y - 0.004, EYE_Z),
            steel, head, rotation=(90, 0, 0), segments=24, tube_segments=8)
    t.sphere(f'eye{side}', EYE_RADIUS, _at(HEAD, x, FACE_Y + 0.002, EYE_Z), cream, head,
             scale=(1, 0.6, 1), segments=20, rings=10)
    t.sphere(f'pupil{side}', 0.036, _at(HEAD, x, FACE_Y - 0.038, EYE_Z), glass, head,
             scale=(1, 0.5, 1), segments=16, rings=8)
    t.sphere(f'glint{side}', 0.011, _at(HEAD, x + 0.013, FACE_Y - 0.055, EYE_Z + 0.014), cream,
             head, segments=8, rings=4)
    t.cylinder(f'ear{side}', 0.055, 0.05, _at(HEAD, sx * (HEAD_SIZE[0] / 2 + 0.022), 0, 0.19), steel, head,
               rotation=(0, sx * 90, 0), top_radius=0.04, round=0.01, vertices=20)
t.box('mouth', (0.17, 0.03, 0.045), _at(HEAD, 0, FACE_Y, 0.095), glass, head, round=0.015)
for i, x in enumerate((-0.045, 0.0, 0.045)):
    t.box(f'mouth bar {i}', (0.012, 0.02, 0.042), _at(HEAD, x, FACE_Y - 0.012, 0.095), steel,
          head, round=0.004)
# The antenna leans out from the left ear.
lean = math.radians(-20)
rod = 0.22
foot = Vector(_at(HEAD, -HEAD_SIZE[0] / 2 - 0.045, 0, 0.19))
up = Vector((math.sin(lean), 0, math.cos(lean)))
t.cylinder('antenna', 0.014, rod, tuple(foot + up * (rod / 2)), steel, head,
           rotation=(0, math.degrees(lean), 0), round=0.004, vertices=12)
t.sphere('antenna ball', 0.036, tuple(foot + up * (rod + 0.02)), red, head, segments=16, rings=8)

# The Santa hat, on the head: a floppy red crown that falls to the right, a fur brim, a pompom.
brim = _at(HEAD, z=HAT_Z)
spine = [(0, 0, 0), (-0.01, 0.02, 0.27), (0.25, 0.03, 0.15)]
floppy_cone('hat', spine, (0.19, 0.16), brim, velvet, head)
furry_loop('hat brim', 0.205, 0.172, 0.044, brim, fur, head)
lumpy_ball('hat pompom', 0.055, _at(brim, 0.265, 0.03, 0.15), fur, head)

# The arms: their origins at the shoulders, hanging down.
for side, sx in (('L', -1), ('R', 1)):
    SHOULDER = _at(BODY, sx * SHOULDER_X, 0, SHOULDER_Z)
    arm = t.pivot('arm' + side, SHOULDER, body)
    t.sphere(f'arm{side} shoulder', 0.07, SHOULDER, steel, arm, segments=16, rings=8)
    t.lathe(f'arm{side} limb', ribbed(-0.27, -0.03, 0.052, 3), steel, arm, location=SHOULDER,
            steps=16)
    t.torus(f'arm{side} cuff', 0.047, 0.02, _at(SHOULDER, z=-0.275), rubber, arm, segments=16,
            tube_segments=6)
    claw(f'arm{side} hand', 0.05, 0.022, _at(SHOULDER, z=-0.345), rubber, arm)

# The legs: their origins at the hips, the feet on the floor.
for side, sx in (('L', -1), ('R', 1)):
    HIP = (sx * LEG_X, 0.0, HIP_Z)
    leg = t.pivot('leg' + side, HIP)
    t.lathe(f'leg{side} limb', ribbed(-0.27, -0.02, 0.067, 3), steel, leg, location=HIP, steps=16)
    t.torus(f'leg{side} ankle', 0.064, 0.021, _at(HIP, z=-0.265), rubber, leg, segments=16,
            tube_segments=6)
    t.box(f'leg{side} foot', (0.18, 0.27, 0.09), _at(HIP, 0, -0.03, -HIP_Z + 0.045), rubber, leg,
          round=0.04)

# The wind-up key: its origin where the axle meets the back; the axle runs out along +Y and the
# two wings stand up and down in the Y-Z plane.
KEY = _at(BODY, 0, TORSO_HALF_DEPTH, KEY_Z)
key = t.pivot('key', KEY, body)
t.cylinder('key axle', 0.022, 0.11, _at(KEY, y=0.055), steel, key, rotation=(90, 0, 0),
           round=0.005, vertices=12)
t.sphere('key hub', 0.034, _at(KEY, y=0.11), steel, key, segments=16, rings=8)
for wing, sz in (('top', 1), ('bottom', -1)):
    t.torus(f'key wing {wing}', 0.052, 0.022, _at(KEY, 0, 0.11, sz * 0.082), steel, key,
            rotation=(0, 90, 0), segments=20, tube_segments=8)

t.hotspot('Wind-up key', _at(KEY, 0, 0.11, 0.082 + 0.052 + 0.022), key)
t.hotspot('Blinking eyes', _at(HEAD, EYE_X, FACE_Y - 0.055, EYE_Z), head)
t.hotspot('Waddling legs', _at((-LEG_X, 0.0, HIP_Z), 0, -0.065, -0.12), bpy.data.objects['legL'])

merge_by_material([body, head, key, bpy.data.objects['armL'], bpy.data.objects['armR'],
                   bpy.data.objects['legL'], bpy.data.objects['legR']])
t.export('robot')
