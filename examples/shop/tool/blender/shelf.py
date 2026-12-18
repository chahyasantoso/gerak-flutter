"""The shop's Christmas shelf: a round red stand under snow, a decorated tree in the middle, a plate
for each toy and presents between them.

Not a toy, so the toy rules about size do not apply. The app hangs it under its turning 'shelf'
node, so the shelf's top (the plates' tops) is at Z = 0 and toy i stands on plate i, at the slot
lib/src/motion/shelf_layout.dart gives it: (R sin a, -R cos a) with R = 2.3 and a = i * 72 degrees.

Nodes the app uses:
- 'tree': the whole tree, its lights and its star, its origin at the foot of the trunk on the
  shelf's top; the app shakes it from there.
- 'star': the star on top, in 'tree', its origin at its centre; the app turns it slowly.
- 'bulbs 0' to 'bulbs 3': the tree's lights, in 'tree', one glowing colour each; the app twinkles
  each.
- 'present <slot> big', 'present <slot> small', 'present <slot> under': each present, its origin
  in the middle of its base, so the app can make it hop. Slot i's presents stand after toy i, the
  'under' one by the tree.
- 'turntable': the turntable a product page stands its toy on, its origin in the middle of its felt
  top. It waits at the shelf's middle, inside the tree's trunk; the app takes it out of the shelf
  as the models load and stands it in front of the shelf, keeping only its turn.
"""

import math
import os
import random
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import toybox as t  # noqa: E402

SLOT_RADIUS = 2.3
SLOTS = 5
RIM = 3.05

t.reset()
rand = random.Random(2026)

LACQUER = 0xA51E2E
GOLD = 0xE2B54A
GREEN_FELT = 0x2E6B45

red = t.material('red lacquer', LACQUER, roughness=0.35)
gold = t.material('gold', GOLD, roughness=0.3, metallic=0.8)
snow = t.material('snow', 0xF3F6FA, roughness=0.92)
felt_red = t.material('red felt', 0xB3242F, roughness=0.95)
felt_green = t.material('green felt', GREEN_FELT, roughness=0.95)
pine = t.material('pine', 0x1E6B3C, roughness=0.75)
pine_dark = t.material('pine dark', 0x15532E, roughness=0.75)
bark = t.material('bark', 0x6B4428, roughness=0.8)
star_gold = t.material('star', 0xFFD54A, roughness=0.25, metallic=0.3, glow=2.5)
bauble_mats = [
    t.material('bauble red', 0xD62839, roughness=0.18, metallic=0.4),
    t.material('bauble gold', 0xF2C14E, roughness=0.18, metallic=0.7),
    t.material('bauble silver', 0xD4DAE2, roughness=0.15, metallic=0.8),
]
bulb_colours = [0xFF5A4F, 0xFFC94A, 0x6CF59A, 0x6EC2FF]
bulb_mats = [t.material(f'bulb {i}', c, roughness=0.3, glow=3.0)
             for i, c in enumerate(bulb_colours)]
wraps = [
    t.material('wrap red', 0xC8323C, roughness=0.55),
    t.material('wrap green', 0x2E7D4F, roughness=0.55),
    t.material('wrap white', 0xF4F1EA, roughness=0.6),
    t.material('wrap blue', 0x2B4C7E, roughness=0.55),
    t.material('wrap gold', 0xE8B84A, roughness=0.45, metallic=0.4),
]
ribbons = [gold, t.material('ribbon white', 0xFFFFFF, roughness=0.5), felt_red]


def around(angle_deg, radius, z=0.0):
    a = math.radians(angle_deg)
    return (radius * math.sin(a), -radius * math.cos(a), z)


# The stand: red lacquer with a gold band, under a cap of snow that droops over its edge.
stand = t.lathe('stand', [
    (0.0, -0.34), (2.85, -0.34), (2.97, -0.33), (3.03, -0.3), (RIM, -0.25), (RIM, -0.07),
    (3.0, -0.04), (0.0, -0.04),
], red, steps=64, angle=35)
t.split_by_height(stand, bands=[-0.27, -0.22], mats=[red, gold, red],
                  names={'red lacquer': 'stand', 'gold': 'stand band'})
t.lathe('snow cover', [
    (0.0, -0.02), (2.92, -0.02), (3.02, -0.03), (3.08, -0.06), (3.1, -0.1), (3.07, -0.13),
    (3.03, -0.11),
], snow, steps=64, angle=60)

# A plate under each toy, red and green in turn, with a gold rim; its top is the floor, Z = 0.
for i in range(SLOTS):
    x, y, _ = around(i * 360 / SLOTS, SLOT_RADIUS)
    t.cylinder(f'plate {i}', 0.8, 0.03, (x, y, -0.015), felt_red if i % 2 == 0 else felt_green,
               round=0.01, vertices=36, segments=1)
    t.torus(f'plate rim {i}', 0.8, 0.016, (x, y, -0.006), gold, segments=36, tube_segments=6)

# The tree: a trunk and five tiers, each a cone with a rounded, slightly drooping hem, all in one
# 'tree' empty at the trunk's foot so the app can shake it.
tree = t.pivot('tree', (0, 0, 0))
t.cylinder('trunk', 0.17, 0.4, (0, 0, 0.18), bark, parent=tree, round=0.02, vertices=20)
TIERS = [  # (hem radius, top radius, hem height, top height)
    (1.08, 0.3, 0.26, 0.8),
    (0.9, 0.22, 0.62, 1.12),
    (0.72, 0.16, 0.94, 1.42),
    (0.53, 0.09, 1.22, 1.68),
    (0.34, 0.0, 1.48, 1.92),
]
TREE_TOP = TIERS[-1][3]
for k, (r1, r2, zb, zt) in enumerate(TIERS):
    t.lathe(f'tier {k}', [
        (0.0, zb + 0.06), (r1 * 0.78, zb + 0.02), (r1 * 0.96, zb - 0.01), (r1, zb + 0.03),
        (r1 * 0.9, zb + 0.12), (r2 + (r1 - r2) * 0.35, zt - (zt - zb) * 0.35), (r2, zt),
        (0.0, zt + 0.001),
    ], pine if k % 2 == 0 else pine_dark, parent=tree, steps=32, angle=55)


def envelope(z):
    """How far the tree reaches from its axis at height z."""
    reach = 0.0
    for r1, r2, zb, zt in TIERS:
        if zb <= z <= zt:
            reach = max(reach, r1 + (r2 - r1) * (z - zb) / (zt - zb) * 1.0)
    return reach


# Baubles hung on the tiers' slopes.
groups = [[] for _ in bauble_mats]
for k, (r1, r2, zb, zt) in enumerate(TIERS[:4]):
    count = 9 - 2 * k
    for j in range(count):
        a = j * 360 / count + k * 23 + rand.uniform(-8, 8)
        f = rand.uniform(0.25, 0.55)
        z = zb + (zt - zb) * f
        reach = r1 + (r2 - r1) * f + 0.05
        size = rand.uniform(0.06, 0.08)
        which = (j + k) % len(bauble_mats)
        groups[which].append(t.sphere(f'bauble {k} {j}', size, around(a, reach, z - 0.02),
                                      bauble_mats[which], parent=tree, segments=10, rings=5))
for which, items in enumerate(groups):
    t.join(items, ['baubles red', 'baubles gold', 'baubles silver'][which])

# The lights: a spiral of bulbs round the tree, four colours, one glowing node per colour.
lights = [[] for _ in bulb_mats]
count = 52
for n in range(count):
    f = n / (count - 1)
    z = 0.34 + f * (TREE_TOP - 0.2 - 0.34)
    a = f * 360 * 4.0
    reach = max(envelope(z), 0.08) + 0.035
    lights[n % 4].append(t.sphere(f'bulb {n}', 0.036, around(a, reach, z), bulb_mats[n % 4],
                                  parent=tree, segments=8, rings=5))
for i, items in enumerate(lights):
    t.join(items, f'bulbs {i}')

# The star: a five-pointed star facing the front, gold and shining, turning on its own pivot.
STAR_Z = TREE_TOP + 0.15
star = t.pivot('star', (0, 0, STAR_Z), parent=tree)
points = []
for n in range(10):
    r = 0.2 if n % 2 == 0 else 0.085
    a = math.radians(n * 36)
    points.append((r * math.sin(a), r * math.cos(a)))
mesh = bpy.data.meshes.new('star shape')
verts = [(x, 0, z) for x, z in points]
mesh.from_pydata(verts, [], [list(range(10))])
shape = bpy.data.objects.new('star shape', mesh)
bpy.context.scene.collection.objects.link(shape)
shape.location = (0, 0, STAR_Z)
solid = shape.modifiers.new('Solid', 'SOLIDIFY')
solid.thickness = 0.07
solid.offset = 0
t._finish(shape, 'star shape', star_gold, star, bevel=0.012, segments=2)

# Presents: between the toys near the rim, and under the tree.


def present(name, size, location, turn, wrap, ribbon):
    w, d, h = size
    x, y, z = location
    group = t.pivot(name, (x, y, z), rotation=(0, 0, turn))
    bpy.context.view_layer.update()

    def at(px, py, pz):
        return tuple(group.matrix_world @ Vector((px, py, pz)))

    t.box(f'{name} box', (w, d, h), at(0, 0, h / 2), wrap, group, round=0.015,
          rotation=(0, 0, turn), segments=1)
    t.box(f'{name} ribbon a', (w + 0.012, 0.055, h + 0.012), at(0, 0, h / 2), ribbon, group,
          round=0, rotation=(0, 0, turn))
    t.box(f'{name} ribbon b', (0.055, d + 0.012, h + 0.012), at(0, 0, h / 2), ribbon, group,
          round=0, rotation=(0, 0, turn))
    for side in (-1, 1):
        t.torus(f'{name} bow {side}', 0.055, 0.018, at(side * 0.045, 0, h + 0.03), ribbon, group,
                rotation=(90, side * 30, turn), segments=10, tube_segments=5)
    t.sphere(f'{name} knot', 0.03, at(0, 0, h + 0.015), ribbon, group, segments=8, rings=4)


for i in range(SLOTS):
    a = i * 360 / SLOTS + 360 / SLOTS / 2
    present(f'present {i} big', (0.44, 0.4, 0.34), around(a - 4, 2.5), rand.uniform(-25, 25),
            wraps[i % len(wraps)], ribbons[i % len(ribbons)])
    present(f'present {i} small', (0.26, 0.26, 0.22), around(a + 9, 2.78), rand.uniform(-30, 30),
            wraps[(i + 2) % len(wraps)], ribbons[(i + 1) % len(ribbons)])
    present(f'present {i} under', (0.3, 0.28, 0.24), around(a + 2, 1.32), rand.uniform(-20, 20),
            wraps[(i + 3) % len(wraps)], ribbons[(i + 2) % len(ribbons)])

# Drifts of snow at the tree's foot and by the rim.
drifts = []
for i in range(SLOTS):
    a = i * 360 / SLOTS + 360 / SLOTS / 2
    drifts.append(t.sphere(f'drift rim {i}', 0.34, around(a - 14, 2.66, -0.02), snow,
                           scale=(1.3, 0.8, 0.22), segments=10, rings=5))
    drifts.append(t.sphere(f'drift tree {i}', 0.3, around(a + 30, 1.05, -0.02), snow,
                           scale=(1.2, 0.9, 0.3), segments=10, rings=5))
t.join(drifts, 'drifts')

# The turntable: a gold drum on a red lacquer foot, with a green felt top in a gold rim. Its top is
# its origin, where a toy's base stands. Its materials are its own, not the shelf's: a product page
# fades it in and out through its materials' alpha, which would fade the stand, the gold rims and
# the green plates with it.
table_lacquer = t.material('turntable lacquer', LACQUER, roughness=0.35)
table_gold = t.material('turntable gold', GOLD, roughness=0.3, metallic=0.8)
table_felt = t.material('turntable felt', GREEN_FELT, roughness=0.95)
turntable = t.pivot('turntable', (0, 0, 0))
t.cylinder('turntable foot', 0.8, 0.05, (0, 0, -0.155), table_lacquer, parent=turntable,
           round=0.012, vertices=40, segments=1)
t.cylinder('turntable drum', 0.74, 0.11, (0, 0, -0.075), table_gold, parent=turntable, round=0.01,
           vertices=40, segments=1)
t.cylinder('turntable felt', 0.72, 0.02, (0, 0, -0.01), table_felt, parent=turntable, round=0.004,
           vertices=40, segments=1)
t.torus('turntable rim', 0.73, 0.022, (0, 0, -0.012), table_gold, parent=turntable, segments=40,
        tube_segments=6)

# One mesh per material, so a phone draws the shelf in a few calls. The nodes the app moves stay:
# the star and the lights as they are, the tree and each present joined within themselves.
present_names = [f'present {i} {kind}' for i in range(SLOTS) for kind in ('big', 'small', 'under')]
lights = {'star', 'bulbs 0', 'bulbs 1', 'bulbs 2', 'bulbs 3'}
t.join_by_material(keep=lights, groups={'tree', 'turntable', *present_names})
# Then one mesh for each thing that moves as one, whatever its materials: the stand with its snow,
# plates and rims ('shelf'), the tree without the lights and star, which glow on their own, and
# each present. The turntable keeps its own materials, which a product page fades.
t.palette_join('shelf palette', groups=['tree', *present_names], keep={*lights, 'turntable'},
               rest='shelf')
t.export('shelf', toy=False, budget=60000)
