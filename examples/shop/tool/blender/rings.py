"""The Stacking Rings: five plush rings on a weighted base with a beech post and a wobbly cap.

Parts, each a child of the root: 'peg' (the base and its post; its origin is the middle of the base,
on the floor), 'ring 0' (the biggest, at the bottom) to 'ring 4' (the top), each with its origin at
its own centre, and 'cap' (the ball on top; its origin at its centre). The base and the cap take the
paint; the rings keep their own colours, red to blue from the bottom up.
"""

import math
import os
import sys

import bmesh
import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import toybox as t  # noqa: E402

GOLD = 0xF2B632  # the first colourway, Rainbow; the app repaints 'paint' meshes per colourway
BEECH = 0xC8A27A

# The rings from 'ring 0' at the bottom to 'ring 4' at the top: colour, radius (centre to the middle
# of the tube), the tube's half-width, and its half-height (a little squashed, so they look plush).
RING_COLOURS = [0xE5533D, 0xF39237, 0xF2C94C, 0x5BB56A, 0x4A90D9]
RING_NAMES = ['red', 'orange', 'yellow', 'green', 'blue']
RING_RADII = [0.35, 0.302, 0.257, 0.215, 0.178]
RING_TUBES = [0.118, 0.112, 0.105, 0.098, 0.091]
SQUASH = 0.86
RING_HEIGHTS = [tube * SQUASH for tube in RING_TUBES]
ROUNDNESS = 2.5  # the tube's cross-section: 2 is an ellipse, more is boxier
LOBES = 9  # stitched seams round each ring
PINCH = 0.13  # how far a seam pulls the tube in

# The base: a chunky puck with a rounded rim and a low dome.
BASE_RADIUS = 0.56
RIM_RADIUS = 0.06  # the rounding of its top edge
WALL_TOP = 0.08  # where the side wall starts to round over
DOME_EDGE = WALL_TOP + RIM_RADIUS  # the dome's height at the rim
DOME_TOP = 0.19  # the dome's height in the middle

CAP_RADIUS = 0.135
CAP_GAP = 0.035  # the stretch of post that shows between the top ring and the cap


def _section(index, phi):
    """A point (dr, dz) on ring [index]'s cross-section, at angle [phi] round it."""
    c, s = math.cos(phi), math.sin(phi)
    e = 2 / ROUNDNESS
    return (RING_TUBES[index] * math.copysign(abs(c) ** e, c),
            RING_HEIGHTS[index] * math.copysign(abs(s) ** e, s))


def _inside(index, centre_z, r, z):
    """Whether (r, z) lies inside ring [index]'s cross-section when its centre is at [centre_z]."""
    dr = (r - RING_RADII[index]) / RING_TUBES[index]
    dz = (z - centre_z) / RING_HEIGHTS[index]
    return abs(dr) ** ROUNDNESS + abs(dz) ** ROUNDNESS < 1


def _base_height(r):
    """The height of the base's top surface at radius [r]."""
    edge = BASE_RADIUS - RIM_RADIUS
    if r <= edge:
        return DOME_EDGE + (DOME_TOP - DOME_EDGE) * (1 - (r / edge) ** 2)
    if r >= BASE_RADIUS:
        return 0.0
    return WALL_TOP + math.sqrt(max(0.0, RIM_RADIUS ** 2 - (r - edge) ** 2))


def _rest_heights():
    """Each ring's centre height at rest: ring 0 sits on the base's dome, each other ring on the
    ring below it."""
    samples = [2 * math.pi * k / 180 for k in range(180)]
    lowest = 0.0
    for phi in samples:
        dr, dz = _section(0, phi)
        lowest = max(lowest, _base_height(RING_RADII[0] + dr) - dz)
    heights = [lowest + 0.002]
    for i in range(1, len(RING_RADII)):
        z = heights[-1]
        while True:
            clash = any(_inside(i - 1, heights[-1], RING_RADII[i] + dr, z + dz)
                        for dr, dz in (_section(i, phi) for phi in samples))
            clash = clash or any(_inside(i, z, RING_RADII[i - 1] + dr, heights[-1] + dz)
                                 for dr, dz in (_section(i - 1, phi) for phi in samples))
            if not clash:
                break
            z += 0.001
        heights.append(z)
    return heights


def plush_ring(name, index, location, mat, parent, steps=36, sides=12):
    """Ring [index] as one soft, squashed doughnut, pinched in at [LOBES] stitched seams."""
    bm = bmesh.new()
    rows = []
    for j in range(steps):
        theta = 2 * math.pi * j / steps
        # 1 in the middle of a lobe, 0 on a seam.
        swell = abs(math.sin(LOBES * theta / 2)) ** 0.6
        shrink = 1 - PINCH * (1 - swell)
        row = []
        for k in range(sides):
            dr, dz = _section(index, 2 * math.pi * k / sides)
            r = RING_RADII[index] + dr * shrink
            row.append(bm.verts.new((r * math.cos(theta), r * math.sin(theta), dz * shrink)))
        rows.append(row)
    for j in range(steps):
        a, b = rows[j], rows[(j + 1) % steps]
        for k in range(sides):
            bm.faces.new((a[k], b[k], b[(k + 1) % sides], a[(k + 1) % sides]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = location
    return t._finish(obj, name, mat, parent, angle=180)


def _arc(centre, radius, start, end, count):
    """[count] + 1 (r, z) points on a circle about [centre], from angle [start] to [end] degrees."""
    return [(centre[0] + radius * math.cos(math.radians(start + (end - start) * i / count)),
             centre[1] + radius * math.sin(math.radians(start + (end - start) * i / count)))
            for i in range(count + 1)]


t.reset()
paint = t.material('paint', GOLD, roughness=0.35)
beech = t.material('beech', BEECH, roughness=0.55)
felts = [t.material('felt ' + n, c, roughness=0.85) for n, c in zip(RING_NAMES, RING_COLOURS)]

heights = _rest_heights()
top_ring = heights[-1] + RING_HEIGHTS[-1]
cap_z = top_ring + CAP_GAP + CAP_RADIUS * 0.94

# The peg: the weighted base, a beech post and a beech washer where the post meets the dome.
peg = t.pivot('peg')
edge = BASE_RADIUS - RIM_RADIUS
profile = [(0.0, 0.0), (BASE_RADIUS - 0.03, 0.0)]
profile += _arc((BASE_RADIUS - 0.03, 0.03), 0.03, -90, 0, 3)[1:]
profile += _arc((edge, WALL_TOP), RIM_RADIUS, 0, 90, 6)[1:]
profile += [(edge * f, _base_height(edge * f)) for f in (0.8, 0.6, 0.4, 0.2)] + [(0.0, DOME_TOP)]
t.lathe('paint base', profile, paint, peg, steps=40)
post_top = cap_z
t.cylinder('post', 0.068, post_top - DOME_TOP + 0.01, (0, 0, (post_top + DOME_TOP - 0.01) / 2),
           beech, peg, top_radius=0.054, round=0.012, vertices=20, segments=1)
t.torus('washer', 0.075, 0.022, (0, 0, DOME_TOP + 0.004), beech, peg, segments=18,
        tube_segments=6)

# The rings.
for i, z in enumerate(heights):
    ring = t.pivot(f'ring {i}', (0, 0, z))
    plush_ring(f'felt {i}', i, (0, 0, z), felts[i], ring)

# The cap: a painted ball, a little squashed, on a beech collar that slips over the post.
cap = t.pivot('cap', (0, 0, cap_z))
t.sphere('paint cap', CAP_RADIUS, (0, 0, cap_z), paint, cap, scale=(1, 1, 0.94), segments=22,
         rings=12)
t.torus('cap collar', 0.06, 0.02, (0, 0, cap_z - CAP_RADIUS * 0.94 + 0.012), beech, cap,
        segments=18, tube_segments=6)

t.hotspot('Wobbly cap', (0, -CAP_RADIUS - 0.005, cap_z), cap)
ring2 = bpy.data.objects['ring 2']
t.hotspot('Soft rings', (0, -RING_RADII[2] - RING_TUBES[2], heights[2]), ring2)
t.hotspot('Weighted base', (0, -BASE_RADIUS - 0.005, 0.06), peg)

t.merge_part_meshes([peg, cap])
# The parts the app moves (lib/src/models/rings.dart): each one's meshes but its paint in one.
t.palette_join('rings palette',
               groups=['peg', 'ring 0', 'ring 1', 'ring 2', 'ring 3', 'ring 4', 'cap'])
print('ring heights', [round(z, 4) for z in heights], 'cap', round(cap_z, 4))
t.export('rings')
