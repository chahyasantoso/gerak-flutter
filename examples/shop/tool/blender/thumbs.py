"""Small pictures of the toys, one for each colourway, for the shop's lists.

For each toy in lib/src/domain/catalogue.dart, it loads the toy's exported model,
assets/models/<toy>.glb, so the pictures match the models the app shows. Then it paints the meshes
named 'paint ...' in each of the toy's colourways in turn and renders assets/thumbs/<toy>-<i>.png,
colourway i in catalogue order: 256 x 256 on a clear background, the toy filling most of it, seen
from its front right and a little above in a soft key and fill light. Blender's 'Standard' view
keeps the paint the colour of its swatch.

Run it after a model or a colourway changes (tool/build_models.dart does not run it):

    blender --background --factory-startup --python tool/blender/thumbs.py
"""

import math
import os
import re
import sys

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import toybox as t  # noqa: E402

SHOP = os.path.normpath(os.path.join(t.HERE, '..', '..'))
CATALOGUE = os.path.join(SHOP, 'lib', 'src', 'domain', 'catalogue.dart')
THUMBS = os.path.join(SHOP, 'assets', 'thumbs')

SIZE = 256
FILL = 0.88  # how much of the picture the toy spans, across or up, whichever is more
TURN = 35  # degrees from the front toward the right that the camera looks from
RISE = 20  # degrees above the floor
LENS = 70  # mm, on a 36 mm sensor: a little perspective
KEY = 2.4  # the key light's strength; a face turned to it and to the sky shows about its paint
FILL_LIGHT = 0.7
SKY = 0.32


def colourways():
    """Each toy's id and its colourways' colours (0xRRGGBB), in catalogue order."""
    with open(CATALOGUE, encoding='utf-8') as source:
        dart = source.read()
    toys = []
    for match in re.finditer(r"id: '(\w+)'.*?colourways: \[(.*?)\]", dart, re.S):
        colours = [int(h, 16) for h in re.findall(r'0x([0-9A-Fa-f]{6})', match.group(2))]
        toys.append((match.group(1), colours))
    if not toys or any(not colours for _, colours in toys):
        raise SystemExit(f'thumbs: no toys or colourways found in {CATALOGUE}')
    return toys


def _sun(name, turn, rise, strength, angle):
    """A sun shining from [turn] degrees right of the front and [rise] up, softened by [angle]."""
    light = bpy.data.lights.new(name, 'SUN')
    light.energy = strength
    light.angle = math.radians(angle)
    obj = bpy.data.objects.new(name, light)
    bpy.context.scene.collection.objects.link(obj)
    a, r = math.radians(turn), math.radians(rise)
    towards = Vector((math.sin(a) * math.cos(r), -math.cos(a) * math.cos(r), math.sin(r)))
    obj.rotation_euler = (-towards).to_track_quat('-Z', 'Y').to_euler()
    return obj


def stage(size=SIZE):
    """Sets up the render: Eevee, [size] square on a clear background, the Standard view, a soft
    key light from the front right, a fill from the left and a dim grey sky. Returns the camera."""
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE'
    scene.eevee.taa_render_samples = 64
    scene.render.resolution_x = size
    scene.render.resolution_y = size
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    image = scene.render.image_settings
    image.file_format = 'PNG'
    image.color_mode = 'RGBA'
    image.color_depth = '8'
    image.compression = 100
    scene.display_settings.display_device = 'sRGB'
    scene.view_settings.view_transform = 'Standard'
    scene.view_settings.look = 'None'
    scene.view_settings.exposure = 0
    scene.view_settings.gamma = 1

    world = bpy.data.worlds.new('sky')
    world.use_nodes = True
    background = world.node_tree.nodes['Background']
    background.inputs['Color'].default_value = (1, 1, 1, 1)
    background.inputs['Strength'].default_value = SKY
    scene.world = world

    _sun('key', 50, 50, KEY, 30)
    _sun('fill', -65, 20, FILL_LIGHT, 45)

    camera = bpy.data.objects.new('camera', bpy.data.cameras.new('camera'))
    camera.data.lens = LENS
    camera.data.sensor_width = 36
    camera.data.sensor_fit = 'AUTO'
    camera.data.clip_start = 0.01
    camera.data.clip_end = 100
    scene.collection.objects.link(camera)
    scene.camera = camera
    return camera


def _points():
    """Every vertex of every visible mesh, in world space."""
    depsgraph = bpy.context.evaluated_depsgraph_get()
    chunks = []
    for obj in bpy.context.scene.objects:
        if obj.type != 'MESH' or not obj.visible_get():
            continue
        evaluated = obj.evaluated_get(depsgraph)
        mesh = evaluated.to_mesh()
        co = np.empty(len(mesh.vertices) * 3)
        mesh.vertices.foreach_get('co', co)
        world = np.array(evaluated.matrix_world)
        chunks.append(co.reshape(-1, 3) @ world[:3, :3].T + world[:3, 3])
        evaluated.to_mesh_clear()
    return np.concatenate(chunks)


def frame(camera, turn=TURN, rise=RISE, fill=FILL):
    """Points [camera] at the scene's meshes from [turn] degrees right of the front and [rise] up,
    and moves it, keeping its direction, until they are centred and span [fill] of the picture."""
    points = _points()
    a, r = math.radians(turn), math.radians(rise)
    back = np.array([math.sin(a) * math.cos(r), -math.cos(a) * math.cos(r), math.sin(r)])
    forward = -back
    right = np.cross(forward, (0, 0, 1))
    right /= np.linalg.norm(right)
    up = np.cross(right, forward)
    half = camera.data.sensor_width / (2 * camera.data.lens)  # the view's half width, 1 away
    centre = (points.min(0) + points.max(0)) / 2
    eye = centre + back * 4
    for _ in range(40):
        away = points - eye
        depth = away @ forward
        u = (away @ right) / depth / half
        v = (away @ up) / depth / half
        span = max(u.max() - u.min(), v.max() - v.min()) / 2
        reach = (centre - eye) @ forward
        eye = eye + (right * (u.max() + u.min()) / 2 + up * (v.max() + v.min()) / 2) * half * reach
        eye = eye + forward * reach * (1 - span / fill)
    camera.location = Vector(eye)
    camera.rotation_euler = Vector(forward).to_track_quat('-Z', 'Y').to_euler()
    return span


def paint_materials():
    """The materials of the meshes named 'paint ...', the ones a colourway paints."""
    found = []
    for obj in bpy.context.scene.objects:
        if obj.type == 'MESH' and obj.name.startswith('paint'):
            for slot in obj.material_slots:
                if slot.material is not None and slot.material not in found:
                    found.append(slot.material)
    return found


def paint(materials, rgb):
    """Gives [materials] the colour [rgb] (0xRRGGBB), as the app's ToyModel.paintWith does."""
    for mat in materials:
        bsdf = next(n for n in mat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
        base = bsdf.inputs['Base Color']
        if base.is_linked:
            raise SystemExit(f'thumbs: {mat.name} takes its colour from a texture')
        base.default_value = t.colour(rgb)


def render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def load(model_id):
    """Starts from an empty scene with the exported model [model_id] in it."""
    t.reset()
    bpy.ops.import_scene.gltf(filepath=os.path.join(t.MODELS, model_id + '.glb'))


def main():
    os.makedirs(THUMBS, exist_ok=True)
    for toy, colours in colourways():
        load(toy)
        materials = paint_materials()
        if not materials:
            raise SystemExit(f'thumbs: {toy} has no paint meshes')
        camera = stage()
        span = frame(camera)
        for i, rgb in enumerate(colours):
            paint(materials, rgb)
            out = os.path.join(THUMBS, f'{toy}-{i}.png')
            render(out)
            print(f'thumbs: wrote {out} (spans {span:.2f})')


if __name__ == '__main__':
    main()
