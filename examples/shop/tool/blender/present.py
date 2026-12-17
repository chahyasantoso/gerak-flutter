"""The gift present a bought toy goes into: a lidded box in the toy's colour, tied with a gold
ribbon and bow.

Not on the shelf: the app loads it on its own and paints its 'paint' meshes in the toy's colour, as
a colourway paints a toy. It stands on the floor as a toy does, and the export gate checks it as
one. It is about 0.5 wide, 0.5 deep and 0.42 tall with its lid on, and the bow stands on top. The
box is open at the top and hollow, with thin walls and a floor, so a toy can sink into it while the
lid is off. With the lid on, the box's walls rise up inside the lid's skirt.

Nodes the app uses:
- 'box': the box, its origin in the middle of its base. Its meshes are 'paint box' and 'ribbon box',
  the gold bands down its four sides that fold over its rim.
- 'lid': the lid, its origin in the middle of its underside (the bottom of its skirt), LID_Z up,
  where it sits on the box. Its meshes are 'paint lid' and 'ribbon lid'.
- 'bow': the gold bow, in 'lid', its origin in the middle of its base on top of the lid's ribbon:
  two loops, a knot and two short tails, in the mesh 'ribbon bow'.
"""

import math
import os
import sys

import bmesh
import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import toybox as t  # noqa: E402

RED = 0xC8323C  # the paint until the app repaints it: the shelf's red wrap
GOLD = 0xE2B54A  # the shelf's gold, which ties its presents
BUDGET = 4000

CORNER_STEPS = 3  # segments in each rounded corner of the box and the lid

# The box: a rounded square BOX_HALF either side of its middle, its walls WALL thick and BOX_TOP
# tall, on a floor FLOOR thick.
BOX_HALF = 0.23
BOX_CORNER = 0.045
WALL = 0.014
FLOOR = 0.016
BOX_TOP = 0.39
BOTTOM_ROUND = 0.012
RIM_ROUND = WALL / 2
INNER_ROUND = 0.01

# The lid: LID_HALF either side of its middle and LID_HEIGHT tall, from the bottom of its skirt at
# LID_Z to its top at 0.42. Its corners follow the box's, so the skirt fits over the box's walls,
# and their ribbon, with room to spare all round.
LID_HALF = 0.25
LID_CORNER = BOX_CORNER + (LID_HALF - BOX_HALF)
LID_SKIRT = 0.012
LID_TOP = 0.014
LID_HEIGHT = 0.08
LID_Z = 0.34
SKIRT_ROUND = LID_SKIRT / 2
TOP_ROUND = 0.02
UNDER_ROUND = 0.008

# The ribbon: RIBBON_WIDTH wide, RIBBON thick. Each piece sinks SINK into what it lies on, so no
# gap shows. The band across the lid from side to side lies CROSS above the one from front to back.
RIBBON_WIDTH = 0.065
RIBBON = 0.004
SINK = 0.001
CROSS = 0.002
BOW_Z = LID_Z + LID_HEIGHT + RIBBON + CROSS  # the bow's base, on the crossing of the lid's bands

# The bow, from its base: a knot KNOT_Z up, two loops out of it to the left and right, tilted up
# by LOOP_TILT, and two tails along the lid toward the front left and front right.
KNOT_Z = 0.03
LOOP_LENGTH = 0.12
LOOP_HEIGHT = 0.07
LOOP_TILT = 25
LOOP_NARROW = 0.034  # each loop's ribbon is this wide at the knot, and LOOP_WIDE at its far end
LOOP_WIDE = 0.06
LOOP_THICK = 0.008
TAIL_LENGTH = 0.12
TAIL_WIDTH = 0.042
TAIL_THICK = 0.005
TAIL_TURN = 35  # degrees from the front
TAIL_NOTCH = 0.022  # how deep the V cut into each tail's end is


def arc(centre, radius, start, end, steps):
    """Points round [centre] in a profile's (offset, z) plane, from [start] to [end] degrees, both
    included."""
    co, cz = centre
    return [(co + radius * math.cos(math.radians(a)), cz + radius * math.sin(math.radians(a)))
            for a in (start + (end - start) * i / steps for i in range(steps + 1))]


def outline(half, corner):
    """A square [half] either side of the middle, its corners rounded by [corner], as (x, y) points
    anticlockwise from the front right corner."""
    points = []
    for k, (sx, sy) in enumerate(((1, -1), (1, 1), (-1, 1), (-1, -1))):
        cx, cy = sx * (half - corner), sy * (half - corner)
        for i in range(CORNER_STEPS + 1):
            a = math.radians(-90 + 90 * k + 90 * i / CORNER_STEPS)
            points.append((cx + corner * math.cos(a), cy + corner * math.sin(a)))
    return points


def _weighted(obj):
    """Keeps big flat faces flat beside the rounded edges round them."""
    mod = obj.modifiers.new('Weighted', 'WEIGHTED_NORMAL')
    mod.keep_sharp = True
    return obj


def shell(name, half, corner, profile, mat, parent, location=(0, 0, 0)):
    """A closed body round a rounded square, as t.lathe turns one round a circle. [profile] is
    (offset, z) points: a point at offset o lies on the square grown by o (shrunk, below 0), its
    corners rounded by corner + o, so every ring has the same middles to its corners. Flat faces
    close the first and the last ring."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    rings = [[bm.verts.new((x, y, z)) for x, y in outline(half + o, corner + o)]
             for o, z in profile]
    for a, b in zip(rings, rings[1:]):
        for i in range(len(a)):
            j = (i + 1) % len(a)
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = location
    return _weighted(t._finish(obj, name, mat, parent, angle=60))


def strip(name, sheets, mat, parent, thickness, offset, location=(0, 0, 0), angle=40):
    """A ribbon: [sheets] are (rows, closed) pairs, each a sheet through [rows], lists of points
    across the ribbon in order, joined row to row (and the last row to the first when [closed]).
    The sheets are made [thickness] thick, along the side the sheet's faces turn to (offset 1:
    turning from a row's first point to its last, then on to the next row, runs anticlockwise
    seen from that side), or either side of it (offset 0)."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    for rows, closed in sheets:
        verts = [[bm.verts.new(p) for p in row] for row in rows]
        pairs = list(zip(verts, verts[1:])) + ([(verts[-1], verts[0])] if closed else [])
        for a, b in pairs:
            for i in range(len(a) - 1):
                bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = location
    solid = obj.modifiers.new('Solidify', 'SOLIDIFY')
    solid.thickness = thickness
    solid.offset = offset
    solid.use_even_offset = True
    t._apply_modifiers(obj)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    return _weighted(t._finish(obj, name, mat, parent, angle=angle))


def band(path, width=RIBBON_WIDTH, turn=0):
    """A ribbon's rows along [path], (y, z) points up the front of something and on toward its
    back, across x, then turned [turn] degrees about Z."""
    c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
    return [[(x * c - y * s, x * s + y * c, z) for x in (-width / 2, width / 2)]
            for y, z in path]


t.reset()
paint = t.material('paint', RED, roughness=0.55)
gold = t.material('gold', GOLD, roughness=0.3, metallic=0.8)

# The box: up its outside from a rounded base, over a round rim and down its inside to the floor.
box = t.pivot('box')
shell('paint box', BOX_HALF, BOX_CORNER, (
    [(-BOTTOM_ROUND - 0.004, 0.0)]
    + arc((-BOTTOM_ROUND, BOTTOM_ROUND), BOTTOM_ROUND, 270, 360, 3)
    + arc((-RIM_ROUND, BOX_TOP - RIM_ROUND), RIM_ROUND, 0, 180, 4)
    + arc((-WALL - INNER_ROUND, FLOOR + INNER_ROUND), INNER_ROUND, 0, -90, 3)
    + [(-WALL - INNER_ROUND - 0.006, FLOOR)]
), paint, box)

# Its ribbon: a band up the middle of each side from the floor, over the rim and a little way down
# inside, where it shows once the lid is off.
side = [(-(BOX_HALF + o), z) for o, z in (
    arc((-BOTTOM_ROUND, BOTTOM_ROUND), BOTTOM_ROUND - SINK, 315, 360, 2)
    + arc((-RIM_ROUND, BOX_TOP - RIM_ROUND), RIM_ROUND - SINK, 0, 180, 4)
    + [(-WALL + SINK, BOX_TOP - RIM_ROUND - 0.045)]
)]
strip('ribbon box', [(band(side, turn=90 * k), False) for k in range(4)], gold, box,
      RIBBON + SINK, 1)

# The lid: from the middle of its underside out to the skirt, down the skirt's inside, round its
# bottom edge, up its outside and over a rounded edge onto the top.
lid = t.pivot('lid', (0, 0, LID_Z))
under = LID_HEIGHT - LID_TOP
shell('paint lid', LID_HALF, LID_CORNER, (
    [(-LID_SKIRT - UNDER_ROUND - 0.006, under)]
    + arc((-LID_SKIRT - UNDER_ROUND, under - UNDER_ROUND), UNDER_ROUND, 90, 0, 3)
    + arc((-SKIRT_ROUND, SKIRT_ROUND), SKIRT_ROUND, 180, 360, 4)
    + arc((-TOP_ROUND, LID_HEIGHT - TOP_ROUND), TOP_ROUND, 0, 90, 3)
    + [(-TOP_ROUND - 0.015, LID_HEIGHT)]
), paint, lid, location=(0, 0, LID_Z))

# Its ribbon: two bands that cross on top, each from the skirt's bottom edge on one side, up and
# over to the other side's.
front = [(-(LID_HALF + o), z) for o, z in (
    arc((-SKIRT_ROUND, SKIRT_ROUND), SKIRT_ROUND - SINK, 330, 360, 1)
    + arc((-TOP_ROUND, LID_HEIGHT - TOP_ROUND), TOP_ROUND - SINK, 0, 90, 3)
)]
over = front + [(-y, z) for y, z in reversed(front)]
strip('ribbon lid', [(band(over), False)], gold, lid, RIBBON + SINK, 1, location=(0, 0, LID_Z))
strip('ribbon lid cross', [(band(over, turn=90), False)], gold, lid, RIBBON + CROSS + SINK, 1,
      location=(0, 0, LID_Z))

# The bow: two loops, each a band of ribbon curled into a teardrop out of the knot, wider at its
# far end; two tails lying on the lid with a V cut in their ends; and the knot over it all.
bow = t.pivot('bow', (0, 0, BOW_Z), lid)


def loop(side):
    tilt = math.radians(LOOP_TILT)
    rows = []
    steps = 20
    for k in range(1, steps):  # both ends inside the knot, so the ribbon never folds on itself
        s = math.tau * k / steps
        bulge = (1 - math.cos(s)) / 2
        x = LOOP_LENGTH * bulge
        z = LOOP_HEIGHT * math.sin(s) * bulge
        x, z = x * math.cos(tilt) - z * math.sin(tilt), x * math.sin(tilt) + z * math.cos(tilt)
        half = (LOOP_NARROW + (LOOP_WIDE - LOOP_NARROW) * bulge) / 2
        rows.append([(side * x, -half, BOW_Z + KNOT_Z + z), (side * x, half, BOW_Z + KNOT_Z + z)])
    return rows


def tail(side):
    turn = math.radians(TAIL_TURN * side)
    along = (math.sin(turn), -math.cos(turn))
    across = (math.cos(turn), math.sin(turn))
    lid_top = LID_Z + LID_HEIGHT - BOW_Z + TAIL_THICK / 2 + 0.0005
    rows = []
    steps = 8
    for k in range(steps + 1):
        u = k / steps
        z = BOW_Z + lid_top + (KNOT_Z * 0.6 - lid_top) * (1 - u) ** 2
        row = []
        for a in (-1, 0, 1):
            reach = TAIL_LENGTH * u - (TAIL_NOTCH * u ** 3 if a == 0 else 0)
            row.append((along[0] * reach + across[0] * a * TAIL_WIDTH / 2,
                        along[1] * reach + across[1] * a * TAIL_WIDTH / 2, z))
        rows.append(row)
    return rows


parts = [
    strip('bow loops', [(loop(1), False), (loop(-1), False)], gold, bow, LOOP_THICK, 0, angle=50),
    strip('bow tails', [(tail(1), False), (tail(-1), False)], gold, bow, TAIL_THICK, 0, angle=50),
    t.sphere('bow knot', 0.03, (0, 0, BOW_Z + KNOT_Z), gold, bow, scale=(0.9, 1.15, 0.85),
             segments=16, rings=8),
]
for obj in parts + [bpy.data.objects['ribbon lid'], bpy.data.objects['ribbon lid cross']]:
    t._apply_modifiers(obj)
t.join(parts, 'ribbon bow')
t.join([bpy.data.objects['ribbon lid'], bpy.data.objects['ribbon lid cross']], 'ribbon lid')

t.export('present', budget=BUDGET)
