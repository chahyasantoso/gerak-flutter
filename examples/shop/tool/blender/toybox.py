"""Shared helpers for the toy shop's Blender scripts.

Each toy has a script here (`top.py`, ...) that builds the toy from nothing and exports it to
`assets/models/<toy>.glb`. Run them all with `dart run tool/build_models.dart`, or one with
`blender --background --factory-startup --python tool/blender/top.py`.

The rules every toy follows, so the app can use it (see lib/src/models/toy_model.dart):

- Units are scene units (1 Blender unit = 1). Z is up. The toy stands on Z = 0, centred on X = 0,
  Y = 0, its front faces -Y (Blender's front view) and its right side is +X. It fits in a box 1.4
  wide, deep and tall. The glTF export turns this into the shop's y-up, front-at--z space.
- Parts the app moves are objects named exactly as the toy's Dart spec lists them. A part's origin is
  its pivot. Empties make good parts: put the meshes under them.
- A mesh whose name starts with "paint" takes the toy's colourway. It has one material.
- An empty named "hotspot <Label>" marks a label's spot. Its parent must be a part.
- No textures: flat colours, a few materials, smooth shading, rounded edges.
"""

import math
import os

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
MODELS = os.path.normpath(os.path.join(HERE, '..', '..', 'assets', 'models'))

#: The most triangles a toy may have, so the shelf of five stays light on a phone.
TRIANGLE_BUDGET = 20000

#: The box a toy must fit in, either side of its centre, and its height.
HALF_WIDTH = 0.7
HEIGHT = 1.4


def reset():
    """Starts from an empty scene."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _materials.clear()


def _linear(channel):
    c = channel / 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def colour(hex_rgb):
    """0xRRGGBB, an sRGB colour as a swatch shows it, as Blender's linear (r, g, b, 1), the way the
    glTF's base colour and the app's own materials take it."""
    return (
        _linear((hex_rgb >> 16) & 0xFF),
        _linear((hex_rgb >> 8) & 0xFF),
        _linear(hex_rgb & 0xFF),
        1.0,
    )


_materials = {}


def material(name, hex_rgb, roughness=0.5, metallic=0.0, glow=0.0):
    """The material called [name], made on first use. [glow] above 0 makes it shine in its own
    colour, that strong."""
    known = _materials.get(name)
    if known is not None:
        return known
    made = bpy.data.materials.new(name)
    try:
        made.use_nodes = True
    except AttributeError:
        pass
    bsdf = made.node_tree.nodes.get('Principled BSDF')
    bsdf.inputs['Base Color'].default_value = colour(hex_rgb)
    bsdf.inputs['Roughness'].default_value = roughness
    bsdf.inputs['Metallic'].default_value = metallic
    if glow > 0:
        bsdf.inputs['Emission Color'].default_value = colour(hex_rgb)
        bsdf.inputs['Emission Strength'].default_value = glow
    # What palette_join writes into a material's pixel.
    made['rgb'] = hex_rgb
    made['roughness'] = roughness
    made['metallic'] = metallic
    made['glow'] = glow
    _materials[name] = made
    return made


def _active(obj):
    for other in bpy.context.selected_objects:
        other.select_set(False)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)


def _attach(obj, parent):
    """Parents [obj] to [parent], keeping where it is in the world."""
    if parent is None:
        return obj
    bpy.context.view_layer.update()
    world = obj.matrix_world.copy()
    obj.parent = parent
    obj.matrix_world = world
    return obj


def _smooth(obj, angle=40):
    _active(obj)
    try:
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(angle))
    except (AttributeError, RuntimeError):
        bpy.ops.object.shade_smooth()


def _finish(obj, name, mat, parent, bevel=0.0, segments=3, angle=40):
    obj.name = name
    obj.data.name = name
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    if bevel > 0:
        mod = obj.modifiers.new('Bevel', 'BEVEL')
        mod.width = bevel
        mod.segments = segments
        mod.limit_method = 'ANGLE'
        mod.angle_limit = math.radians(30)
        mod.harden_normals = False
    _smooth(obj, angle)
    if bevel > 0:
        weighted = obj.modifiers.new('Weighted', 'WEIGHTED_NORMAL')
        weighted.keep_sharp = True
    return _attach(obj, parent)


def pivot(name, location=(0, 0, 0), parent=None, rotation=(0, 0, 0)):
    """An empty: a part's pivot, or a group to hang meshes on. [rotation] is in degrees (XYZ)."""
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_size = 0.05
    bpy.context.scene.collection.objects.link(obj)
    obj.location = location
    obj.rotation_euler = [math.radians(a) for a in rotation]
    return _attach(obj, parent)


def hotspot(label, location, parent):
    """Marks the spot a label points at, on part [parent]."""
    return pivot('hotspot ' + label, location, parent)


def box(name, size, location, mat, parent=None, round=0.03, rotation=(0, 0, 0), segments=3):
    """A box of [size] (x, y, z) centred on [location], its edges rounded by [round]."""
    bpy.ops.mesh.primitive_cube_add(size=1, location=location)
    obj = bpy.context.active_object
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.rotation_euler = [math.radians(a) for a in rotation]
    return _finish(obj, name, mat, parent, bevel=round, segments=segments)


def cylinder(name, radius, depth, location, mat, parent=None, rotation=(0, 0, 0), round=0.015,
             top_radius=None, vertices=40, segments=2):
    """A cylinder (a cone when [top_radius] differs) along Z, turned by [rotation] in degrees."""
    if top_radius is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth,
                                            location=location)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=vertices, radius1=radius, radius2=top_radius,
                                        depth=depth, location=location)
    obj = bpy.context.active_object
    obj.rotation_euler = [math.radians(a) for a in rotation]
    return _finish(obj, name, mat, parent, bevel=round, segments=segments)


def sphere(name, radius, location, mat, parent=None, scale=(1, 1, 1), segments=32, rings=16):
    """A smooth ball, squashed or stretched by [scale]."""
    bpy.ops.mesh.primitive_uv_sphere_add(radius=radius, location=location, segments=segments,
                                         ring_count=rings)
    obj = bpy.context.active_object
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return _finish(obj, name, mat, parent, angle=180)


def torus(name, radius, tube, location, mat, parent=None, rotation=(0, 0, 0), segments=40,
          tube_segments=16):
    """A ring of [radius] round Z, its tube [tube] thick (radius), turned by [rotation]."""
    bpy.ops.mesh.primitive_torus_add(major_radius=radius, minor_radius=tube,
                                     major_segments=segments, minor_segments=tube_segments,
                                     location=location)
    obj = bpy.context.active_object
    obj.rotation_euler = [math.radians(a) for a in rotation]
    return _finish(obj, name, mat, parent, angle=180)


def lathe(name, profile, mat, parent=None, location=(0, 0, 0), steps=48, angle=50):
    """A body of revolution about Z through [location]: [profile] is (radius, height) points from
    bottom to top. A radius of 0 closes the shape on the axis."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    verts = [bm.verts.new((r, 0, z)) for r, z in profile]
    edges = [bm.edges.new((a, b)) for a, b in zip(verts, verts[1:])]
    bmesh.ops.spin(bm, geom=verts + edges, axis=(0, 0, 1), cent=(0, 0, 0), steps=steps,
                   angle=math.tau, use_duplicate=False)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = location
    return _finish(obj, name, mat, parent, angle=angle)


def join(objects, name):
    """Joins meshes that share a material into one object named [name], for fewer draw calls."""
    _active(objects[0])
    for obj in objects[1:]:
        obj.select_set(True)
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = name
    joined.data.name = name
    return joined


def _apply_modifiers(obj):
    _active(obj)
    for mod in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)


def merge_part_meshes(parts):
    """Joins direct child meshes sharing (is_paint, material) under each part in [parts],
    keeping part pivots, hotspots, and single-material paint prefixes intact."""
    for part in parts:
        groups = {}
        for child in list(part.children):
            if child.type != 'MESH' or len(child.data.materials) != 1:
                continue
            key = (child.name.startswith('paint'), child.data.materials[0].name)
            groups.setdefault(key, []).append(child)
        for (is_paint, mat_name), objs in groups.items():
            if len(objs) < 2:
                continue
            bpy.ops.object.select_all(action='DESELECT')
            for obj in objs:
                obj.select_set(True)
            bpy.context.view_layer.objects.active = objs[0]
            bpy.ops.object.convert(target='MESH')
            bpy.ops.object.join()
            merged = bpy.context.view_layer.objects.active
            name = f'paint {part.name}' if is_paint else f'{part.name} {mat_name}'
            merged.name = name
            merged.data.name = name


def join_by_material(keep=(), groups=()):
    """Joins the meshes that share their one material into one object per material, for fewer
    draw calls. Objects named in [keep], and everything under them, stay as they are, as do meshes
    with several materials. Meshes under an empty named in [groups] (the nearest one above them)
    are joined among themselves, into '<group> <material>' under that empty (just '<material>'
    when the material's name already starts with the group's), so the group still moves as one;
    the rest are joined into an object named after the material. Empties left with
    nothing under them go."""
    def kept(obj):
        while obj is not None:
            if obj.name in keep:
                return True
            obj = obj.parent
        return False

    def group_of(obj):
        above = obj.parent
        while above is not None:
            if above.name in groups:
                return above
            above = above.parent
        return None

    buckets = {}
    for obj in list(bpy.context.scene.objects):
        if obj.type != 'MESH' or kept(obj) or len(obj.data.materials) != 1:
            continue
        group = group_of(obj)
        key = (group.name if group else None, obj.data.materials[0].name)
        buckets.setdefault(key, []).append(obj)
    for (group_name, mat_name), objects in buckets.items():
        if len(objects) < 2:
            continue
        for obj in objects:
            _apply_modifiers(obj)
        if not group_name or mat_name.startswith(group_name + ' '):
            name = mat_name
        else:
            name = f'{group_name} {mat_name}'
        joined = join(objects, name)
        if group_name:
            world = joined.matrix_world.copy()
            joined.parent = bpy.data.objects[group_name]
            joined.matrix_world = world
    for obj in list(bpy.context.scene.objects):
        if obj.type == 'EMPTY' and not obj.children and not kept(obj) \
                and obj.name not in groups and not obj.name.startswith('hotspot '):
            bpy.data.objects.remove(obj)

#: The UV map a palette's pixels are read through.
PALETTE_UV = 'UVMap'


def _palette_material(name, mats):
    """A material named [name] whose colour, roughness and metalness come from a palette: a row of
    pixels, one per material in [mats] in that order, in two images, the colour, and the surface
    with roughness in green and metalness in blue, as glTF reads them."""
    count = len(mats)
    colours = bpy.data.images.new(f'{name} colour', count, 1, alpha=False)
    colours.colorspace_settings.name = 'sRGB'
    surface = bpy.data.images.new(f'{name} surface', count, 1, alpha=False)
    surface.colorspace_settings.name = 'Non-Color'
    colour_pixels, surface_pixels = [], []
    for mat in mats:
        rgb = int(mat['rgb'])
        # A byte image takes these as they are: the swatch's sRGB, as a glTF colour texture holds it.
        colour_pixels += [((rgb >> 16) & 0xFF) / 255, ((rgb >> 8) & 0xFF) / 255,
                          (rgb & 0xFF) / 255, 1.0]
        surface_pixels += [0.0, float(mat['roughness']), float(mat['metallic']), 1.0]
    colours.pixels = colour_pixels
    surface.pixels = surface_pixels
    colours.pack()
    surface.pack()

    made = bpy.data.materials.new(name)
    try:
        made.use_nodes = True
    except AttributeError:
        pass
    nodes = made.node_tree.nodes
    links = made.node_tree.links
    bsdf = nodes.get('Principled BSDF')
    colour_node = nodes.new('ShaderNodeTexImage')
    colour_node.image = colours
    colour_node.interpolation = 'Closest'
    surface_node = nodes.new('ShaderNodeTexImage')
    surface_node.image = surface
    surface_node.interpolation = 'Closest'
    split = nodes.new('ShaderNodeSeparateColor')
    links.new(colour_node.outputs['Color'], bsdf.inputs['Base Color'])
    links.new(surface_node.outputs['Color'], split.inputs['Color'])
    links.new(split.outputs['Green'], bsdf.inputs['Roughness'])
    links.new(split.outputs['Blue'], bsdf.inputs['Metallic'])
    return made


def _point_uvs_at(obj, u):
    """Gives every corner of [obj]'s faces the one UV (u, 0.5), its pixel's middle."""
    mesh = obj.data
    while mesh.uv_layers:
        mesh.uv_layers.remove(mesh.uv_layers[0])
    layer = mesh.uv_layers.new(name=PALETTE_UV)
    layer.data.foreach_set('uv', [u, 0.5] * len(layer.data))


def palette_join(name, groups=(), keep=(), rest=None, skip_paint=True):
    """Gives meshes of different plain materials one material and joins them, for fewer draw calls,
    with no change to how they look: each material becomes a pixel of a palette, a small texture
    of their colours, roughness and metalness, and every mesh reads its own pixel through its
    UVs.

    Meshes under an empty named in [groups] (the nearest one above them) are joined among
    themselves into '<group> <name>' under that empty, so the group still moves as one. The rest
    are joined into one mesh named [rest], or left as they are when [rest] is None. Left out are
    objects named in [keep] and everything under them, meshes with several materials, materials
    that glow (the app changes their glow) or that `material` did not make, and with [skip_paint]
    meshes named 'paint ...', whose material the app recolours. One palette, a material named
    [name], serves every joined mesh."""
    def kept(obj):
        while obj is not None:
            if obj.name in keep:
                return True
            obj = obj.parent
        return False

    def group_of(obj):
        above = obj.parent
        while above is not None:
            if above.name in groups:
                return above.name
            above = above.parent
        return None

    buckets = {}
    for obj in list(bpy.context.scene.objects):
        if obj.type != 'MESH' or kept(obj) or len(obj.data.materials) != 1:
            continue
        mat = obj.data.materials[0]
        if mat is None or 'rgb' not in mat or float(mat.get('glow', 0)) > 0:
            continue
        if skip_paint and obj.name.startswith('paint'):
            continue
        group = group_of(obj)
        if group is None and rest is None:
            continue
        buckets.setdefault(group, []).append(obj)
    # A group of a single mesh takes the palette too: the app draws pieces that stand still as one,
    # but only those that share a material.
    if sum(len(objs) for objs in buckets.values()) < 2:
        return []
    mats = sorted({obj.data.materials[0] for objs in buckets.values() for obj in objs},
                  key=lambda m: m.name)
    palette = _palette_material(name, mats)
    joined = []
    for group, objs in buckets.items():
        for obj in objs:
            _apply_modifiers(obj)
            _point_uvs_at(obj, (mats.index(obj.data.materials[0]) + 0.5) / len(mats))
            obj.data.materials.clear()
            obj.data.materials.append(palette)
        mesh = join(objs, f'{group} {name}' if group else rest)
        world = mesh.matrix_world.copy()
        mesh.parent = bpy.data.objects[group] if group else None
        mesh.matrix_world = world
        joined.append(mesh)
    return joined


def split_by_height(obj, bands, mats, names):
    """Splits a mesh by face height (world Z) into one object per material: faces whose centre
    lies below bands[0] take mats[0], and so on, with mats[-1] above the last height. A material
    may come back for several bands. [names] maps each material's name to its object's name."""
    unique = []
    for mat in mats:
        if mat not in unique:
            unique.append(mat)
    obj.data.materials.clear()
    for mat in unique:
        obj.data.materials.append(mat)
    world = obj.matrix_world
    for face in obj.data.polygons:
        z = (world @ face.center).z
        band = min(sum(1 for limit in bands if z > limit), len(mats) - 1)
        face.material_index = unique.index(mats[band])
    _active(obj)
    bpy.ops.mesh.separate(type='MATERIAL')
    pieces = list(bpy.context.selected_objects)
    for piece in pieces:
        slots = {p.material_index for p in piece.data.polygons}
        keep = piece.data.materials[slots.pop()]
        piece.data.materials.clear()
        piece.data.materials.append(keep)
        piece.name = names[keep.name]
        piece.data.name = names[keep.name]
    return pieces


def _report():
    depsgraph = bpy.context.evaluated_depsgraph_get()
    total = 0
    low = Vector((1e9, 1e9, 1e9))
    high = Vector((-1e9, -1e9, -1e9))
    rows = []
    for obj in bpy.context.scene.objects:
        if obj.type != 'MESH':
            continue
        evaluated = obj.evaluated_get(depsgraph)
        mesh = evaluated.to_mesh()
        mesh.calc_loop_triangles()
        tris = len(mesh.loop_triangles)
        for v in mesh.vertices:
            p = evaluated.matrix_world @ v.co
            low = Vector(map(min, low, p))
            high = Vector(map(max, high, p))
        evaluated.to_mesh_clear()
        total += tris
        rows.append((tris, obj.name))
    return total, low, high, sorted(rows, reverse=True)


def export(toy_id, toy=True, budget=TRIANGLE_BUDGET):
    """Checks the model against the shop's rules and writes assets/models/<toy_id>.glb. A model
    that is not a toy ([toy] false), such as the shelf, skips the rules about a toy's box."""
    total, low, high, rows = _report()
    materials = len({m.name for o in bpy.context.scene.objects if o.type == 'MESH'
                     for m in o.data.materials})
    print(f'{toy_id}: {total} triangles, {materials} materials, {len(rows)} meshes')
    for tris, name in rows[:8]:
        print(f'  {tris:6d}  {name}')
    print(f'  bounds x {low.x:.3f}..{high.x:.3f}  y {low.y:.3f}..{high.y:.3f}  '
          f'z {low.z:.3f}..{high.z:.3f}')
    problems = []
    if total > budget:
        problems.append(f'{total} triangles, over the budget of {budget}')
    if not toy:
        pass
    elif low.z < -0.002:
        problems.append(f'pokes {-low.z:.3f} below the floor')
    if toy and abs(low.z) > 0.02:
        problems.append(f'floats {low.z:.3f} above the floor')
    for axis, lo, hi in (('x', low.x, high.x), ('y', low.y, high.y)):
        if toy and (lo < -HALF_WIDTH - 0.002 or hi > HALF_WIDTH + 0.002):
            problems.append(f'{axis} spans {lo:.3f}..{hi:.3f}, outside +-{HALF_WIDTH}')
    if toy and high.z > HEIGHT + 0.002:
        problems.append(f'{high.z:.3f} tall, over {HEIGHT}')
    for obj in bpy.context.scene.objects:
        if obj.name.startswith('paint') and obj.type == 'MESH' and len(obj.data.materials) != 1:
            problems.append(f'{obj.name} takes the paint but has {len(obj.data.materials)} materials')
        if obj.name.startswith('hotspot ') and obj.parent is None:
            problems.append(f'{obj.name} has no part above it')
    if problems:
        raise SystemExit(f'{toy_id}: ' + '; '.join(problems))
    # Only meshes that read a palette keep their UVs; the rest export without, as before.
    texcoords = False
    for obj in bpy.context.scene.objects:
        if obj.type != 'MESH':
            continue
        if any(m is not None and m.node_tree is not None
               and any(n.type == 'TEX_IMAGE' for n in m.node_tree.nodes)
               for m in obj.data.materials):
            texcoords = True
        elif obj.data.uv_layers:
            # A modifier left on would make its UVs again as the export applies it.
            _apply_modifiers(obj)
            while obj.data.uv_layers:
                obj.data.uv_layers.remove(obj.data.uv_layers[0])
    os.makedirs(MODELS, exist_ok=True)
    out = os.path.join(MODELS, toy_id + '.glb')
    bpy.ops.export_scene.gltf(
        filepath=out,
        export_format='GLB',
        export_apply=True,
        export_yup=True,
        export_texcoords=texcoords,
        export_normals=True,
        export_cameras=False,
        export_lights=False,
    )
    print(f'{toy_id}: wrote {out} ({os.path.getsize(out) // 1024} KB)')
