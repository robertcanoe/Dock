"""Estudio de producto en Blender: geometría paramétrica, materiales, luces y cámara. 1 unidad = 1 cm.
X a la derecha, Z arriba y la cámara mira desde -Y."""

import bpy, bmesh, math, os, sys
from mathutils import Vector, Matrix, Euler

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "build")


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def outline(w, h, r, n=2.5, seg=22):
    """Rectángulo de esquinas continuas (superelipse), en sentido antihorario visto desde -Y."""
    pts = []
    for cx, cz, a0 in (
        (w / 2 - r, h / 2 - r, 0),
        (-w / 2 + r, h / 2 - r, 90),
        (-w / 2 + r, -h / 2 + r, 180),
        (w / 2 - r, -h / 2 + r, 270),
    ):
        for i in range(seg + 1):
            a = math.radians(a0 + 90 * i / seg)
            c, s = math.cos(a), math.sin(a)
            pts.append((cx + r * math.copysign(abs(c) ** (2 / n), c), cz + r * math.copysign(abs(s) ** (2 / n), s)))
    return pts


def circle(r, seg=128):
    return [(r * math.cos(2 * math.pi * i / seg), r * math.sin(2 * math.pi * i / seg)) for i in range(seg)]


def finish(obj, mat, angle=32, weighted=True):
    obj.data.materials.append(mat)
    obj.data.shade_smooth()
    obj.data.set_sharp_from_angle(angle=math.radians(angle))
    if weighted:
        m = obj.modifiers.new("wn", "WEIGHTED_NORMAL")
        m.keep_sharp = True
        m.weight = 100
    return obj


def slab(pts, y0, y1, mat, bevel=0.0, seg=6, back_bevel=None, name="slab"):
    """Extrusión del contorno entre y0 (cara a cámara) y y1, con los cantos redondeados."""
    bm = bmesh.new()
    f = [bm.verts.new((x, y0, z)) for x, z in pts]
    b = [bm.verts.new((x, y1, z)) for x, z in pts]
    n = len(pts)
    bm.faces.new(f[::-1])
    bm.faces.new(b)
    for i in range(n):
        bm.faces.new((f[i], f[(i + 1) % n], b[(i + 1) % n], b[i]))
    bm.normal_update()
    for off, ring in ((bevel, f), (bevel if back_bevel is None else back_bevel, b)):
        if off > 0:
            s = set(ring)
            edges = [e for e in bm.edges if e.verts[0] in s and e.verts[1] in s]
            bmesh.ops.bevel(bm, geom=edges, offset=off, segments=seg, profile=0.5, affect="EDGES", clamp_overlap=True)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    return finish(o, mat)


def panel(pts, y, mat, name="panel", flip=False):
    """Cara plana con la textura ajustada a su caja: sirve de pantalla."""
    me = bpy.data.meshes.new(name)
    me.from_pydata([(x, y, z) for x, z in pts], [], [list(range(len(pts)))[:: 1 if flip else -1]])
    xs = [p[0] for p in pts]
    zs = [p[1] for p in pts]
    x0, x1, z0, z1 = min(xs), max(xs), min(zs), max(zs)
    uv = me.uv_layers.new(name="UV")
    for l in me.loops:
        x, z = pts[l.vertex_index]
        uv.data[l.index].uv = ((x - x0) / (x1 - x0), (z - z0) / (z1 - z0))
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    me.materials.append(mat)
    return o


def lathe(profile, mat, seg=160, axis="Y", name="lathe", angle=32):
    """Superficie de revolución de un perfil [(radio, y)…]."""
    v, f = [], []
    k = len(profile)
    for i in range(seg):
        a = 2 * math.pi * i / seg
        for r, y in profile:
            v.append((r * math.cos(a), y, r * math.sin(a)))
    for i in range(seg):
        for j in range(k - 1):
            a, b = i * k + j, ((i + 1) % seg) * k + j
            f.append((a, a + 1, b + 1, b))
    me = bpy.data.meshes.new(name)
    me.from_pydata(v, [], f)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    if axis == "X":
        o.rotation_euler = (0, 0, math.radians(90))
    return finish(o, mat, angle, weighted=False)


def lettering(text, width, mat, font="michroma"):
    """Texto tumbado y centrado, con una de las fuentes que descarga render.sh."""
    from fontTools.ttLib import TTFont

    path = f"{ROOT}/{font}.ttf"
    if not os.path.exists(path):
        source = TTFont(f"{ROOT}/{font}.woff2")  # Blender no lee WOFF2
        source.flavor = None
        source.save(path)
    c = bpy.data.curves.new(text, "FONT")
    c.body, c.font, c.align_x, c.align_y = text, bpy.data.fonts.load(path), "CENTER", "CENTER"
    c.materials.append(mat)
    o = bpy.data.objects.new(text, c)
    bpy.context.collection.objects.link(o)
    bpy.context.view_layer.update()
    o.scale = (width / o.dimensions.x,) * 3
    return o


# --- Materiales
def srgb(h):
    c = [int(h[i : i + 2], 16) / 255 for i in (1, 3, 5)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c) + (1,)


def material(
    name,
    color="#808080",
    metallic=0.0,
    rough=0.5,
    spec=0.5,
    coat=0.0,
    coat_rough=0.03,
    sheen=0.0,
    aniso=0.0,
    emit=None,
    strength=1.0,
):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"].inputs
    b["Base Color"].default_value = srgb(color)
    b["Metallic"].default_value = metallic
    b["Roughness"].default_value = rough
    b["Specular IOR Level"].default_value = spec
    b["Coat Weight"].default_value = coat
    b["Coat Roughness"].default_value = coat_rough
    b["Sheen Weight"].default_value = sheen
    b["Sheen Roughness"].default_value = 0.35
    b["Anisotropic"].default_value = aniso
    if emit:
        b["Emission Color"].default_value = srgb(emit)
        b["Emission Strength"].default_value = strength
    return m


def screen(image, strength=1.0, rough=0.045, spec=0.5):
    m = material("screen " + image, "#000000", rough=rough, spec=spec)
    t = m.node_tree
    n = t.nodes.new("ShaderNodeTexImage")
    n.image = bpy.data.images.load(f"{ROOT}/tex/{image}.png")
    n.interpolation = "Cubic"
    b = t.nodes["Principled BSDF"]
    t.links.new(n.outputs["Color"], b.inputs["Emission Color"])
    b.inputs["Emission Strength"].default_value = strength
    return m


def grain(mat, scale=900, strength=0.06, dist=0.002):
    """Micro-relieve para metales y plásticos mates."""
    t = mat.node_tree
    n = t.nodes.new("ShaderNodeTexNoise")
    n.inputs["Scale"].default_value = scale
    n.inputs["Detail"].default_value = 2
    c = t.nodes.new("ShaderNodeTexCoord")
    t.links.new(c.outputs["Object"], n.inputs["Vector"])
    b = t.nodes.new("ShaderNodeBump")
    b.inputs["Strength"].default_value = strength
    b.inputs["Distance"].default_value = dist
    t.links.new(n.outputs[0], b.inputs["Height"])
    t.links.new(b.outputs["Normal"], t.nodes["Principled BSDF"].inputs["Normal"])
    return mat


def group(objs, loc=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
    e = bpy.data.objects.new("grupo", None)
    bpy.context.collection.objects.link(e)
    for o in objs:
        if o.parent is None:
            o.parent = e
    e.location = loc
    e.rotation_euler = [math.radians(a) for a in rot]
    e.scale = (scale,) * 3
    return e


# --- Luz, cámara y render
def area(loc, size, power, target=(0, 0, 0), color=(1, 1, 1), size_y=None):
    d = bpy.data.lights.new("luz", "AREA")
    d.energy = power
    d.color = color
    d.size = size
    if size_y:
        d.shape = "RECTANGLE"
        d.size_y = size_y
    o = bpy.data.objects.new("luz", d)
    bpy.context.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    return o


def world(bottom=0.10, mid=0.42, top=1.05, strength=1.0):
    w = bpy.data.worlds.new("estudio")
    bpy.context.scene.world = w
    w.use_nodes = True
    t = w.node_tree
    c = t.nodes.new("ShaderNodeTexCoord")
    s = t.nodes.new("ShaderNodeSeparateXYZ")
    r = t.nodes.new("ShaderNodeValToRGB")
    m = t.nodes.new("ShaderNodeMapRange")
    m.inputs["From Min"].default_value = -1
    e = r.color_ramp.elements
    e[0].color = (bottom,) * 3 + (1,)
    e[1].color = (top,) * 3 + (1,)
    k = r.color_ramp.elements.new(0.5)
    k.color = (mid,) * 3 + (1,)
    t.links.new(c.outputs["Generated"], s.inputs[0])
    t.links.new(s.outputs["Z"], m.inputs["Value"])
    t.links.new(m.outputs[0], r.inputs[0])
    t.links.new(r.outputs[0], t.nodes["Background"].inputs[0])
    t.nodes["Background"].inputs[1].default_value = strength


def shoot(
    out, width_cm, height_cm, px_h=900, samples=160, center=(0, 0, 0), yaw=0.0, pitch=0.0, lens=180, exposure=0.0
):
    """Encuadra `width_cm` x `height_cm` alrededor del centro y guarda un PNG con fondo transparente."""
    s = bpy.context.scene
    cam = bpy.data.cameras.new("cam")
    o = bpy.data.objects.new("cam", cam)
    bpy.context.collection.objects.link(o)
    s.camera = o
    cam.lens = lens
    cam.sensor_fit = "VERTICAL"
    cam.sensor_height = 24
    cam.clip_end = 5000
    d = height_cm / 2 / math.tan(math.atan(12 / lens))
    y, p = math.radians(yaw), math.radians(pitch)
    v = Vector((math.sin(y) * math.cos(p), -math.cos(y) * math.cos(p), math.sin(p))) * d
    c = Vector(center)
    o.location = c + v
    o.rotation_euler = (-v).to_track_quat("-Z", "Y").to_euler()
    r = s.render
    r.engine = "CYCLES"
    r.film_transparent = True
    r.resolution_y = px_h
    r.resolution_x = round(px_h * width_cm / height_cm)
    r.resolution_percentage = 100
    r.image_settings.file_format = "PNG"
    r.image_settings.color_mode = "RGBA"
    r.filepath = out
    s.view_settings.view_transform = "Standard"
    s.view_settings.look = "None"
    s.view_settings.exposure = exposure
    c = s.cycles
    c.samples = samples
    c.use_adaptive_sampling = True
    c.adaptive_threshold = 0.02
    c.use_denoising = True
    c.max_bounces = 6
    c.caustics_reflective = False
    c.caustics_refractive = False
    try:
        c.denoiser = "OPENIMAGEDENOISE"
    except Exception as e:
        print("sin OIDN", e)
    s.render.threads_mode = "AUTO"
    bpy.ops.render.render(write_still=True)
