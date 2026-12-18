"""The Dig-It Digger: a chunky toy excavator, side-on, its arm reaching towards +X.

Its left side, with the cab, faces the front (-Y). Parts:
- 'tracks': the undercarriage. Its origin is on the floor under the turntable, 0.12 behind the toy's
  centre, so the whole digger, arm and all, is centred.
- 'body': the house, a child of 'tracks'. Its origin is on the slew axis, on top of the
  turntable.
- 'arm': the shoulder, an empty in the house at the boom's foot.
- 'boom', 'stick', 'bucket': the arm's joints, each a child of the one before. Each one's origin is
  the joint, its bone runs along its local +X as long as diggerJoints (lib/src/motion/digger_dig.dart)
  says, and at rest it is turned by the joint's rest angle (rotation_euler Y = -rest).
- 'snow': a heap of snow on the floor at the front right, where the digger digs; its origin in
  the middle of its base, at SNOW_AT, so the app can squash it as a scoop comes out.
"""

import math
import os
import sys

import bmesh
import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import toybox as t  # noqa: E402

SUNFLOWER = 0xF2B632  # the first colourway; the app repaints 'paint' meshes per colourway
RUBBER = 0x2B2B30
STEEL = 0x9AA3AD
GLASS = 0x6F97AD
BEACON = 0xF2541B  # the one accent: the beacon on the cab roof

# diggerJoints in lib/src/motion/digger_dig.dart: name, bone length, rest turn in degrees.
JOINTS = [('boom', 0.5, 45.0), ('stick', 0.5, -135.0), ('bucket', 0.24, -15.0)]

TRACKS_AT = -0.12  # the undercarriage's centre, behind x = 0 so the digger is centred
TRACK_Y = 0.27  # each track's centre line, either side of y = 0
TRACK_R = 0.12  # the height of the drum centres, and the track's outer radius over its pads
TRACK_SPAN = 0.64  # between the centres of a track's end drums
TRACK_HALF = 0.085  # half a track's width
BELT_OUT = 0.104  # the belt's outer radius at the ends, under the pads
BELT_IN = 0.077  # its inner radius
DECK = 0.26  # the top of the turntable, where the house stands
SHOULDER = (0.27, 0.09, 0.22)  # the arm's pivot in the house
SNOW_AT = (0.42, -0.44)  # the snow heap's middle on the floor, front right of the tracks

t.reset()
paint = t.material('paint', SUNFLOWER, roughness=0.4)
rubber = t.material('rubber', RUBBER, roughness=0.85)
steel = t.material('steel', STEEL, roughness=0.35, metallic=0.6)
glass = t.material('glass', GLASS, roughness=0.12)
beacon = t.material('beacon', BEACON, roughness=0.3)


def hang(obj, parent):
    """Hangs [obj] under [parent], reading its location and rotation as offsets in [parent]."""
    obj.parent = parent
    obj.matrix_parent_inverse.identity()
    return obj


def part(name, parent=None, location=(0, 0, 0), rotation=(0, 0, 0)):
    """An empty at [location] turned by [rotation] (degrees), both in [parent]'s axes."""
    made = t.pivot(name, location, rotation=rotation)
    return hang(made, parent) if parent is not None else made


def mesh(name, bm, mat, parent, bevel=0.0, segments=2, angle=40):
    """An object from bmesh [bm], in [parent]'s axes."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    data = bpy.data.meshes.new(name)
    bm.to_mesh(data)
    bm.free()
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    t._finish(obj, name, mat, None, bevel=bevel, segments=segments, angle=angle)
    return hang(obj, parent)


def prism(outline, y0, y1):
    """The outline [(x, z), ...] in the x-z plane, extruded along y from y0 to y1."""
    bm = bmesh.new()
    low = [bm.verts.new((x, y0, z)) for x, z in outline]
    high = [bm.verts.new((x, y1, z)) for x, z in outline]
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


def hull(points):
    """The convex hull of 2D [points], counter-clockwise."""
    pts = sorted(set((round(x, 6), round(z, 6)) for x, z in points))

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lower, upper = [], []
    for p in pts:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(pts):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return lower[:-1] + upper[:-1]


def stadium(x0, x1, zc, r, steps=8):
    """A stadium outline round the circles of radius [r] at (x0, zc) and (x1, zc)."""
    return arc(x1, zc, r, -90, 90, steps) + arc(x0, zc, r, 90, 270, steps)


def cyl(name, radius, depth, location, mat, parent, axis='z', round=0.006, vertices=16,
        segments=1):
    """A cylinder along [axis] ('x', 'y' or 'z'), centred on [location] in [parent]'s axes. Its
    rims are rounded by [round]; keep [vertices] at 14 or more when they are, or the bevel rounds
    the facets of its sides too. Toybox's cylinder always takes three bevel segments' worth of
    triangles, too many for the digger's dozens of small round parts."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=vertices, radius1=radius,
                          radius2=radius, depth=depth)
    turn = {'z': lambda x, y, z: (x, y, z), 'y': lambda x, y, z: (x, z, -y),
            'x': lambda x, y, z: (z, y, -x)}[axis]
    for v in bm.verts:
        p = turn(*v.co)
        v.co = (p[0] + location[0], p[1] + location[1], p[2] + location[2])
    return mesh(name, bm, mat, parent, bevel=round, segments=segments)


def along_y(name, radius, depth, location, mat, parent, round=0.006, vertices=16):
    return cyl(name, radius, depth, location, mat, parent, 'y', round, vertices)


def along_x(name, radius, depth, location, mat, parent, round=0.006, vertices=16):
    return cyl(name, radius, depth, location, mat, parent, 'x', round, vertices)


def block(name, low, high, mat, parent, round=0.02, segments=1):
    """A box from corner [low] to corner [high] in [parent]'s axes, its edges rounded by [round]."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = [lo + (h - lo) * (c + 0.5) for lo, h, c in zip(low, high, v.co)]
    return mesh(name, bm, mat, parent, bevel=round, segments=segments)


# ---------------------------------------------------------------------------------------------
# The undercarriage.

tracks = part('tracks', location=(TRACKS_AT, 0, 0))
ends = (-TRACK_SPAN / 2, TRACK_SPAN / 2)


def belt_frames(radius, steps=10):
    """Points round a track's stadium at [radius] from the drum centres: (x, z, normal x, normal z),
    from the bottom of the front drum, round the front, back along the top and round the rear."""
    out = []
    for i in range(steps + 1):
        a = math.radians(-90 + 180 * i / steps)
        out.append((ends[1] + radius * math.cos(a), TRACK_R + radius * math.sin(a),
                    math.cos(a), math.sin(a)))
    for i in range(steps + 1):
        a = math.radians(90 + 180 * i / steps)
        out.append((ends[0] + radius * math.cos(a), TRACK_R + radius * math.sin(a),
                    math.cos(a), math.sin(a)))
    return out


def rounded_rect(half_a, half_b, r, steps=2):
    """A rectangle's outline, 2 half_a by 2 half_b, corners rounded by [r], counter-clockwise."""
    pts = []
    for cx, cz, a0 in ((half_a - r, half_b - r, 0), (-half_a + r, half_b - r, 90),
                       (-half_a + r, -half_b + r, 180), (half_a - r, -half_b + r, 270)):
        pts += arc(cx, cz, r, a0, a0 + 90, steps)
    return pts


def belt(name, yc):
    """The rubber belt round one track: a rounded band swept round the stadium."""
    bm = bmesh.new()
    mid = (BELT_OUT + BELT_IN) / 2
    section = rounded_rect((BELT_OUT - BELT_IN) / 2, TRACK_HALF, 0.012)
    rings = []
    for x, z, nx, nz in belt_frames(mid):
        rings.append([bm.verts.new((x + a * nx, yc + w, z + a * nz)) for a, w in section])
    for i in range(len(rings)):
        a, b = rings[i], rings[(i + 1) % len(rings)]
        for k in range(len(section)):
            m = (k + 1) % len(section)
            bm.faces.new((a[k], a[m], b[m], b[k]))
    return mesh(name, bm, rubber, tracks, angle=50)


def pads(name, yc, count=22):
    """The track's cleats, spaced evenly round the belt's outside. Walking the stadium from the
    front of its bottom run: the bottom run rearwards, round the rear drum, the top run forwards
    and round the front drum."""
    straight = TRACK_SPAN
    bend = math.pi * BELT_OUT
    total = 2 * straight + 2 * bend
    bm = bmesh.new()
    for i in range(count):
        s = total * (i + 0.5) / count
        if s < straight:
            x, z, nx, nz, tx, tz = ends[1] - s, TRACK_R - BELT_OUT, 0, -1, -1, 0
        elif s < straight + bend:
            a = -math.pi / 2 - (s - straight) / BELT_OUT
            nx, nz = math.cos(a), math.sin(a)
            x, z = ends[0] + BELT_OUT * nx, TRACK_R + BELT_OUT * nz
            tx, tz = nz, -nx
        elif s < 2 * straight + bend:
            x, z, nx, nz, tx, tz = ends[0] + (s - straight - bend), TRACK_R + BELT_OUT, 0, 1, 1, 0
        else:
            a = math.pi / 2 - (s - 2 * straight - bend) / BELT_OUT
            nx, nz = math.cos(a), math.sin(a)
            x, z = ends[1] + BELT_OUT * nx, TRACK_R + BELT_OUT * nz
            tx, tz = nz, -nx
        # A box: 'along' the belt, 'out' from it, 'w' across it.
        v = {}
        for ia, along in enumerate((-1, 1)):
            for io, out in enumerate((-0.006, TRACK_R - BELT_OUT)):
                # A cleat narrows towards its tread, so its sides catch the light.
                half = 0.019 if io == 0 else 0.012
                for iw, w in enumerate((-TRACK_HALF + 0.003, TRACK_HALF - 0.003)):
                    v[ia, io, iw] = bm.verts.new((x + along * half * tx + out * nx, yc + w,
                                                  z + along * half * tz + out * nz))
        for quad in (((0, 0, 0), (1, 0, 0), (1, 1, 0), (0, 1, 0)),
                     ((0, 0, 1), (0, 1, 1), (1, 1, 1), (1, 0, 1)),
                     ((0, 0, 0), (0, 1, 0), (0, 1, 1), (0, 0, 1)),
                     ((1, 0, 0), (1, 0, 1), (1, 1, 1), (1, 1, 0)),
                     ((0, 0, 0), (0, 0, 1), (1, 0, 1), (1, 0, 0)),
                     ((0, 1, 0), (1, 1, 0), (1, 1, 1), (0, 1, 1))):
            bm.faces.new([v[k] for k in quad])
    return mesh(name, bm, rubber, tracks, angle=35)


def gear(teeth, root, tip):
    """A sprocket's outline: [teeth] square-ish teeth from radius [root] to [tip]."""
    pts = []
    for i in range(teeth):
        a = 2 * math.pi * i / teeth
        step = 2 * math.pi / teeth
        for frac, r in ((0.0, root), (0.18, tip), (0.5, tip), (0.68, root)):
            b = a + frac * step
            pts.append((r * math.cos(b), r * math.sin(b)))
    return pts


for side, yc in (('near', -TRACK_Y), ('far', TRACK_Y)):
    out = 1 if yc > 0 else -1
    belt(f'{side} belt', yc)
    pads(f'{side} pads', yc)
    # The track frame fills the belt's loop; the wheels sit proud of its outer face.
    frame = prism(stadium(ends[0], ends[1], TRACK_R, BELT_IN - 0.006), yc - 0.06, yc + 0.06)
    mesh(f'paint {side} track frame', frame, paint, tracks, bevel=0.012, segments=2)
    face = yc + out * 0.06
    for end, x in (('rear', ends[0]), ('front', ends[1])):
        if end == 'rear':
            outline = [(x + px, TRACK_R + pz) for px, pz in gear(10, 0.056, 0.07)]
            mesh(f'{side} sprocket', prism(outline, face, face + out * 0.022), steel, tracks,
                 bevel=0.004, segments=1, angle=30)
        else:
            along_y(f'{side} idler', 0.066, 0.022, (x, face + out * 0.011, TRACK_R), steel,
                    tracks, round=0.006, vertices=18)
        along_y(f'paint {side} {end} hub', 0.03, 0.014, (x, face + out * 0.027, TRACK_R), paint,
                tracks, round=0.005, vertices=14)
    for i, x in enumerate((-0.165, 0.0, 0.165)):
        z = TRACK_R - BELT_IN + 0.034
        along_y(f'{side} roller {i}', 0.032, 0.018, (x, face + out * 0.009, z), steel, tracks,
                round=0.005, vertices=14)
        along_y(f'{side} roller {i} cap', 0.014, 0.008, (x, face + out * 0.02, z), rubber, tracks,
                round=0, vertices=10)

block('cross frame', (-0.23, -0.2, 0.08), (0.23, 0.2, 0.17), rubber, tracks, round=0.02)
cyl('turntable', 0.2, 0.07, (0, 0, DECK - 0.035), rubber, tracks, round=0.012, vertices=24)

# ---------------------------------------------------------------------------------------------
# The house: deck, counterweight, engine hood, cab and the boom's foot.

body = part('body', tracks, (0, 0, DECK))

block('paint house', (-0.35, -0.26, 0.0), (0.27, 0.26, 0.2), paint, body, round=0.045, segments=2)
along_y('paint counterweight', 0.13, 0.52, (-0.35, 0, 0.13), paint, body, round=0.05, vertices=24)
block('paint engine hood', (-0.34, -0.2, 0.17), (-0.06, 0.25, 0.3), paint, body, round=0.04, segments=2)
for i, y in enumerate((-0.11, -0.04, 0.03, 0.1)):
    block(f'hood vent {i}', (-0.3, y - 0.017, 0.29), (-0.1, y + 0.017, 0.31), rubber, body,
          round=0.008)
cyl('exhaust', 0.022, 0.16, (-0.24, 0.18, 0.36), steel, body, round=0, vertices=12)
cyl('exhaust cap', 0.028, 0.022, (-0.24, 0.18, 0.44), rubber, body, round=0.006, vertices=14)

# The cab: a painted tub, corner posts and a mullion framing the glass, and a rounded roof.
CAB_X = (-0.01, 0.26)
CAB_Y = (-0.255, -0.01)
block('paint cab', (CAB_X[0], CAB_Y[0], 0.16), (CAB_X[1], CAB_Y[1], 0.33), paint, body,
      round=0.035, segments=2)
block('cab glass', (CAB_X[0] + 0.012, CAB_Y[0] + 0.012, 0.3), (CAB_X[1] - 0.012, CAB_Y[1] - 0.012,
                                                                 0.5), glass, body, round=0.012)
for i, x in enumerate((CAB_X[0] + 0.02, CAB_X[1] - 0.02)):
    for j, y in enumerate((CAB_Y[0] + 0.02, CAB_Y[1] - 0.02)):
        block(f'paint cab post {i}{j}', (x - 0.02, y - 0.02, 0.3), (x + 0.02, y + 0.02, 0.51),
              paint, body, round=0.012)
block('paint cab mullion', (0.1, CAB_Y[0], 0.31), (0.124, CAB_Y[0] + 0.03, 0.5), paint, body,
      round=0.008)
block('paint cab roof', (CAB_X[0] - 0.03, CAB_Y[0] - 0.025, 0.49),
      (CAB_X[1] + 0.03, CAB_Y[1] + 0.025, 0.55), paint, body, round=0.025, segments=2)
cyl('beacon base', 0.024, 0.014, (0.03, -0.07, 0.555), rubber, body, round=0, vertices=12)
hang(t.sphere('beacon', 0.022, (0.03, -0.07, 0.565), beacon, scale=(1, 1, 1.25), segments=12,
              rings=6), body)

# The boom's foot: two plates either side of the boom's root, round the shoulder pin.
sx, sy, sz = SHOULDER
foot = hull(arc(sx, sz, 0.07, 0, 360, 18) + [(sx - 0.13, 0.16), (sx + 0.02, 0.16)])
for i, y in enumerate((sy - 0.072, sy + 0.072)):
    mesh(f'paint boom foot {i}', prism(foot, y - 0.013, y + 0.013), paint, body, bevel=0.008)

# ---------------------------------------------------------------------------------------------
# The arm: a joint per diggerJoints entry, each with its beam, pin and hydraulic ram.

arm = part('arm', body, SHOULDER)
joints = {}
parent, at = arm, 0.0
for name, length, rest in JOINTS:
    # At the end of its parent's bone (the boom at the shoulder), turned by its rest as the shop's
    # 'rotate' turns: about its Y, carrying +X towards +Z.
    joints[name] = parent = part(name, parent, (at, 0, 0), (0, -rest, 0))
    at = length
boom, stick, bucket = joints['boom'], joints['stick'], joints['bucket']


def link(length, r0, r1, steps=8):
    """A beam's side outline along +x: round ends of radius r0 at 0 and r1 at [length]."""
    return arc(length, 0, r1, -90, 90, steps) + arc(0, 0, r0, 90, 270, steps)


def ram(joint, name, length, r0, r1):
    """A hydraulic ram along the top (+z) of a beam: a dark barrel, a steel rod and painted lugs."""
    def top(x):
        return r0 + (r1 - r0) * x / length

    z = max(r0, r1) + 0.04
    x0, x1, x2 = 0.12 * length, 0.56 * length, 0.84 * length
    along_x(f'{name} ram', 0.027, x1 - x0, ((x0 + x1) / 2, 0, z), rubber, joint, round=0.008,
            vertices=16)
    along_x(f'{name} ram rod', 0.013, x2 - x1 + 0.03, ((x1 - 0.03 + x2) / 2, 0, z), steel, joint,
            round=0, vertices=10)
    along_x(f'{name} ram gland', 0.02, 0.016, (x1 + 0.006, 0, z), steel, joint, round=0,
            vertices=12)
    for i, x in enumerate((x0, x2)):
        block(f'paint {name} ram lug {i}', (x - 0.022, -0.02, top(x) - 0.02), (x + 0.022, 0.02, z),
              paint, joint, round=0.01)
        along_y(f'{name} ram pin {i}', 0.014, 0.052, (x, 0, z), steel, joint, round=0,
                vertices=10)


# The boom: a tapered beam with round ends, its pin through the shoulder.
B_LEN = JOINTS[0][1]
mesh('paint boom beam', prism(link(B_LEN, 0.066, 0.052), -0.055, 0.055), paint, boom,
     bevel=0.018, segments=1)
along_y('boom pin', 0.03, 0.2, (0, 0, 0), steel, boom, vertices=16)
ram(boom, 'boom', B_LEN, 0.066, 0.052)

# The stick: slimmer, hanging from the boom's tip.
S_LEN = JOINTS[1][1]
mesh('paint stick beam', prism(link(S_LEN, 0.05, 0.04), -0.042, 0.042), paint, stick,
     bevel=0.014, segments=1)
along_y('stick pin', 0.024, 0.15, (0, 0, 0), steel, stick, vertices=16)
ram(stick, 'stick', S_LEN, 0.05, 0.04)

# The bucket: its bone runs from the pivot to the lip. In the scoop's own (u, v) axes the back
# drops from the pivot along +v and curves round to a floor along +u out to the lip, a quarter
# ellipse; turning (u, v) by TILT lands the lip on the bone.
K_LEN = JOINTS[2][1]
TILT = math.radians(44)
REACH, DEPTH = K_LEN * math.cos(TILT), K_LEN * math.sin(TILT)
TOP = 0.03  # where the back starts, past the pin
PLATE = 0.018
WIDTH = 0.22


def scoop(u, v):
    return (u * math.cos(TILT) + v * math.sin(TILT), -u * math.sin(TILT) + v * math.cos(TILT))


inner, outer = [], []
STEPS = 10
for i in range(STEPS + 1):
    a = math.pi / 2 * i / STEPS
    u, v = REACH - REACH * math.cos(a), TOP + (DEPTH - TOP) * math.sin(a)
    du, dv = REACH * math.sin(a), (DEPTH - TOP) * math.cos(a)
    n = math.hypot(du, dv)
    nu, nv = -dv / n, du / n  # the left normal, which points out of the scoop
    inner.append(scoop(u, v))
    outer.append(scoop(u + PLATE * nu, v + PLATE * nv))
mesh('bucket back', prism(inner + list(reversed(outer)), -WIDTH / 2, WIDTH / 2), steel, bucket,
     bevel=0.006, segments=1)
side = outer + [scoop(0, 0)]
for i, y in enumerate((-WIDTH / 2, WIDTH / 2 - PLATE)):
    mesh(f'bucket side {i}', prism(side, y, y + PLATE), steel, bucket, bevel=0.006, segments=1)
# Lugs from the pin to the back, either side of the stick.
lug = hull(arc(0, 0, 0.036, 0, 360, 14) + outer[:4] + inner[:4])
for i, y in enumerate((-0.062, 0.062)):
    mesh(f'paint bucket lug {i}', prism(lug, y - 0.012, y + 0.012), paint, bucket, bevel=0.006,
         segments=1)
along_y('bucket pin', 0.022, WIDTH + 0.03, (0, 0, 0), steel, bucket, vertices=16)
# The cutting edge and four teeth along the floor's line, past the lip.
lip_u = REACH
for i, y in enumerate((-0.08, -0.027, 0.027, 0.08)):
    x, z = scoop(lip_u + 0.022, DEPTH + PLATE / 2)
    hang(t.cylinder(f'bucket tooth {i}', 0.017, 0.05, (x, y, z), rubber,
                    rotation=(0, 90 + math.degrees(TILT), 0), top_radius=0.004, round=0,
                    vertices=10), bucket)

# ---------------------------------------------------------------------------------------------
# The snow heap: lumps of snow, flattened and piled, with a rounded top.

snow_mat = t.material('snow', 0xF3F6FA, roughness=0.9)
heap = part('snow', None, (SNOW_AT[0], SNOW_AT[1], 0))
lumps = []
for i, (dx, dy, r, h) in enumerate([
    (0.0, 0.0, 0.15, 0.13), (0.09, 0.05, 0.09, 0.08), (-0.08, 0.06, 0.08, 0.07),
    (0.05, -0.09, 0.08, 0.06), (-0.07, -0.07, 0.07, 0.06), (0.02, 0.02, 0.08, 0.17),
]):
    # A dome standing on the floor: nothing pokes below it.
    lump = t.lathe(f'snow lump {i}', [
        (0.0, 0.0), (r, 0.0), (r * 0.93, h * 0.4), (r * 0.7, h * 0.78), (r * 0.35, h * 0.97),
        (0.0, h),
    ], snow_mat, location=(SNOW_AT[0] + dx, SNOW_AT[1] + dy, 0), steps=12, angle=60)
    lumps.append(hang(lump, heap))
    lump.location = (dx, dy, 0)
t.join(lumps, 'snow heap')

# ---------------------------------------------------------------------------------------------
# Hotspots, where the old primitive model had them.

hang(t.pivot('hotspot Boom', (B_LEN / 2, -0.06, 0.06)), boom)
hang(t.pivot('hotspot Bucket', (K_LEN, 0, 0)), bucket)
hang(t.pivot('hotspot Tracks', (TRACK_SPAN / 2 + TRACK_R * 0.7, -TRACK_Y - TRACK_HALF,
                                TRACK_R * 1.3)), tracks)

t.merge_part_meshes([tracks, body, boom, stick, bucket])
# The parts the app moves (lib/src/models/digger.dart): each one's meshes but its paint in one.
t.palette_join('digger palette', groups=['tracks', 'body', 'arm', 'boom', 'stick', 'bucket', 'snow'])
t.export('digger')
