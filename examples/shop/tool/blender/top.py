"""The Whirl Top: a lacquered beech spinning top with a twist handle.

Parts: 'body' (everything that spins; its origin is the point of the tip, on the floor), 'tip'
and 'stem' under it.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import toybox as t  # noqa: E402

CORAL = 0xF27B5B  # the first colourway; the app repaints 'paint' meshes per colourway
OFF_WHITE = 0xF5F2EC
STEEL = 0x9AA3AD
BEECH = 0xC8A27A

STEM_Z = 0.62  # where the stem leaves the crown
HEIGHT = 0.98  # the top of the knob

t.reset()
paint = t.material('paint', CORAL, roughness=0.28)
white = t.material('lacquer', OFF_WHITE, roughness=0.32)
steel = t.material('steel', STEEL, roughness=0.3, metallic=0.7)
beech = t.material('beech', BEECH, roughness=0.55)

body = t.pivot('body')

# The tip: a steel ball on the floor and a cone up into the body.
tip = t.pivot('tip', parent=body)
t.sphere('tip point', 0.032, (0, 0, 0.032), steel, tip, segments=20, rings=10)
t.cylinder('tip cone', 0.03, 0.11, (0, 0, 0.085), steel, tip, top_radius=0.075, round=0.006,
           vertices=24, segments=1)

# The body: one turned shape, a bulb that swells to a rounded rim, then a low crown.
profile = [
    (0.07, 0.11), (0.12, 0.14), (0.19, 0.19), (0.26, 0.25), (0.32, 0.31), (0.365, 0.37),
    (0.395, 0.43), (0.41, 0.475), (0.415, 0.5), (0.41, 0.525), (0.39, 0.55), (0.35, 0.575),
    (0.29, 0.597), (0.21, 0.612), (0.12, 0.62), (0.0, 0.623),
]
shell = t.lathe('shell', profile, paint, body, steps=44)
# Painted and lacquered bands, so the spin shows: white, coral, white, coral rim and crown.
t.split_by_height(
    shell,
    bands=[0.2, 0.3, 0.4],
    mats=[white, paint, white, paint],
    names={'lacquer': 'bands', 'paint': 'paint shell'},
)
t.torus('rim', 0.405, 0.022, (0, 0, 0.5), white, body, segments=44, tube_segments=8)

# Dots round the crown.
import math  # noqa: E402
for i in range(8):
    a = math.radians(i * 45 + 22.5)
    t.sphere(f'dot {i}', 0.04, (0.27 * math.sin(a), -0.27 * math.cos(a), 0.6), white, body,
             scale=(1, 1, 0.45), segments=10, rings=6)

# The handle: a beech stem with a painted collar and knob; its origin is where it leaves the crown.
stem = t.pivot('stem', (0, 0, STEM_Z), body)
t.cylinder('stem rod', 0.05, 0.3, (0, 0, STEM_Z + 0.14), beech, stem, top_radius=0.044,
           round=0.008, vertices=24, segments=1)
t.torus('paint collar', 0.058, 0.022, (0, 0, STEM_Z + 0.015), paint, stem, segments=20,
        tube_segments=6)
t.sphere('paint knob', 0.085, (0, 0, HEIGHT - 0.085), paint, stem, segments=20, rings=10)

t.hotspot('Twist handle', (0, -0.05, STEM_Z + 0.16), stem)
t.hotspot('Painted beech', (0, -0.41, 0.47), body)
t.hotspot('Steel tip', (0, -0.06, 0.08), tip)

t.merge_part_meshes([body, tip, stem])
# The parts the app moves (lib/src/models/top.dart): each one's meshes but its paint in one.
t.palette_join('top palette', groups=['body', 'tip', 'stem'])
t.export('top')
