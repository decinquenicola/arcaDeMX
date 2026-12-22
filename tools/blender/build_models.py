"""Crea tutti i modelli di arcaDeMX.

Uso:  blender --background --factory-startup --python tools/blender/build_models.py

Convenzione (coordinate Blender, Z in alto; il glTF le converte in Y in alto):
  - origine sul punto di aggancio, il corpo si sviluppa verso +Z
  - Yoke ruota attorno a Z (pan), Head attorno a X (tilt)
  - a riposo il fascio esce verso +Z dal centro dei nodi Lens*
"""
import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MODELS = os.path.join(ROOT, "assets", "models")
GOBOS = os.path.join(ROOT, "assets", "gobos")
os.makedirs(MODELS, exist_ok=True)
os.makedirs(GOBOS, exist_ok=True)

MATS = {
    # nome: (colore, metallico, rugosita')
    "Body": ((0.030, 0.032, 0.038), 0.1, 0.48),
    "Dark": ((0.012, 0.012, 0.014), 0.0, 0.75),
    "Metal": ((0.42, 0.43, 0.46), 0.9, 0.36),
    "Accent": ((0.02, 0.32, 0.42), 0.2, 0.4),
    "Lens": ((0.10, 0.11, 0.13), 0.0, 0.06),
    "Screen": ((0.02, 0.05, 0.07), 0.0, 0.2),
    "Wood": ((0.085, 0.055, 0.035), 0.0, 0.6),
    "Key": ((0.16, 0.17, 0.20), 0.0, 0.5),
}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for name, (rgb, metal, rough) in MATS.items():
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*rgb, 1)
        b.inputs["Metallic"].default_value = metal
        b.inputs["Roughness"].default_value = rough


class Part:
    """Accumula primitive in un'unica mesh con piu' materiali."""

    def __init__(self, name, parent=None, loc=(0, 0, 0)):
        self.name, self.parent, self.loc = name, parent, loc
        self.bm = bmesh.new()
        self.slots = []

    def _slot(self, mat):
        if mat not in self.slots:
            self.slots.append(mat)
        return self.slots.index(mat)

    def _merge(self, tmp, mat, loc, rot):
        m = Matrix.Translation(Vector(loc))
        if rot:
            m = m @ Matrix.Rotation(math.radians(rot[2]), 4, "Z") @ Matrix.Rotation(
                math.radians(rot[1]), 4, "Y") @ Matrix.Rotation(math.radians(rot[0]), 4, "X")
        tmp.transform(m)
        idx = self._slot(mat)
        for f in tmp.faces:
            f.material_index = idx
        me = bpy.data.meshes.new("tmp")
        tmp.to_mesh(me)
        tmp.free()
        self.bm.from_mesh(me)
        bpy.data.meshes.remove(me)
        return self

    def box(self, size, loc=(0, 0, 0), mat="Body", bevel=0.012, rot=None, seg=2):
        t = bmesh.new()
        bmesh.ops.create_cube(t, size=1.0)
        bmesh.ops.scale(t, vec=size, verts=t.verts)
        if bevel > 0:
            bevel = min(bevel, min(size) * 0.45)
            bmesh.ops.bevel(t, geom=t.edges[:], offset=bevel, segments=seg, affect="EDGES", profile=0.5)
        return self._merge(t, mat, loc, rot)

    def cyl(self, r, h, loc=(0, 0, 0), mat="Body", r2=None, seg=28, bevel=0.0, rot=None):
        t = bmesh.new()
        bmesh.ops.create_cone(t, cap_ends=True, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=h)
        if bevel > 0:
            edges = [e for e in t.edges if len(e.link_faces) == 2 and any(len(f.verts) > 4 for f in e.link_faces)]
            bmesh.ops.bevel(t, geom=edges, offset=bevel, segments=2, affect="EDGES", profile=0.5)
        return self._merge(t, mat, loc, rot)

    def lathe(self, profile, loc=(0, 0, 0), mat="Body", seg=32, rot=None):
        """profile: lista di (raggio, z)."""
        t = bmesh.new()
        rings = []
        for r, z in profile:
            if r < 1e-5:
                rings.append([t.verts.new((0, 0, z))])
            else:
                rings.append([t.verts.new((r * math.cos(2 * math.pi * i / seg), r * math.sin(2 * math.pi * i / seg), z))
                              for i in range(seg)])
        for a, b in zip(rings, rings[1:]):
            for i in range(seg):
                j = (i + 1) % seg
                if len(a) == 1 and len(b) == 1:
                    continue
                if len(a) == 1:
                    t.faces.new((a[0], b[j], b[i]))
                elif len(b) == 1:
                    t.faces.new((a[i], a[j], b[0]))
                else:
                    t.faces.new((a[i], a[j], b[j], b[i]))
        bmesh.ops.recalc_face_normals(t, faces=t.faces)
        return self._merge(t, mat, loc, rot)

    def torus(self, r, tube, loc=(0, 0, 0), mat="Metal", rot=None, seg=28, sides=8):
        prof = [(r + tube * math.cos(2 * math.pi * i / sides), tube * math.sin(2 * math.pi * i / sides))
                for i in range(sides + 1)]
        return self.lathe(prof, loc, mat, seg, rot)

    def done(self):
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        for s in self.slots:
            me.materials.append(bpy.data.materials[s])
        for p in me.polygons:
            p.use_smooth = True
        me.set_sharp_from_angle(angle=math.radians(32))
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        if self.parent:
            ob.parent = self.parent
        ob.location = self.loc
        return ob


def lens(parent, loc, r, name="Lens", dome=0.25, square=None):
    p = Part(name, parent, loc)
    if square:
        p.box((square[0], square[1], 0.006), (0, 0, 0), "Lens", 0.002)
    else:
        prof = [(r, -0.004)] + [(r * math.cos(a), r * dome * math.sin(a)) for a in np.linspace(0, math.pi / 2, 6)]
        p.lathe(prof, mat="Lens", seg=28)
    return p.done()


def export(name):
    path = os.path.join(MODELS, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=False,
                              export_animations=False, export_cameras=False, export_lights=False)
    tris = sum(len(o.data.loop_triangles) or (o.data.calc_loop_triangles() or len(o.data.loop_triangles))
               for o in bpy.data.objects if o.type == "MESH")
    print("MODEL", name, "tris", tris)


def clamp(p, z=0.0):
    p.box((0.07, 0.05, 0.05), (0, 0, z + 0.012), "Metal", 0.006)


# --------------------------------------------------------------- teste mobili
def moving_head(name, base, arm_h, pivot, head_w, head_builder, lens_z, lens_r, cells=None):
    reset()
    bw, bd, bh = base
    b = Part("Base")
    b.box((bw, bd, bh), (0, 0, bh / 2 + 0.02), "Body", 0.022, seg=3)
    b.box((bw * 0.42, 0.006, bh * 0.52), (0, -bd / 2 - 0.001, bh / 2 + 0.02), "Screen", 0.002)
    for i in range(4):
        b.cyl(0.006, 0.008, (bw * 0.29 + (i % 2) * 0.022, -bd / 2 - 0.002, bh * 0.42 + (i // 2) * 0.026 + 0.02), "Key", rot=(90, 0, 0), seg=12)
    for sx in (-1, 1):
        b.box((0.016, bd * 0.55, 0.03), (sx * (bw / 2 + 0.004), 0, bh * 0.55 + 0.02), "Dark", 0.006)
        b.box((0.05, 0.05, 0.03), (sx * bw * 0.32, 0, 0.012), "Metal", 0.006)
    b.cyl(bw * 0.30, 0.018, (0, 0, bh + 0.026), "Dark", seg=36)
    base_ob = b.done()

    y = Part("Yoke", base_ob, (0, 0, bh + 0.034))
    arm_t = 0.055
    ax = head_w / 2 + arm_t / 2 + 0.010
    y.box((ax * 2 + arm_t, bd * 0.52, 0.05), (0, 0, 0.026), "Body", 0.018, seg=3)
    for sx in (-1, 1):
        y.box((arm_t, bd * 0.50, arm_h), (sx * ax, 0, arm_h / 2 + 0.01), "Body", 0.020, seg=3)
        y.cyl(bd * 0.17, 0.010, (sx * (ax + arm_t / 2), 0, pivot), "Dark", rot=(0, 90, 0), seg=28)
        y.box((0.006, bd * 0.06, arm_h * 0.32), (sx * (ax + arm_t / 2 + 0.001), 0, arm_h * 0.28), "Accent", 0.002)
    yoke_ob = y.done()

    h = Part("Head", yoke_ob, (0, 0, pivot))
    head_builder(h)
    head_ob = h.done()
    if cells:
        for i, (cx, cy, cr) in enumerate(cells):
            lens(head_ob, (cx, cy, lens_z), cr, "Lens%d" % i, 0.35)
    else:
        lens(head_ob, (0, 0, lens_z), lens_r)
    export(name)


def head_beam(h):
    h.lathe([(0, -0.17), (0.085, -0.17), (0.105, -0.145), (0.112, -0.05), (0.112, 0.04), (0.100, 0.10),
             (0.094, 0.185), (0.098, 0.20), (0.098, 0.225), (0.084, 0.225), (0.080, 0.20), (0, 0.198)], mat="Body", seg=36)
    h.torus(0.092, 0.007, (0, 0, 0.225), "Metal", seg=36)
    for i in range(5):
        h.torus(0.110, 0.0045, (0, 0, -0.13 + i * 0.021), "Dark", seg=32, sides=6)
    h.box((0.25, 0.05, 0.05), (0, 0, 0), "Body", 0.012)


def head_spot(h):
    h.box((0.235, 0.215, 0.30), (0, 0, -0.055), "Body", 0.040, seg=4)
    h.lathe([(0.112, 0.06), (0.112, 0.17), (0.104, 0.215), (0.106, 0.235), (0.106, 0.262), (0.090, 0.262),
             (0.086, 0.235), (0, 0.232)], mat="Body", seg=36)
    h.torus(0.099, 0.007, (0, 0, 0.262), "Accent", seg=36)
    for i in range(6):
        h.box((0.17, 0.222, 0.006), (0, 0, -0.17 + i * 0.022), "Dark", 0.002)
    h.box((0.27, 0.05, 0.05), (0, 0, 0), "Body", 0.012)


def head_wash(h):
    h.lathe([(0, -0.11), (0.10, -0.11), (0.135, -0.085), (0.165, -0.01), (0.175, 0.05), (0.175, 0.10),
             (0.160, 0.105), (0.156, 0.088), (0, 0.086)], mat="Body", seg=40)
    h.torus(0.168, 0.007, (0, 0, 0.102), "Metal", seg=40)
    for i in range(10):
        a = i * math.pi / 5
        h.box((0.010, 0.075, 0.055), (math.cos(a) * 0.115, math.sin(a) * 0.115, -0.088), "Dark", 0.003, rot=(0, 0, math.degrees(a) + 90))
    h.box((0.36, 0.05, 0.05), (0, 0, 0), "Body", 0.012)


# ------------------------------------------------------------- luci statiche
def bracket(p, w, h, d=0.03):
    p.box((w + 0.02, d, 0.010), (0, 0, 0.040), "Dark", 0.003)
    for sx in (-1, 1):
        p.box((0.010, d, h), (sx * (w / 2 + 0.005), 0, 0.035 + h / 2), "Dark", 0.003)
        p.cyl(0.016, 0.022, (sx * (w / 2 + 0.014), 0, 0.035 + h * 0.86), "Metal", rot=(0, 90, 0), seg=14)
    clamp(p)


def static(name, w, h, body, lenses):
    reset()
    b = Part("Base")
    bracket(b, w, h)
    base = b.done()
    head = Part("Head", base, (0, 0, 0.035 + h * 0.86))
    body(head)
    ob = head.done()
    for i, args in enumerate(lenses):
        lens(ob, args[0], args[1], "Lens%d" % i if len(lenses) > 1 else "Lens", 0.18, args[2] if len(args) > 2 else None)
    export(name)


def body_par(h):
    h.lathe([(0, -0.10), (0.070, -0.10), (0.092, -0.075), (0.100, 0.0), (0.104, 0.075), (0.110, 0.082), (0.110, 0.100),
             (0.096, 0.100), (0.092, 0.080), (0, 0.078)], mat="Body", seg=32)
    h.torus(0.104, 0.006, (0, 0, 0.100), "Metal", seg=32)
    for i in range(8):
        a = i * math.pi / 4
        h.box((0.008, 0.055, 0.045), (math.cos(a) * 0.055, math.sin(a) * 0.055, -0.095), "Dark", 0.002, rot=(0, 0, math.degrees(a) + 90))


def body_bar(h):
    h.box((1.0, 0.085, 0.085), (0, 0, 0), "Body", 0.014, seg=3)
    h.box((0.965, 0.066, 0.010), (0, 0, 0.041), "Dark", 0.003)
    for sx in (-1, 1):
        h.box((0.014, 0.095, 0.095), (sx * 0.502, 0, 0), "Metal", 0.005)
    for i in range(9):
        h.box((0.004, 0.066, 0.014), (-0.48 + i * 0.12, 0, 0.047), "Body", 0.001)


def body_profile(h):
    h.box((0.18, 0.18, 0.22), (0, 0, -0.17), "Body", 0.030, seg=3)
    h.cyl(0.074, 0.24, (0, 0, 0.05), "Body", bevel=0.006, seg=32)
    h.box((0.19, 0.19, 0.045), (0, 0, -0.03), "Dark", 0.012)
    for a in range(4):
        h.box((0.055, 0.020, 0.008), (math.cos(a * math.pi / 2) * 0.12, math.sin(a * math.pi / 2) * 0.12, -0.03), "Metal", 0.002, rot=(0, 0, a * 90))
    h.lathe([(0.074, 0.16), (0.092, 0.19), (0.095, 0.27), (0.084, 0.27), (0.080, 0.252), (0, 0.250)], mat="Body", seg=32)
    h.torus(0.090, 0.005, (0, 0, 0.27), "Metal", seg=32)


def body_strobe(h):
    h.box((0.46, 0.25, 0.09), (0, 0, 0), "Body", 0.018, seg=3)
    h.box((0.42, 0.21, 0.012), (0, 0, 0.044), "Metal", 0.004)
    for sx in (-1, 1):
        h.box((0.018, 0.26, 0.11), (sx * 0.226, 0, 0.005), "Dark", 0.006)


def body_blinder(h):
    h.box((0.40, 0.40, 0.05), (0, 0, -0.03), "Body", 0.014, seg=3)
    for x in (-0.095, 0.095):
        for y in (-0.095, 0.095):
            h.lathe([(0, -0.02), (0.055, -0.01), (0.082, 0.045), (0.088, 0.060), (0.078, 0.060), (0.070, 0.044), (0, 0.040)],
                    (x, y, 0), "Metal", seg=28)
    h.box((0.40, 0.012, 0.075), (0, 0.194, 0.01), "Dark", 0.004)
    h.box((0.40, 0.012, 0.075), (0, -0.194, 0.01), "Dark", 0.004)


def body_laser(h):
    h.box((0.30, 0.22, 0.20), (0, 0, -0.05), "Body", 0.018, seg=3)
    h.box((0.13, 0.085, 0.016), (0, 0, 0.053), "Metal", 0.005)
    for i in range(7):
        h.box((0.306, 0.008, 0.10), (0, -0.075 + i * 0.025, -0.06), "Dark", 0.002)
    h.box((0.05, 0.004, 0.02), (0.09, -0.111, -0.02), "Accent", 0.001)


# ---------------------------------------------------------- postazione regia
def booth():
    reset()
    # Tavolo: piano a 0.95 m, operatore verso -Y (verso il pubblico alle spalle).
    d = Part("Desk")
    d.box((3.6, 0.95, 0.05), (0, 0, 0.93), "Wood", 0.010)
    d.box((3.6, 0.04, 0.80), (0, 0.44, 0.52), "Dark", 0.008)
    for x in (-1.74, -0.6, 0.6, 1.74):
        d.box((0.06, 0.80, 0.90), (x, 0, 0.45), "Dark", 0.008)
    d.box((3.62, 0.02, 0.025), (0, -0.48, 0.93), "Accent", 0.004)
    d.done()

    c = Part("Console", loc=(0, -0.02, 0.955))
    c.box((1.15, 0.62, 0.07), (0, 0, 0.045), "Body", 0.018, rot=(6, 0, 0), seg=3)
    c.box((1.15, 0.10, 0.30), (0, 0.32, 0.17), "Body", 0.020, rot=(-14, 0, 0), seg=3)
    for i in range(10):
        x = -0.50 + i * 0.062
        c.box((0.010, 0.15, 0.004), (x, -0.17, 0.066), "Dark", 0.001, rot=(6, 0, 0))
        c.box((0.030, 0.018, 0.020), (x, -0.22 + 0.10 * ((i * 7) % 10) / 10, 0.076), "Metal", 0.004, rot=(6, 0, 0))
        for j in range(3):
            c.box((0.036, 0.026, 0.012), (x, -0.045 + j * 0.040, 0.085 + j * 0.004), "Key", 0.004, rot=(6, 0, 0))
    for i in range(5):
        for j in range(4):
            c.box((0.040, 0.034, 0.012), (0.19 + i * 0.052, -0.21 + j * 0.046, 0.068 + j * 0.005), "Key", 0.004, rot=(6, 0, 0))
    for i in range(4):
        c.cyl(0.020, 0.026, (0.20 + i * 0.075, 0.06, 0.102), "Metal", seg=20, bevel=0.003)
    c_ob = c.done()
    for i, x in enumerate((-0.28, 0.28)):
        s = Part("ConsoleScreen%d" % i, c_ob, (x, 0.262, 0.185))
        s.box((0.50, 0.006, 0.22), mat="Screen", bevel=0.002, rot=(-14, 0, 0))
        s.done()

    l = Part("Laptop", loc=(1.12, -0.05, 0.955))
    l.box((0.40, 0.27, 0.016), (0, -0.02, 0.010), "Metal", 0.006)
    l.box((0.35, 0.12, 0.003), (0, 0.030, 0.0195), "Dark", 0.001)
    l.box((0.11, 0.07, 0.002), (0, -0.095, 0.0190), "Key", 0.001)
    l.box((0.40, 0.010, 0.26), (0, 0.150, 0.145), "Metal", 0.004, rot=(-16, 0, 0))
    l_ob = l.done()
    s = Part("LaptopScreen", l_ob, (0, 0.142, 0.146))
    s.box((0.375, 0.004, 0.232), mat="Screen", bevel=0.001, rot=(-16, 0, 0))
    s.done()

    p = Part("Pads", loc=(0.78, -0.24, 0.955))
    p.box((0.27, 0.27, 0.028), (0, 0, 0.016), "Body", 0.010)
    p_ob = p.done()
    k = Part("PadsKeys", p_ob, (0, 0, 0.033))
    for i in range(6):
        for j in range(6):
            k.box((0.032, 0.032, 0.008), (-0.10 + i * 0.040, -0.10 + j * 0.040, 0), "Screen", 0.003)
    k.done()

    r = Part("Rack", loc=(2.25, 0.05, 0))
    r.box((0.60, 0.62, 1.10), (0, 0, 0.58), "Dark", 0.015)
    for i in range(6):
        z = 0.20 + i * 0.158
        r.box((0.50, 0.012, 0.135), (0, -0.312, z), "Body", 0.004)
        for j in range(8):
            r.cyl(0.011, 0.010, (-0.19 + j * 0.036, -0.320, z + 0.012), "Metal", rot=(90, 0, 0), seg=12)
    for sx in (-1, 1):
        for sy in (-1, 1):
            r.cyl(0.035, 0.03, (sx * 0.23, sy * 0.23, 0.016), "Metal", rot=(0, 90, 0), seg=16)
    r_ob = r.done()
    s = Part("RackScreen", r_ob, (0.17, -0.320, 0.60))
    s.box((0.13, 0.004, 0.72), mat="Screen", bevel=0.001)
    s.done()

    # Modellino del palco: porta alla sezione di costruzione.
    m = Part("Plan", loc=(-1.12, -0.02, 0.955))
    m.box((0.62, 0.46, 0.018), (0, 0, 0.010), "Wood", 0.004)
    m.box((0.44, 0.24, 0.030), (0, 0.06, 0.034), "Dark", 0.003)
    for sx in (-1, 1):
        for y in (-0.04, 0.16):
            m.box((0.014, 0.014, 0.24), (sx * 0.21, y, 0.16), "Metal", 0.002)
    for y in (-0.04, 0.06, 0.16):
        m.box((0.44, 0.014, 0.014), (0, y, 0.285), "Metal", 0.002)
    for sx in (-1, 1):
        m.box((0.014, 0.21, 0.014), (sx * 0.21, 0.06, 0.285), "Metal", 0.002)
    for i in range(6):
        m.cyl(0.010, 0.020, (-0.17 + i * 0.068, -0.04, 0.268), "Accent", seg=10)
    m.done()

    f = Part("Case", loc=(-2.25, 0.05, 0))
    f.box((0.72, 0.56, 0.62), (0, 0, 0.36), "Dark", 0.012)
    for z in (0.06, 0.50, 0.66):
        f.box((0.745, 0.585, 0.030), (0, 0, z), "Metal", 0.006)
    for sx in (-1, 1):
        for sy in (-1, 1):
            f.box((0.030, 0.030, 0.62), (sx * 0.355, sy * 0.275, 0.36), "Metal", 0.006)
            f.cyl(0.04, 0.03, (sx * 0.28, sy * 0.20, 0.022), "Dark", rot=(0, 90, 0), seg=16)
    f.box((0.12, 0.012, 0.06), (0, -0.288, 0.50), "Metal", 0.004)
    f.box((0.34, 0.24, 0.022), (0.02, -0.02, 0.692), "Accent", 0.004, rot=(0, 0, 12))
    f.box((0.31, 0.21, 0.010), (0.02, -0.02, 0.706), "Key", 0.002, rot=(0, 0, 12))
    f.done()
    export("booth")


# --------------------------------------------------------------------- gobo
def gobo_images():
    n = 256
    ax = (np.arange(n) + 0.5) / n * 2 - 1
    x, y = np.meshgrid(ax, ax)
    r = np.hypot(x, y)
    a = np.arctan2(y, x)

    def soft(d, w=0.018):
        return np.clip(0.5 - d / w, 0, 1)

    out = [np.ones((n, n))]
    # 1 punti
    g = soft(np.hypot(x, y) - 0.15)
    for ring, cnt in ((0.46, 6), (0.78, 12)):
        for i in range(cnt):
            t = 2 * math.pi * i / cnt
            g = np.maximum(g, soft(np.hypot(x - ring * math.cos(t), y - ring * math.sin(t)) - 0.105))
    out.append(g)
    # 2 raggi
    out.append(np.maximum(soft(-(np.cos(a * 9) - 0.15) * r * 0.12), soft(r - 0.10)))
    # 3 anelli
    out.append(np.maximum.reduce([soft(np.abs(r - q) - 0.055) for q in (0.18, 0.48, 0.80)]))
    # 4 triangoli
    g = np.zeros((n, n))
    for i in range(3):
        t = math.radians(90 + i * 120)
        cx, cy = 0.50 * math.cos(t), 0.50 * math.sin(t)
        d = np.maximum.reduce([(x - cx) * math.cos(t + k * 2 * math.pi / 3) + (y - cy) * math.sin(t + k * 2 * math.pi / 3) - 0.19 for k in range(3)])
        g = np.maximum(g, soft(d))
    out.append(np.maximum(g, soft(r - 0.12)))
    # 5 foglie / rottura
    rng = np.random.default_rng(7)
    g = np.zeros((n, n))
    for _ in range(46):
        q, t, th = 0.92 * math.sqrt(rng.random()), rng.random() * 2 * math.pi, rng.random() * math.pi
        dx, dy = x - q * math.cos(t), y - q * math.sin(t)
        u, v = dx * math.cos(th) + dy * math.sin(th), -dx * math.sin(th) + dy * math.cos(th)
        s = 0.06 + 0.09 * rng.random()
        g = np.maximum(g, soft(np.hypot(u / s, v / (s * 0.45)) - 1.0, 0.14))
    out.append(g)
    # 6 stella
    seg = math.pi / 5
    aa = np.abs(((a + math.pi / 2) % (2 * seg)) - seg)
    out.append(np.maximum(soft(r * np.cos(aa * 0.0) - (0.36 + 0.46 * (aa / seg) ** 1.3)), 0) * 1.0)
    # 7 spirale
    out.append(soft(-(np.cos(a * 4 + r * 7.0) - 0.05) * 0.10))
    for i, g in enumerate(out):
        g = np.clip(g, 0, 1) * soft(r - 0.985, 0.03)
        img = bpy.data.images.new("gobo%d" % i, n, n, alpha=False)
        img.colorspace_settings.name = "Non-Color"
        px = np.ones((n, n, 4), dtype=np.float32)
        px[..., :3] = g[..., None]
        img.pixels.foreach_set(px.ravel())
        img.filepath_raw = os.path.join(GOBOS, "gobo_%d.png" % i)
        img.file_format = "PNG"
        img.save()
    print("GOBOS", len(out))


moving_head("beam", (0.32, 0.26, 0.10), 0.27, 0.225, 0.235, head_beam, 0.206, 0.080)
moving_head("spot", (0.38, 0.30, 0.12), 0.31, 0.255, 0.265, head_spot, 0.240, 0.086)
rings = [(0, 0, 0.040)] + [(0.095 * math.cos(i * math.pi / 3), 0.095 * math.sin(i * math.pi / 3), 0.040) for i in range(6)]
moving_head("wash", (0.36, 0.28, 0.11), 0.28, 0.235, 0.355, head_wash, 0.090, 0.14, cells=rings)
static("par", 0.225, 0.20, body_par, [((0, 0, 0.082), 0.092)])
static("bar", 1.03, 0.10, body_bar, [((-0.42 + i * 0.12, 0, 0.047), 0.028) for i in range(8)])
static("profile", 0.215, 0.26, body_profile, [((0, 0, 0.254), 0.080)])
static("strobe", 0.48, 0.16, body_strobe, [((0, 0, 0.052), 0.1, (0.40, 0.19))])
static("blinder", 0.42, 0.24, body_blinder, [((x, y, 0.046), 0.070) for x in (-0.095, 0.095) for y in (-0.095, 0.095)])
static("laser", 0.32, 0.20, body_laser, [((0, 0, 0.062), 0.022)])
booth()
gobo_images()
