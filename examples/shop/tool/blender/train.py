"""The Figure-Eight Train: a wooden engine and tender that loop a figure-eight track on a board.

Parts:
- 'base': the wooden board, its origin on the floor at the toy's centre.
- 'track': the rails. An empty at rail height turned (90, 0, 0), so its local X runs to the toy's
  right, Y up and Z towards its front: trainTrackCubics' point (px, py) in
  lib/src/motion/train_track.dart is its local (px, 0, py). The bed is swept along those cubics.
- 'engine': engine and tender as one, an empty in 'track' at the path's start, facing along it. In
  its own axes X is forward, Y up and Z to its right. Its origin is at rail height.
- 'chimney': on the engine, its origin where it meets the boiler. 'chimney mouth', an empty at its
  top, is where the app puffs steam from.
"""

import math
import os
import sys

import bmesh
import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import toybox as t  # noqa: E402

CHERRY = 0xC8323C  # the first colourway; the app repaints 'paint' meshes per colourway
BEECH = 0xC8A27A
BIRCH = 0xEBD7B4
DARK = 0x2E2E33
HOLLY = 0x2E8B3E  # the Christmas accent: the wreath, its berries and bow
BERRY = 0xD62B3A

# trainTrackCubics in lib/src/motion/train_track.dart: x to the toy's right, y towards its front.
LOBE = 0.62
CUBICS = [
    ((0, 0), (0.25, 0.25), (LOBE, 0.6), (LOBE, 0)),
    ((LOBE, 0), (LOBE, -0.6), (0.25, -0.25), (0, 0)),
    ((0, 0), (-0.25, 0.25), (-LOBE, 0.6), (-LOBE, 0)),
    ((-LOBE, 0), (-LOBE, -0.6), (-0.25, -0.25), (0, 0)),
]

# The board: a rounded slab just big enough for the track, which reaches 0.692 along x and 0.401
# along y.
BOARD_HALF_X = 0.7
BOARD_HALF_Y = 0.43
BOARD_CORNER = 0.26
BOARD_TOP = 0.05

# The track's bed, across the path: s to the right of travel, h up from the rail top.
BED_HALF = 0.072
BED_DEPTH = 0.022
GROOVE = 0.046  # each groove's middle, either side of the path
GROOVE_HALF = 0.009
GROOVE_DEPTH = 0.007
RAIL_Z = BOARD_TOP + BED_DEPTH

# Where along the track its hotspot is, as a share of its length: the front of the right lobe.
LOBE_FRONT = 0.15

t.reset()
paint = t.material('paint', CHERRY, roughness=0.4)
beech = t.material('beech', BEECH, roughness=0.6)
birch = t.material('birch', BIRCH, roughness=0.6)
dark = t.material('dark', DARK, roughness=0.6)
holly = t.material('holly', HOLLY, roughness=0.6)
berry = t.material('berry', BERRY, roughness=0.35)


def hang(obj, parent):
    """Hangs [obj] under [parent], reading its location and rotation as offsets in [parent]."""
    obj.parent = parent
    obj.matrix_parent_inverse.identity()
    return obj


def part(name, parent=None, location=(0, 0, 0), rotation=(0, 0, 0)):
    """An empty at [location] turned by [rotation] (degrees), both in [parent]'s axes."""
    made = t.pivot(name, location, rotation=rotation)
    return hang(made, parent) if parent is not None else made


def mesh(name, bm, mat, parent, bevel=0.0, segments=2, angle=40, normals=True):
    """An object from bmesh [bm], in [parent]'s axes."""
    if normals:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    data = bpy.data.meshes.new(name)
    bm.to_mesh(data)
    bm.free()
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    t._finish(obj, name, mat, None, bevel=bevel, segments=segments, angle=angle)
    return hang(obj, parent)


def prism(outline, lo, hi, plane='xz'):
    """The outline [(a, b), ...] extruded from [lo] to [hi]: in the x-z plane along y ('xz'), the
    x-y plane along z ('xy') or the z-y plane along x ('zy')."""
    place = {'xz': lambda a, b, c: (a, c, b), 'xy': lambda a, b, c: (a, b, c),
             'zy': lambda a, b, c: (c, b, a)}[plane]
    bm = bmesh.new()
    low = [bm.verts.new(place(a, b, lo)) for a, b in outline]
    high = [bm.verts.new(place(a, b, hi)) for a, b in outline]
    bm.faces.new(low)
    bm.faces.new(list(reversed(high)))
    for i in range(len(outline)):
        j = (i + 1) % len(outline)
        bm.faces.new((low[i], low[j], high[j], high[i]))
    return bm


def arc(cx, cz, r, a0, a1, steps):
    """Points on a circle round (cx, cz), from angle a0 to a1 in degrees, both ends included."""
    return [(cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / steps)),
             cz + r * math.sin(math.radians(a0 + (a1 - a0) * i / steps))) for i in range(steps + 1)]


def cyl(name, radius, depth, location, mat, parent, axis='z', round=0.006, vertices=18,
        segments=1):
    """A cylinder along [axis] ('x', 'y' or 'z') in [parent]'s axes, centred on [location]. Keep
    [vertices] at 14 or more when [round] rounds its rims, or the bevel rounds its facets too."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=vertices, radius1=radius,
                          radius2=radius, depth=depth)
    turn = {'z': lambda x, y, z: (x, y, z), 'y': lambda x, y, z: (x, z, -y),
            'x': lambda x, y, z: (z, y, -x)}[axis]
    for v in bm.verts:
        p = turn(*v.co)
        v.co = (p[0] + location[0], p[1] + location[1], p[2] + location[2])
    return mesh(name, bm, mat, parent, bevel=round, segments=segments)


def block(name, low, high, mat, parent, round=0.01, segments=1):
    """A box from corner [low] to corner [high] in [parent]'s axes, its edges rounded by [round]."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = [lo + (h - lo) * (c + 0.5) for lo, h, c in zip(low, high, v.co)]
    return mesh(name, bm, mat, parent, bevel=round, segments=segments)


# ---------------------------------------------------------------------------------------------
# The path.

def bezier(c, u):
    (x0, y0), (x1, y1), (x2, y2), (x3, y3) = c
    a, b, d, e = (1 - u) ** 3, 3 * (1 - u) ** 2 * u, 3 * (1 - u) * u ** 2, u ** 3
    return a * x0 + b * x1 + d * x2 + e * x3, a * y0 + b * y1 + d * y2 + e * y3


def heading(c, u):
    """The tangent's heading in radians, from +x towards +y."""
    (x0, y0), (x1, y1), (x2, y2), (x3, y3) = c
    a, b, d = 3 * (1 - u) ** 2, 6 * (1 - u) * u, 3 * u ** 2
    return math.atan2(a * (y1 - y0) + b * (y2 - y1) + d * (y3 - y2),
                      a * (x1 - x0) + b * (x2 - x1) + d * (x3 - x2))


# Dense samples along the whole path, with the distance along it to each: (s, x, y, heading).
DENSE = []
for c in CUBICS:
    for i in range(600):
        u = i / 600
        x, y = bezier(c, u)
        if DENSE:
            s = DENSE[-1][0] + math.hypot(x - DENSE[-1][1], y - DENSE[-1][2])
        else:
            s = 0.0
        DENSE.append((s, x, y, heading(c, u)))
LENGTH = DENSE[-1][0] + math.hypot(DENSE[-1][1], DENSE[-1][2])  # back to the start, (0, 0)


def at_share(share):
    """The point and heading [share] of the way along the path, by length."""
    want = share * LENGTH
    for (s0, x0, y0, h0), (s1, x1, y1, h1) in zip(DENSE, DENSE[1:]):
        if s1 >= want:
            f = (want - s0) / (s1 - s0)
            turn = math.remainder(h1 - h0, math.tau)
            return x0 + f * (x1 - x0), y0 + f * (y1 - y0), h0 + f * turn
    return DENSE[-1][1:]


def stations(turn=math.radians(7.0), gap=0.08):
    """Points to sweep the bed through: one each time the heading has turned [turn] or the path has
    run [gap] since the last."""
    picked = [DENSE[0]]
    for sample in DENSE[1:]:
        last = picked[-1]
        if (abs(math.remainder(sample[3] - last[3], math.tau)) >= turn
                or sample[0] - last[0] >= gap):
            picked.append(sample)
    return picked


# ---------------------------------------------------------------------------------------------
# The board.

base = part('base')
board = []
for cx, cy, a0 in ((BOARD_HALF_X - BOARD_CORNER, BOARD_HALF_Y - BOARD_CORNER, 0),
                   (-BOARD_HALF_X + BOARD_CORNER, BOARD_HALF_Y - BOARD_CORNER, 90),
                   (-BOARD_HALF_X + BOARD_CORNER, -BOARD_HALF_Y + BOARD_CORNER, 180),
                   (BOARD_HALF_X - BOARD_CORNER, -BOARD_HALF_Y + BOARD_CORNER, 270)):
    board += arc(cx, cy, BOARD_CORNER, a0, a0 + 90, 8)
mesh('board', prism(board, 0, BOARD_TOP, 'xy'), beech, base, bevel=0.012, segments=2)

# ---------------------------------------------------------------------------------------------
# The track: a birch bed with two grooves, swept along the figure eight in the track's x-z plane.

track = part('track', location=(0, 0, RAIL_Z), rotation=(90, 0, 0))

r = 0.006  # the bed's rounded top edges
k = r * (1 - math.sqrt(0.5))
SECTION = [
    (-BED_HALF, -BED_DEPTH), (-BED_HALF, -r), (-BED_HALF + k, -k), (-BED_HALF + r, 0),
    (-GROOVE - GROOVE_HALF, 0), (-GROOVE - GROOVE_HALF, -GROOVE_DEPTH),
    (-GROOVE + GROOVE_HALF, -GROOVE_DEPTH), (-GROOVE + GROOVE_HALF, 0),
    (GROOVE - GROOVE_HALF, 0), (GROOVE - GROOVE_HALF, -GROOVE_DEPTH),
    (GROOVE + GROOVE_HALF, -GROOVE_DEPTH), (GROOVE + GROOVE_HALF, 0),
    (BED_HALF - r, 0), (BED_HALF - k, -k), (BED_HALF, -r), (BED_HALF, -BED_DEPTH),
]
GROOVE_FACES = {4, 5, 6, 8, 9, 10}  # the section's segments that line the grooves

bm = bmesh.new()
rings = []
for _, px, py, h in stations():
    # Across the path, +s is to the right of travel: (-sin h, cos h) in the path's plane.
    sx, sy = -math.sin(h), math.cos(h)
    rings.append([bm.verts.new((px + s * sx, hh, py + s * sy)) for s, hh in SECTION])
for i in range(len(rings)):
    a, b = rings[i], rings[(i + 1) % len(rings)]
    for j in range(len(SECTION) - 1):
        face = bm.faces.new((a[j], a[j + 1], b[j + 1], b[j]))
        face.material_index = 1 if j in GROOVE_FACES else 0
bed = mesh('track bed', bm, birch, track, angle=50, normals=False)
bed.data.materials.append(beech)  # the groove faces' material, index 1
print(f'track: {len(rings)} stations')

# ---------------------------------------------------------------------------------------------
# The engine and tender, in the engine's axes: X forward, Y up, Z to its right.

x0, y0 = CUBICS[0][0]
h0 = heading(CUBICS[0], 0)
engine = part('engine', track, (x0, 0, y0), (0, -math.degrees(h0), 0))

WHEEL_R = 0.042
WHEEL_HALF = 0.011
WHEEL_Y = WHEEL_R - 0.003  # a touch down into the grooves
AXLES = (0.145, 0.045, -0.085, -0.165)  # engine, engine, tender, tender
FOOT = (0.082, 0.1)  # the footplates' bottom and top
BOILER_Y = 0.162
BOILER_R = 0.068

for i, x in enumerate(AXLES):
    for side, z in (('left', -GROOVE), ('right', GROOVE)):
        cyl(f'wheel {side} {i + 1}', WHEEL_R, 2 * WHEEL_HALF, (x, WHEEL_Y, z), beech, engine,
            round=0.006, vertices=18)
        hub = z + math.copysign(WHEEL_HALF + 0.003, z)
        cyl(f'paint hub {side} {i + 1}', 0.015, 0.008, (x, WHEEL_Y, hub), paint, engine, round=0,
            vertices=10)

# Chassis blocks between the wheels and footplates over them.
block('engine chassis', (-0.035, 0.022, -0.034), (0.2, FOOT[0] + 0.004, 0.034), beech, engine,
      round=0.008)
block('engine footplate', (-0.045, FOOT[0], -0.08), (0.212, FOOT[1], 0.08), beech, engine,
      round=0.008)
block('tender chassis', (-0.195, 0.022, -0.034), (-0.06, FOOT[0] + 0.004, 0.034), beech,
      engine, round=0.008)
block('tender footplate', (-0.2, FOOT[0], -0.08), (-0.055, FOOT[1], 0.08), beech, engine,
      round=0.008)
block('coupling', (-0.07, 0.042, -0.012), (-0.03, 0.062, 0.012), dark, engine, round=0.004)

# The boiler, its bands, the smokebox and the cowcatcher.
cyl('paint boiler', BOILER_R, 0.15, (0.125, BOILER_Y, 0), paint, engine, axis='x', round=0.01,
    vertices=24)
for i, x in enumerate((0.09, 0.15)):
    cyl(f'boiler band {i}', BOILER_R + 0.003, 0.01, (x, BOILER_Y, 0), dark, engine, axis='x',
        round=0, vertices=24)
cyl('smokebox', BOILER_R + 0.005, 0.03, (0.205, BOILER_Y, 0), dark, engine, axis='x',
    round=0.008, vertices=24)
mesh('cowcatcher', prism([(0.2, 0.012), (0.24, 0.012), (0.2, 0.07)], -0.05, 0.05, 'xy'),
     dark, engine, bevel=0.005, segments=1)

# The Christmas wreath on the smokebox door: a holly ring, berries and a red bow on top.
WREATH_X = 0.226
WREATH_R = 0.04
hang(t.torus('wreath', WREATH_R, 0.014, (WREATH_X, BOILER_Y, 0), holly, rotation=(0, 90, 0),
             segments=16, tube_segments=6), engine)
for i, a in enumerate((-150, -100, -45, 10, 55, 160, 215)):
    b = math.radians(a)
    at = (WREATH_X + 0.011, BOILER_Y + WREATH_R * math.sin(b), WREATH_R * math.cos(b))
    hang(t.sphere(f'berry {i}', 0.0075, at, berry, segments=8, rings=4), engine)
BOW_Y = BOILER_Y + WREATH_R
hang(t.sphere('bow knot', 0.012, (WREATH_X + 0.016, BOW_Y, 0), berry, segments=10, rings=6),
     engine)
for side in (-1, 1):
    hang(t.sphere(f'bow loop {side}', 0.021, (WREATH_X + 0.011, BOW_Y + 0.006, side * 0.022),
                  berry, scale=(0.45, 0.62, 1.0), segments=10, rings=6), engine)
    hang(t.box(f'bow tail {side}', (0.007, 0.036, 0.012), (WREATH_X + 0.013, BOW_Y - 0.02,
                                                         side * 0.012), berry, round=0.003,
               rotation=(side * 28, 0, 0), segments=1), engine)

# The dome, the cab and its windows and roof.
hang(t.sphere('dome', 0.03, (0.095, BOILER_Y + BOILER_R - 0.004, 0), beech, scale=(1, 0.85, 1),
              segments=16, rings=8), engine)
block('paint cab', (-0.045, FOOT[1] - 0.004, -0.085), (0.065, 0.3, 0.085), paint, engine,
      round=0.016)
block('cab windows', (-0.025, 0.2, -0.088), (0.045, 0.27, 0.088), dark, engine, round=0.01)
for i, z in enumerate((-0.05, 0.05)):
    cyl(f'cab porthole {i}', 0.019, 0.012, (0.064, 0.25, z), dark, engine, axis='x', round=0,
        vertices=10)
block('cab roof', (-0.062, 0.296, -0.093), (0.082, 0.322, 0.093), dark, engine, round=0.01)

# The tender: a painted box heaped with coal.
block('paint tender', (-0.197, FOOT[1] - 0.004, -0.078), (-0.058, 0.205, 0.078), paint,
      engine, round=0.016)
hang(t.sphere('coal', 0.062, (-0.128, 0.2, 0), dark, scale=(1, 0.3, 1.0), segments=12,
              rings=6), engine)
LUMPS = ((-0.15, -0.025, 0.026), (-0.105, 0.028, 0.024), (-0.1, -0.03, 0.02),
         (-0.155, 0.03, 0.022), (-0.127, 0.0, 0.028))  # x, z and size
for i, (x, z, size) in enumerate(LUMPS):
    hang(t.sphere(f'coal lump {i}', size, (x, 0.207 + size * 0.3, z), dark, scale=(1, 0.75, 1),
                  segments=8, rings=5), engine)

# The chimney: a part of its own, turned on a lathe, flaring to a rolled lip.
CHIMNEY_AT = (0.16, BOILER_Y + BOILER_R - 0.008, 0)
MOUTH = 0.1
chimney = part('chimney', engine, CHIMNEY_AT)
stack = t.lathe('chimney stack', [
    (0.026, -0.012), (0.026, 0.05), (0.03, 0.064), (0.038, 0.08), (0.044, MOUTH - 0.006),
    (0.045, MOUTH), (0.04, MOUTH + 0.004), (0.032, MOUTH), (0.0, MOUTH - 0.012),
], dark, steps=16, angle=40)
stack.rotation_euler = (math.radians(-90), 0, 0)  # its lathe axis (Z) up the engine's Y
hang(stack, chimney)
part('chimney mouth', chimney, (0, MOUTH, 0))

# ---------------------------------------------------------------------------------------------
# Hotspots, where the old primitive model had them.

part('hotspot Chimney', chimney, (0, MOUTH, 0))
part('hotspot Wooden wheels', engine, (AXLES[0], WHEEL_R, GROOVE + WHEEL_HALF))
lx, ly, lh = at_share(LOBE_FRONT)
part('hotspot Figure-eight track', track,
     (lx - math.sin(lh) * GROOVE, 0, ly + math.cos(lh) * GROOVE))

# How close the bed comes to the board's edge, to check the board is big enough.
worst = 1.0
for _, px, py, h in DENSE:
    for s in (-BED_HALF, BED_HALF):
        x, y = abs(px - math.sin(h) * s), abs(py + math.cos(h) * s)
        cx, cy = BOARD_HALF_X - BOARD_CORNER, BOARD_HALF_Y - BOARD_CORNER
        if x > cx and y > cy:
            room = BOARD_CORNER - math.hypot(x - cx, y - cy)
        else:
            room = min(BOARD_HALF_X - x, BOARD_HALF_Y - y)
        worst = min(worst, room)
print(f'track: path {LENGTH:.3f} long, bed at least {worst:.3f} inside the board')

t.merge_part_meshes([base, track, engine, chimney])
# The parts the app moves (lib/src/models/train.dart): each one's meshes but its paint in one.
t.palette_join('train palette', groups=['base', 'track', 'engine', 'chimney', 'chimney mouth'])
t.export('train')
