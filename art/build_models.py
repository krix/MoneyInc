"""Baut alle Modelle von MoneyInc und exportiert sie nach models/*.glb.
Aufruf: blender --background --factory-startup --python art/build_models.py
Koordinaten hier wie in Godot: x rechts, y oben, -z vorne."""
import bpy, bmesh, math, os, random, sys
from mathutils import Matrix, Vector, Euler, noise
from mathutils.bvhtree import BVHTree

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "models")
TO_BLENDER = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
MATS = {  # Farbe, metallisch, rau, Leuchten
    "Yellow": ((0.95, 0.50, 0.03), .1, .42, 0), "Dark": ((0.025, 0.028, 0.035), .2, .7, 0),
    "Rubber": ((0.012, 0.012, 0.014), 0, .9, 0), "Steel": ((0.50, 0.55, 0.62), .75, .35, 0),
    "Red": ((0.72, 0.03, 0.02), .1, .35, 0), "Glass": ((0.10, 0.42, 0.60), .3, .12, .15),
    "Beacon": ((1.0, 0.28, 0.01), 0, .4, 3), "Lamp": ((1.0, 0.70, 0.30), 0, .4, 3),
    "Blue": ((0.02, 0.16, 0.36), .2, .45, 0), "Warn": ((1.0, 0.52, 0.01), .1, .5, 0),
    "Green": ((0.03, 0.30, 0.10), .1, .55, 0), "Cream": ((0.85, 0.76, 0.56), 0, .75, 0),
    "Wood": ((0.32, 0.16, 0.07), 0, .8, 0), "Gold": ((1.0, 0.50, 0.03), .8, .25, .25),
    "Tin": ((0.42, 0.52, 0.60), .5, .45, 0), "LabelRed": ((0.75, 0.06, 0.04), 0, .5, 0),
    "LabelTeal": ((0.02, 0.42, 0.42), 0, .5, 0), "Iron": ((0.09, 0.14, 0.24), .6, .42, 0),
    "Rust": ((0.36, 0.11, 0.035), .3, .8, 0), "Copper": ((0.90, 0.20, 0.05), .65, .3, 0),
    "Board": ((0.01, 0.20, 0.09), .1, .5, 0), "Titan": ((0.42, 0.36, 0.62), .75, .28, 0),
    "Hull": ((0.80, 0.81, 0.80), .1, .35, 0), "HullOrange": ((0.90, 0.28, 0.04), .1, .4, 0), "HullTitan": ((0.42, 0.36, 0.62), .7, .3, 0),
    "White": ((0.75, 0.76, 0.74), .1, .4, 0), "BattGreen": ((0.16, 0.50, 0.05), 0, .45, 0),
    "Orange": ((0.95, 0.24, 0.02), .1, .45, 0),
    "Star": ((0.20, 0.55, 1.0), .2, .3, 2.2), "Plasma": ((1.0, 0.10, 0.65), .1, .3, 2.6), "Anti": ((0.45, 0.10, 1.0), .1, .2, 3.0),
    "Rock": ((0.10, 0.09, 0.12), .1, .85, 0), "Cyan": ((0.05, 0.9, 0.85), .1, .3, 2.5),
    "Skin": ((0.80, 0.45, 0.28), 0, .65, 0), "Vest": ((1.0, 0.30, 0.02), 0, .7, .12), "Jeans": ((0.05, 0.10, 0.24), 0, .9, 0), "Strip": ((0.85, 0.9, 0.75), .1, .4, .35),
    "Vortex": ((0.32, 0.04, 0.55), 0, .5, .7), "LabWhite": ((0.70, 0.75, 0.79), .1, .35, 0), "Slime": ((0.12, 0.85, 0.22), 0, .4, 1.5), "Alien": ((0.05, 0.16, 0.07), 0, .5, 0),
    "Paint": ((0.55, 0.08, 0.05), .25, .5, 0), "Tail": ((0.9, 0.03, 0.02), 0, .3, .5),
}


def material(name):
    m = bpy.data.materials.get(name)
    if m:
        return m
    col, metal, rough, glow = MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if glow:
        b.inputs["Emission Color"].default_value = (*col, 1)
        b.inputs["Emission Strength"].default_value = glow
    m.diffuse_color = (*col, 1)
    return m


class Part:
    """Ein Objekt (= Knoten im Spiel), gesammelt aus Grundkörpern."""
    def __init__(self, name, origin=(0, 0, 0)):
        self.name, self.origin, self.bm, self.mats = name, Vector(origin), bmesh.new(), []
        self.bm.faces.layers.int.new("edge")

    def _add(self, tmp, mat, pos, rot, bevel=0.0, seg=2):
        if bevel:
            edges = [e for e in tmp.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > 0.6]
            lay = tmp.faces.layers.int.get("edge") or tmp.faces.layers.int.new("edge")
            bmesh.ops.bevel(tmp, geom=edges, offset=bevel, segments=seg, profile=0.5, loop_slide=True, affect="EDGES", clamp_overlap=True)
            for f in tmp.faces:  # schmale Streifen = Kanten
                longest = max(e.calc_length() for e in f.edges)
                if f.calc_area() < longest * bevel * 1.15:
                    f[lay] = 1
        if mat not in self.mats:
            self.mats.append(mat)
        if all(e.is_manifold for e in tmp.edges):
            bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
        tmp.transform(Matrix.Translation(pos) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4())
        for f in tmp.faces:
            f.material_index = self.mats.index(mat)
            f.smooth = True
        me = bpy.data.meshes.new("tmp")
        tmp.to_mesh(me)
        tmp.free()
        self.bm.from_mesh(me)
        bpy.data.meshes.remove(me)
        return self

    def box(self, size, pos, mat, rot=(0, 0, 0), bevel=0.03):
        t = bmesh.new()
        bmesh.ops.create_cube(t, size=1)
        bmesh.ops.scale(t, vec=size, verts=t.verts)
        return self._add(t, mat, pos, rot, min(bevel, min(size) * .4))

    def cyl(self, r, h, pos, mat, rot=(0, 0, 0), r2=None, seg=20, bevel=0.02):
        t = bmesh.new()
        lay = t.faces.layers.int.new("edge")  # Drehkörper um y mit selbst gerundeten Kanten
        r2 = r if r2 is None else r2
        b = min(bevel, h * .4, r * .4, r2 * .4)
        k = b * .293
        prof = [(r - b, -h / 2), (r - k, -h / 2 + k), (r, -h / 2 + b), (r2, h / 2 - b), (r2 - k, h / 2 - k), (r2 - b, h / 2)] if b else [(r, -h / 2), (r2, h / 2)]
        rings = [[t.verts.new((math.cos(a * math.tau / seg) * pr, py, math.sin(a * math.tau / seg) * pr)) for a in range(seg)] for pr, py in prof]
        for i, (lo, hi) in enumerate(zip(rings, rings[1:])):
            for a in range(seg):
                f = t.faces.new((lo[a], lo[(a + 1) % seg], hi[(a + 1) % seg], hi[a]))
                f[lay] = int(bool(b) and i != 2)
        t.faces.new(rings[0])
        t.faces.new(rings[-1])
        return self._add(t, mat, pos, rot)

    def poly(self, pts, depth, pos, mat, rot=(0, 0, 0), bevel=0.03):
        t = bmesh.new()  # Umriss in x/y, Tiefe in z
        f = t.faces.new([t.verts.new((x, y, -depth / 2)) for x, y in pts])
        ext = bmesh.ops.extrude_face_region(t, geom=[f])
        bmesh.ops.translate(t, vec=(0, 0, depth), verts=[v for v in ext["geom"] if isinstance(v, bmesh.types.BMVert)])
        return self._add(t, mat, pos, rot, bevel)

    def tube(self, pts, r, mat, pos=(0, 0, 0), rot=(0, 0, 0), seg=8, closed=False):
        t = bmesh.new()
        pts = [Vector(p) for p in pts]
        n, rings, side = len(pts), [], None
        for i, p in enumerate(pts):
            a = pts[(i - 1) % n] if closed or i else p
            b = pts[(i + 1) % n] if closed or i < n - 1 else p
            d = (b - a).normalized()
            if side is None:
                side = d.orthogonal().normalized()
            side = (side - d * side.dot(d)).normalized()
            up = d.cross(side)
            rings.append([t.verts.new(p + (side * math.cos(k * math.tau / seg) + up * math.sin(k * math.tau / seg)) * r) for k in range(seg)])
        for i in range(n if closed else n - 1):
            A, B = rings[i], rings[(i + 1) % n]
            for k in range(seg):
                t.faces.new((A[k], A[(k + 1) % seg], B[(k + 1) % seg], B[k]))
        if not closed:
            t.faces.new(rings[0])
            t.faces.new(rings[-1])
        return self._add(t, mat, pos, rot)

    def ring(self, r, thick, pos, mat, rot=(0, 0, 0), n=24, seg=10):
        return self.tube([(math.cos(i * math.tau / n) * r, 0, math.sin(i * math.tau / n) * r) for i in range(n)], thick, mat, pos, rot, seg, True)

    def dent(self, amount, scale, seed):
        for v in self.bm.verts:
            v.co += noise.noise_vector(v.co * scale + Vector((seed, seed, seed))) * amount
        return self

    def shade(self):
        """Eckfarben: R = Umgebungsverdeckung, G = Kante (für abgeplatzten Lack im Spiel)."""
        bm = self.bm
        bm.normal_update()
        tree = BVHTree.FromBMesh(bm)
        size = max((max(v.co[i] for v in bm.verts) - min(v.co[i] for v in bm.verts)) for i in range(3))
        reach = min(max(size * .3, .1), .9)
        rng = random.Random(1)
        dirs = []
        while len(dirs) < 14:
            d = Vector([rng.uniform(-1, 1) for _ in range(3)])
            if .2 < d.length < 1:
                dirs.append(d.normalized())
        edge, col = bm.faces.layers.int["edge"], bm.loops.layers.float_color.new("Col")
        for f in bm.faces:
            n, mid = f.normal, f.calc_center_median()
            for l in f.loops:
                p = l.vert.co.lerp(mid, .04) + n * .004
                hit = 0.0
                for d in dirs:
                    d2 = d if d.dot(n) > 0 else -d
                    h = tree.ray_cast(p, d2, reach)
                    if h[0] is not None:
                        hit += 1 - h[3] / reach
                l[col] = (max(0, 1 - 1.5 * hit / len(dirs)), float(f[edge]), 0, 1)

    def build(self, coll, parent=None):
        self.shade()
        for e in self.bm.edges:
            e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(0) < math.radians(38)
        self.bm.transform(TO_BLENDER)
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        me.color_attributes.active_color = me.color_attributes["Col"]
        for m in self.mats:
            me.materials.append(material(m))
        ob = bpy.data.objects.new(self.name, me)
        w = ob.modifiers.new("Normals", "WEIGHTED_NORMAL")
        w.keep_sharp = True
        ob.location = TO_BLENDER @ self.origin
        coll.objects.link(ob)
        return ob


def export(name, *parts):
    coll = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(coll)
    obs = [p.build(coll) for p in parts]
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB",
                              use_selection=True, export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    tris = sum(len(p.vertices) - 2 for o in obs for p in o.data.polygons)
    print("MODELL %-10s %6d Dreiecke" % (name, tris))


def arc(r, a0, a1, n):
    return [(math.cos(math.radians(a0 + (a1 - a0) * i / n)) * r, math.sin(math.radians(a0 + (a1 - a0) * i / n)) * r) for i in range(n + 1)]


# ---------------------------------------------------------------- Fahrzeug
def truck():
    b = Part("Body")
    wheels = []
    for sx in (-1, 1):
        x = .68 * sx
        # Kette: Stadionform mit Stollen
        st = [(-.85 + px, py) for px, py in arc(.27, 90, 270, 10)] + [(1.05 + px, py) for px, py in arc(.27, -90, 90, 10)]
        b.poly(st, .34, (x, .29, 0), "Rubber", (0, -90, 0), .03)
        for i in range(13):
            z = -.85 + i * 1.9 / 12
            for y in (.03, .55):
                b.box((.38, .06, .08), (x, y, z), "Dark", bevel=.015)
        for zc, s in ((-.85, -1), (1.05, 1)):
            for a in (-60, -30, 0, 30, 60):
                r = math.radians(a)
                b.box((.38, .06, .08), (x, .29 + math.sin(r) * .28, zc + s * math.cos(r) * .28), "Dark", (90 - s * a, 0, 0), .015)
        for i, z in enumerate((-.85, -.2, .42, 1.05)):
            big = i in (0, 3)
            w = Part("Wheel%d%s" % (i, "L" if sx < 0 else "R"), (x + .16 * sx, .29, z))
            r = .2 if big else .14
            w.cyl(r, .08, (0, 0, 0), "Yellow" if big else "Steel", (0, 0, 90), bevel=.02)
            w.cyl(r * .35, .13, (0, 0, 0), "Steel", (0, 0, 90))
            for k in range(5):
                a = k * math.tau / 5
                w.cyl(.022, .11, (0, math.cos(a) * r * .65, math.sin(a) * r * .65), "Dark", (0, 0, 90), seg=6, bevel=0)
            wheels.append(w)
        b.box((.44, .06, 2.0), (x, .64, .1), "Yellow", bevel=.02)
        b.box((.44, .16, .06), (x, .57, 1.12), "Yellow", (-20, 0, 0), .02)
    b.box((1.0, .32, 2.05), (0, .5, .1), "Yellow", bevel=.06)
    b.box((1.02, .1, .5), (0, .42, -.72), "Dark", bevel=.02)
    # Kabine mit schräger Scheibe
    cab = [(-.36, 0), (.33, 0), (.33, .78), (-.18, .78), (-.36, .36)]
    b.poly(cab, .96, (0, .66, -.42), "Yellow", (0, -90, 0), .05)
    b.box((.78, .38, .03), (0, 1.24, -.71), "Glass", (-23, 0, 0), .01)
    for sx in (-1, 1):
        b.poly([(-.2, .36), (.22, .36), (.22, .68), (-.1, .68)], .03, (.485 * sx, .66, -.42), "Glass", (0, -90, 0), .01)
        b.box((.05, .18, .1), (.6 * sx, 1.2, -.72), "Dark", bevel=.02)
        b.cyl(.085, .08, (.34 * sx, .86, -.8), "Lamp", (90, 0, 0))
        b.ring(.09, .02, (.34 * sx, .86, -.83), "Steel", (90, 0, 0), 14, 6)
    b.box((1.08, .09, .86), (0, 1.47, -.4), "Dark", bevel=.03)
    b.box((.5, .06, .4), (-.1, 1.53, -.36), "Yellow", bevel=.02)
    b.cyl(.1, .05, (.36, 1.54, -.4), "Dark")
    b.cyl(.075, .15, (.36, 1.63, -.4), "Beacon", r2=.055, bevel=.03)
    b.tube([(-.42, 1.5, -.15), (-.44, 1.9, -.12), (-.47, 2.2, -.05)], .012, "Steel", seg=5)
    b.tube([(.56, .7, -.05), (.56, 1.4, -.05), (.56, 1.52, .03), (.56, 1.56, .12)], .045, "Steel", seg=10)
    # Ladefläche mit niedrigen Bordwänden und Warnkante
    b.box((1.44, .1, 1.4), (0, .74, .64), "Dark", bevel=.02)
    for sx in (-1, 1):
        b.box((.06, .2, 1.4), (.72 * sx, .86, .64), "Yellow", bevel=.02)
        for z in (.1, .64, 1.18):
            b.box((.05, .22, .08), (.76 * sx, .85, z), "Dark", bevel=.01)
        b.box((.16, .1, .04), (.55 * sx, .62, 1.17), "Tail", bevel=.015)
    for i in range(7):
        b.box((.2, .12, .05), (-.6 + i * .2, .84, 1.33), "Warn" if i % 2 else "Dark", bevel=.01)
    # Arm mit Hydraulik
    b.box((.2, .18, .5), (0, .82, -.85), "Dark", bevel=.03)
    b.box((.14, .15, .85), (0, .82, -1.12), "Yellow", (12, 0, 0), .03)
    b.tube([(.13, .72, -.8), (.13, .72, -1.4)], .035, "Steel")
    b.tube([(-.13, .72, -.8), (-.13, .72, -1.4)], .035, "Steel")
    b.tube([(.05, .95, -.8), (.12, 1.06, -1.1), (.06, .85, -1.45)], .02, "Rubber", seg=6)
    m = Part("Magnet", (0, .62, -1.6))
    outer, inner = arc(.5, 0, 180, 18), arc(.24, 180, 0, 18)
    shape = [(.5, -.28)] + outer + [(-.5, -.28), (-.24, -.28)] + inner + [(.24, -.28)]
    m.poly(shape, .26, (0, 0, -.18), "Red", (90, 0, 0), .035)
    for x in (-.37, .37):
        m.box((.275, .275, .2), (x, 0, -.54), "Steel", bevel=.03)
    m.cyl(.13, .34, (0, 0, .2), "Dark", bevel=.03)
    for x in (-.37, .37):
        for y in (-.1, 0, .1):
            m.box((.29, .03, .05), (x, y, -.3), "Copper", bevel=.01)
    export("truck", b, m, *wheels)


# ---------------------------------------------------------------- Presse
def press():
    b = Part("Base")
    b.box((3.2, .3, 2.6), (0, .15, 0), "Dark", bevel=.06)
    b.box((2.7, .5, 2.1), (0, .5, 0), "Blue", bevel=.06)
    b.box((2.0, .1, 1.6), (0, .77, 0), "Steel", bevel=.03)
    for i in range(12):
        for z in (-1.31, 1.31):
            b.box((.26, .22, .03), (-1.43 + i * .26, .16, z), "Warn" if i % 2 else "Dark", bevel=.005)
    for x in (-1.25, 1.25):
        for z in (-.95, .95):
            b.box((.4, .16, .4), (x, .83, z), "Dark", bevel=.03)
            b.box((.3, 2.8, .3), (x, 2.2, z), "Blue", bevel=.04)
            b.cyl(.06, 2.6, (x * .84, 2.2, z * .8), "Steel", seg=12)
            b.box((.33, .16, .33), (x, 1.05, z), "Warn", bevel=.02)
            for y in (.45, 3.9):
                b.cyl(.06, .08, (x * 1.12, y, z * 1.12), "Steel", (0, 0, 90), seg=6)
        b.box((.12, .18, 1.7), (x, 3.2, 0), "Blue", bevel=.03)
    b.box((3.1, .55, 2.5), (0, 3.85, 0), "Blue", bevel=.08)
    b.box((2.6, .12, 2.0), (0, 4.16, 0), "Dark", bevel=.03)
    b.cyl(.55, .5, (0, 4.4, 0), "Warn", bevel=.06, seg=28)
    b.cyl(.38, .2, (0, 4.72, 0), "Steel", bevel=.04, seg=24)
    for i in range(8):
        a = i * math.tau / 8
        b.cyl(.05, .08, (math.cos(a) * .47, 4.67, math.sin(a) * .47), "Dark", seg=6, bevel=0)
    # Aggregat, Tank, Schläuche
    b.box((.7, .5, .8), (-1.0, 4.42, -.5), "Dark", bevel=.05)
    for i in range(5):
        b.box((.72, .04, .6), (-1.0, 4.28 + i * .07, -.5), "Steel", bevel=.01)
    b.cyl(.26, 1.2, (1.0, 4.45, 0), "Red", (90, 0, 0), bevel=.08)
    b.tube([(1.0, 4.6, .45), (.8, 5.0, .45), (.4, 5.0, .25), (.25, 4.75, .1)], .045, "Rubber")
    b.tube([(-.9, 4.65, -.3), (-.7, 5.0, -.1), (-.4, 5.0, 0), (-.25, 4.75, 0)], .045, "Rubber")
    b.tube([(1.45, 3.7, .6), (1.65, 3.0, .6), (1.6, 1.6, .6), (1.42, .7, .6)], .05, "Rubber")
    # Schaltkasten und Leuchten
    b.box((.6, .7, .22), (-.6, 1.25, 1.36), "Dark", bevel=.03)
    b.box((.1, 1.0, .1), (-.6, .6, 1.36), "Dark", bevel=.02)
    b.box((.4, .22, .03), (-.6, 1.42, 1.48), "Glass", bevel=.01)
    b.cyl(.06, .06, (-.74, 1.13, 1.48), "Tail", (90, 0, 0))
    b.cyl(.06, .06, (-.48, 1.13, 1.48), "Lamp", (90, 0, 0))
    b.cyl(.09, .18, (1.25, 4.24, .95), "Beacon", bevel=.04)
    # Rutsche
    b.box((1.7, .1, 1.1), (2.1, .42, 0), "Steel", (0, 0, -22), .02)
    for z in (-.58, .58):
        b.box((1.75, .26, .08), (2.1, .5, z), "Warn", (0, 0, -22), .02)
    r = Part("Ram")
    r.box((1.9, .4, 1.5), (0, 2.62, 0), "Steel", bevel=.05)
    r.box((1.6, .25, 1.2), (0, 2.92, 0), "Dark", bevel=.05)
    for x in (-.6, -.2, .2, .6):
        for z in (-.45, 0, .45):
            r.box((.26, .1, .3), (x, 2.39, z), "Dark", bevel=.03)
    r.cyl(.28, 1.7, (0, 3.8, 0), "Steel", seg=24)
    export("press", b, r)


# ---------------------------------------------------------------- Verkauf
def shop():
    b = Part("Base")
    b.box((3.2, .16, 2.4), (0, .08, .1), "Dark", bevel=.03)
    b.box((2.8, 2.1, 1.9), (0, 1.2, 0), "Cream", bevel=.05)
    b.box((2.88, .6, 1.98), (0, .46, 0), "Green", bevel=.04)
    for x in (-1.4, 1.4):
        for z in (-.95, .95):
            b.box((.16, 2.15, .16), (x, 1.22, z), "Wood", bevel=.02)
    b.box((1.9, .95, .06), (0, 1.5, .94), "Wood", bevel=.02)
    b.box((1.7, .78, .08), (0, 1.5, .95), "Lamp", bevel=.01)
    for x in (-.28, .28):
        b.box((.05, .8, .1), (x, 1.5, .96), "Wood", bevel=.01)
    b.box((2.1, .1, .5), (0, 1.0, 1.18), "Wood", bevel=.03)
    for x in (-.8, .8):
        b.box((.08, .35, .3), (x, .8, 1.1), "Wood", bevel=.02)
    b.box((.42, .26, .3), (.6, 1.18, 1.18), "Dark", bevel=.03)          # Kasse
    b.box((.34, .14, .03), (.6, 1.36, 1.1), "Glass", (-20, 0, 0), .01)
    b.cyl(.2, .05, (-.55, 1.15, 1.18), "Steel")                          # Waage
    b.cyl(.05, .1, (-.55, 1.09, 1.18), "Dark")
    n = 9
    for i in range(n):                                                    # Markise
        x = (i - (n - 1) / 2) * .34
        m = "Green" if i % 2 == 0 else "Cream"
        b.box((.34, .06, 1.15), (x, 2.28, 1.45), m, (20, 0, 0), .01)
        b.cyl(.17, .05, (x, 2.08, 1.98), m, (90, 0, 0), seg=16, bevel=.01)
    b.box((3.2, .16, 2.3), (0, 2.42, -.1), "Dark", bevel=.04)
    b.box((2.9, .1, 2.0), (0, 2.54, -.1), "Green", bevel=.03)
    b.box((.7, .4, .6), (-.9, 2.78, -.5), "Steel", bevel=.04)           # Klimagerät
    b.cyl(.2, .04, (-.9, 2.99, -.5), "Dark")
    b.tube([(1.1, 2.5, -.6), (1.1, 3.1, -.6), (1.1, 3.2, -.5), (1.1, 3.2, -.35)], .09, "Steel", seg=12)
    b.cyl(.06, .5, (0, 2.8, 0), "Steel")
    for x in (-1.15, 1.15):
        b.cyl(.09, .16, (x, 2.05, 1.05), "Lamp", r2=.05)
    c = Part("Coin", (0, 3.55, 0))
    c.cyl(.62, .16, (0, 0, 0), "Gold", (90, 0, 0), seg=36, bevel=.03)
    c.ring(.55, .05, (0, 0, .08), "Gold", (90, 0, 0), 36, 8)
    c.ring(.55, .05, (0, 0, -.08), "Gold", (90, 0, 0), 36, 8)
    for s in (1, -1):                                                     # Euro-Zeichen
        c.tube([(x * s, y, .11 * s) for x, y in arc(.28, 50, 310, 14)], .045, "Warn")
        for y in (-.07, .07):
            c.box((.36, .06, .06), (-.14 * s, y, .1 * s), "Warn", bevel=.015)
    export("shop", b, c)


# ---------------------------------------------------------------- Schrott
def scrap():
    for name, label, seed, amt in (("can_a", "LabelRed", 1, .05), ("can_b", "LabelTeal", 5, .11)):
        p = Part(name)
        p.cyl(.18, .42, (0, 0, 0), "Tin", seg=20, bevel=.015)
        p.cyl(.184, .24, (0, 0, 0), label, seg=20, bevel=.004)
        for y in (-.2, -.15, .15, .2):
            p.ring(.18, .014, (0, y, 0), "Tin", n=20, seg=6)
        p.cyl(.16, .012, (.1, .28, 0), "Tin", (0, 0, 55), bevel=.003)
        bmesh.ops.subdivide_edges(p.bm, edges=[e for e in p.bm.edges if e.calc_length() > .15], cuts=2)
        p.dent(amt, 4, seed)
        export(name, p)
    p = Part("can_c")                                                    # Kanister
    p.poly([(-.2, -.25), (.2, -.25), (.2, .14), (.08, .25), (-.2, .25)], .2, (0, 0, 0), "Tin", bevel=.035)
    p.box((.24, .22, .22), (0, -.03, 0), "LabelRed", bevel=.02)
    p.cyl(.045, .08, (.14, .23, 0), "Dark", (0, 0, -42))
    p.tube([(-.15, .24, 0), (-.13, .33, 0), (.0, .33, 0), (.03, .24, 0)], .02, "Tin")
    export("can_c", p.dent(.03, 5, 2))

    p = Part("gear_a")
    teeth = []
    for i in range(10):
        for da, r in ((-13, .25), (-8, .34), (8, .34), (13, .25)):
            a = math.radians(i * 36 + da)
            teeth.append((math.cos(a) * r, math.sin(a) * r))
    p.poly(teeth, .12, (0, 0, 0), "Iron", (90, 0, 0), .012)
    p.cyl(.18, .15, (0, 0, 0), "Rust", bevel=.015)
    p.cyl(.11, .2, (0, 0, 0), "Iron", bevel=.015)
    p.cyl(.05, .21, (0, 0, 0), "Rubber", bevel=0)
    export("gear_a", p)
    p = Part("gear_b")                                                   # Schraube mit Mutter
    p.cyl(.2, .14, (0, .24, 0), "Iron", seg=6, bevel=.02)
    p.cyl(.095, .55, (0, -.05, 0), "Steel", seg=14)
    for i in range(7):
        p.ring(.098, .012, (0, -.3 + i * .045, 0), "Steel", n=14, seg=5)
    p.cyl(.18, .12, (0, -.08, 0), "Rust", (0, 20, 0), seg=6, bevel=.02)
    export("gear_b", p)
    p = Part("gear_c")                                                   # Trägerstück
    p.poly([(-.2, -.2), (.2, -.2), (.2, -.14), (.035, -.14), (.035, .14), (.2, .14), (.2, .2), (-.2, .2), (-.2, .14), (-.035, .14), (-.035, -.14), (-.2, -.14)], .56, (0, 0, 0), "Iron", bevel=.01)
    for z in (-.17, .17):
        p.cyl(.05, .09, (0, 0, z), "Rust", (0, 0, 90), seg=6)
    export("gear_c", p)

    p = Part("coil_a")
    N = 90
    p.tube([(math.cos(i / N * 5 * math.tau) * .2, -.17 + i / N * .34, math.sin(i / N * 5 * math.tau) * .2) for i in range(N + 1)], .036, "Copper")
    p.cyl(.15, .4, (0, 0, 0), "Dark", bevel=.02)
    export("coil_a", p)
    p = Part("coil_b")                                                   # Rohrbogen
    p.tube([(-.28, -.14, 0), (-.02, -.14, 0)] + [(-.02 + math.sin(a) * .16, .02 - math.cos(a) * .16, 0) for a in [k * math.pi / 16 for k in range(1, 8)]] + [(.14, .02, 0), (.14, .28, 0)], .075, "Copper", seg=14)
    for pos, rot in (((-.26, -.14, 0), (0, 0, 90)), ((.14, .26, 0), (0, 0, 0))):
        p.cyl(.1, .09, pos, "Copper", rot, bevel=.015)
    export("coil_b", p)

    palettes = {"can": ["Tin", "Tin", "LabelRed", "LabelTeal"], "gear": ["Iron", "Iron", "Steel", "Rust"], "coil": ["Copper", "Copper", "Rust"],
                "battery": ["BattGreen", "BattGreen", "Dark", "Steel"], "motor": ["Orange", "Orange", "Steel", "Dark"],
                "chip": ["Board", "Board", "Gold", "Dark"], "titan": ["Titan", "Titan", "White"],
                "rocket": ["White", "White", "Orange", "Steel"], "star": ["Rock", "Rock", "Star"],
                "plasma": ["Plasma", "Steel", "Dark"], "anti": ["Anti", "Dark", "Dark", "Gold"]}
    for seed, (kind, pal) in enumerate(palettes.items(), 3):
        rng = random.Random(seed)
        p = Part("cube_" + kind)
        t = bmesh.new()
        bmesh.ops.create_cube(t, size=.47)
        bmesh.ops.subdivide_edges(t, edges=t.edges, cuts=5, use_grid_fill=True)
        for v in t.verts:
            v.co += noise.noise_vector(v.co * 9 + Vector((seed, 0, 0))) * .035
        p._add(t, pal[0], (0, 0, 0), (0, 0, 0))
        for i in range(40):
            ax, s = i % 3, 1 if i % 2 else -1
            pos = [rng.uniform(-.17, .17) for _ in range(3)]
            size = [rng.uniform(.07, .24) for _ in range(3)]
            pos[ax], size[ax] = s * .235, .05
            p.box(size, pos, rng.choice(pal), [rng.uniform(-9, 9) for _ in range(3)], .012)
        for ax in (0, 90):                                               # Spannbänder
            for o in (-.12, .12):
                e = .275
                r = Matrix.Rotation(math.radians(ax), 3, "X")
                p.tube([r @ Vector(q) for q in ((-e, o, -e), (e, o, -e), (e, o, e), (-e, o, e))], .012, "Dark", seg=5, closed=True)
        export("cube_" + kind, p)


# ---------------------------------------------------------------- Kulisse
def decor():
    p = Part("Car")
    side = [(-1.9, .35), (1.9, .35), (1.95, .8), (1.75, .98), (.95, 1.02), (-.95, 1.06), (-1.85, .92), (-1.98, .6)]
    p.poly(side, 1.6, (0, 0, 0), "Paint", bevel=.09)
    p.poly([(-.8, 1.0), (.95, 1.0), (.5, 1.52), (-.45, 1.52)], 1.34, (0, 0, 0), "Paint", bevel=.08)
    for z in (-.675, .675):
        p.poly([(-.6, 1.08), (.02, 1.08), (.02, 1.42), (-.38, 1.42)], .03, (0, 0, z), "Dark", bevel=.01)
        p.poly([(.1, 1.08), (.72, 1.08), (.45, 1.42), (.1, 1.42)], .03, (0, 0, z), "Dark", bevel=.01)
    p.box((.03, .5, 1.15), (.77, 1.27, 0), "Dark", (0, 0, 41), .01)
    p.box((.03, .5, 1.15), (-.68, 1.27, 0), "Dark", (0, 0, -34), .01)
    for x in (-1.2, 1.2):
        for z in (-.72, .72):
            p.cyl(.36, .2, (x, .36, z), "Rubber", (90, 0, 0), bevel=.05, seg=22)
            if x * z < 0:
                p.cyl(.2, .22, (x, .36, z), "Rust", (90, 0, 0), bevel=.02)
    for z in (-.55, .55):
        p.box((.06, .16, .3), (1.93, .74, z), "Steel", bevel=.02)
        p.box((.06, .14, .28), (-1.94, .72, z), "Rust", bevel=.02)
    p.box((.12, .16, 1.65), (1.98, .45, 0), "Steel", (0, 6, 4), .04)
    p.box((.9, .05, 1.2), (-1.3, 1.12, 0), "Rust", (0, 5, -12), .02)
    export("car", p.dent(.06, 1.6, 4))
    p = Part("Barrel")
    p.cyl(.32, .9, (0, .45, 0), "Paint", seg=24, bevel=.02)
    for y in (.03, .32, .6, .88):
        p.ring(.325, .02, (0, y, 0), "Paint", n=24, seg=6)
    p.cyl(.28, .02, (0, .9, 0), "Rust", seg=24, bevel=0)
    p.cyl(.05, .04, (.15, .92, 0), "Dark", seg=10)
    export("barrel", p)
    p = Part("Fence")                                                    # Wellblech, 1 m breit und hoch
    top, n = [], 24
    for i in range(n + 1):
        top.append((-.5 + i / n, math.sin(i / n * math.tau * 4) * .045 + .012))
    p.poly(top + [(x, y - .024) for x, y in reversed(top)], 1.0, (0, .5, 0), "Paint", (90, 0, 0), 0)
    export("fence", p)
    p = Part("Container")
    p.box((4.4, 2.0, 1.8), (0, 1.05, 0), "Paint", bevel=.02)
    for i in range(20):
        for z in (-.92, .92):
            p.box((.12, 1.8, .06), (-2.0 + i * .21, 1.05, z), "Paint", bevel=.015)
    for x in (-2.15, 2.15):
        for z in (-.92, .92):
            p.box((.14, 2.1, .14), (x, 1.05, z), "Paint", bevel=.02)
            for y in (.07, 2.05):
                p.box((.2, .16, .2), (x, y, z), "Dark", bevel=.02)
    export("container", p)
    p = Part("Crane")                                                    # Magnetkran im Hintergrund
    p.box((3.4, .8, 3.4), (0, .4, 0), "Dark", bevel=.1)
    p.cyl(1.0, .4, (0, 1.0, 0), "Steel", bevel=.05, seg=28)
    p.box((2.4, 1.6, 3.0), (0, 2.0, .4), "Yellow", bevel=.12)
    p.box((1.0, 1.3, 1.2), (-.9, 2.6, -1.3), "Glass", bevel=.08)
    p.box((1.06, .12, 1.3), (-.9, 3.3, -1.3), "Yellow", bevel=.03)
    A, B = Vector((.5, 2.4, -.8)), Vector((.5, 9.0, -7.5))
    d = B - A
    for ox in (-.35, .35):
        for oy in (-.3, .3):
            p.tube([A + Vector((ox, oy, oy)), B + Vector((ox * .5, oy * .5, oy * .5))], .07, "Yellow", seg=6)
    for i in range(12):
        k0, k1 = i / 12, (i + 1) / 12
        for ox in (-.35, .35):
            s = .3 if i % 2 else -.3
            p.tube([A + d * k0 + Vector((ox * (1 - k0 / 2), s * (1 - k0 / 2), s * (1 - k0 / 2))), A + d * k1 + Vector((ox * (1 - k1 / 2), -s * (1 - k1 / 2), -s * (1 - k1 / 2)))], .04, "Yellow", seg=5)
    p.tube([B, B + Vector((0, -4.2, 0))], .035, "Dark", seg=6)
    p.cyl(.95, .4, B + Vector((0, -4.4, 0)), "Red", bevel=.08, seg=28)
    p.cyl(.8, .15, B + Vector((0, -4.65, 0)), "Steel", bevel=.03, seg=28)
    p.tube([(.5, 2.8, 1.2), (.5, 4.6, .9), B], .03, "Dark", seg=5)
    export("crane", p)


# ---------------------------------------------------------------- Neue Gebiete, Maschinen, Wracks
def extra():
    p = Part("battery")
    p.box((.5, .34, .3), (0, 0, 0), "Dark", bevel=.03)
    p.box((.51, .16, .31), (0, -.02, 0), "BattGreen", bevel=.01)
    p.box((.5, .05, .3), (0, .18, 0), "Dark", bevel=.015)
    p.cyl(.04, .07, (-.16, .23, 0), "Copper", seg=12)
    p.cyl(.04, .07, (.16, .23, 0), "Steel", seg=12)
    p.tube([(-.1, .2, 0), (-.06, .3, 0), (.06, .3, 0), (.1, .2, 0)], .015, "Rubber", seg=6)
    export("battery", p)
    p = Part("motor")
    p.box((.5, .3, .34), (0, -.05, 0), "Steel", bevel=.03)
    for s in (-1, 1):
        p.box((.46, .16, .16), (0, .14, .12 * s), "Orange", (32 * s, 0, 0), .03)
        for i in range(4):
            p.tube([(-.17 + i * .115, .08, .2 * s), (-.17 + i * .115, 0, .28 * s), (-.17 + i * .115, -.14, .26 * s)], .025, "Rust", seg=7)
    p.cyl(.1, .1, (0, .24, 0), "Dark")
    p.cyl(.14, .05, (-.3, -.04, 0), "Dark", (0, 0, 90))
    p.cyl(.07, .05, (-.3, .13, .08), "Steel", (0, 0, 90))
    export("motor", p)
    p = Part("chip")
    p.box((.56, .04, .42), (0, 0, 0), "Board", bevel=.008)
    p.box((.17, .05, .17), (-.05, .045, 0), "Dark", bevel=.01)
    p.box((.11, .03, .11), (-.05, .075, 0), "Steel", bevel=.008)
    for i in range(4):
        p.cyl(.028, .1, (.14 + (i % 2) * .08, .07, -.12 + (i // 2) * .09), "LabelTeal", seg=10)
        p.box((.035, .08, .3), (-.2 - i * .02, .05, 0), "Dark", bevel=.004) if i < 1 else None
    for i in range(9):
        p.box((.035, .012, .06), (-.2 + i * .05, .02, .19), "Gold", bevel=0)
    p.box((.12, .06, .07), (.2, .05, .13), "Steel", bevel=.008)
    export("chip", p)
    p = Part("titan")                                                    # Turbinenschaufel
    pts = []
    for i in range(9):
        k = i / 8
        pts.append((-.16 + .05 * k + .05 * math.sin(k * 3), -.22 + k * .5))
    for i in range(9):
        k = 1 - i / 8
        pts.append((.16 - .06 * k + .07 * math.sin(k * 3), -.22 + k * .5))
    p.poly(pts, .05, (0, .02, 0), "Titan", bevel=.02)
    p.box((.4, .08, .2), (0, -.23, 0), "Titan", bevel=.02)
    p.box((.24, .1, .14), (0, -.31, 0), "Steel", bevel=.03)
    export("titan", p)

    p = Part("Washer")                                                   # Waschmaschine
    p.box((1.3, 1.6, 1.2), (0, .85, 0), "White", bevel=.07)
    p.box((1.24, .24, .06), (0, 1.45, .6), "Steel", bevel=.02)
    p.cyl(.44, .1, (0, .8, .6), "Steel", (90, 0, 0), bevel=.03, seg=30)
    p.cyl(.34, .12, (0, .8, .61), "Glass", (90, 0, 0), bevel=.04, seg=30)
    p.cyl(.09, .1, (.42, 1.45, .64), "Dark", (90, 0, 0))
    p.box((.36, .12, .05), (-.36, 1.45, .63), "Dark", bevel=.01)
    for x in (-.5, .5):
        for z in (-.45, .45):
            p.cyl(.08, .1, (x, .05, z), "Dark", seg=10)
    p.tube([(.5, .5, -.62), (.6, .9, -.75), (.3, 1.2, -.7), (.2, .3, -.8)], .05, "Rubber")
    export("washer", p.dent(.05, 1.8, 3))
    p = Part("Turbine")                                                  # Flugzeugtriebwerk, liegt längs x
    prof = [(-1.7, .75), (-1.55, 1.05), (-.9, 1.16), (.2, 1.1), (1.1, .85), (1.7, .6)]
    for (x0, r0), (x1, r1) in zip(prof, prof[1:]):
        p.cyl(r0, x1 - x0, ((x0 + x1) / 2, 1.2, 0), "White" if x0 < 0 else "Titan", (0, 0, -90), r2=r1, seg=32, bevel=0)
    p.ring(1.0, .11, (-1.62, 1.2, 0), "Steel", (0, 0, 90), 36, 10)
    p.cyl(.93, .04, (-1.73, 1.2, 0), "Dark", (0, 0, 90), seg=32, bevel=0)
    for i in range(18):
        a = i * 20
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        p.box((.05, .72, .17), (-1.78, 1.2 + c * .52, s * .52), "Titan", (a, 0, 0), .01)
    p.cyl(.24, .34, (-1.9, 1.2, 0), "Dark", (0, 0, 90), r2=.05, bevel=.02)
    p.cyl(.3, .8, (1.95, 1.2, 0), "Dark", (0, 0, -90), r2=.08, bevel=.02)
    for x in (-.9, .2):
        p.ring(1.15 if x < 0 else 1.1, .035, (x, 1.2, 0), "Orange", (0, 0, 90), 36, 6)
        p.box((.22, .5, 2.0), (x, .25, 0), "Wood", bevel=.03)
    export("turbine", p.dent(.05, 1.2, 6))

    b = Part("Body")                                                     # Drohne
    b.box((.5, .2, .6), (0, 0, 0), "Yellow", bevel=.06)
    b.box((.34, .1, .3), (0, .13, .04), "Dark", bevel=.03)
    b.box((.26, .1, .05), (0, .02, -.31), "Glass", bevel=.02)
    b.cyl(.05, .06, (0, .2, .16), "Beacon", seg=10)
    parts = [b]
    for i, (sx, sz) in enumerate(((-1, -1), (1, -1), (-1, 1), (1, 1))):
        b.tube([(.2 * sx, .02, .2 * sz), (.52 * sx, .08, .52 * sz)], .035, "Dark")
        b.cyl(.07, .14, (.52 * sx, .12, .52 * sz), "Steel", seg=12)
        b.ring(.3, .02, (.52 * sx, .14, .52 * sz), "Dark", n=20, seg=5)
        r = Part("Rotor%d" % i, (.52 * sx, .21, .52 * sz))
        r.box((.54, .012, .06), (0, 0, 0), "Steel", bevel=0)
        r.cyl(.03, .04, (0, 0, 0), "Dark", seg=8)
        parts.append(r)
    b.cyl(.05, .18, (0, -.17, 0), "Steel", seg=10)
    b.cyl(.16, .07, (0, -.28, 0), "Red", seg=16)
    export("drone", *parts)

    p = Part("Belt")                                                     # Förderband, 1 m lang, längs x
    p.box((1.0, .08, .7), (0, .5, 0), "Rubber", bevel=.01)
    for z in (-.42, .42):
        p.box((1.0, .2, .1), (0, .52, z), "Warn", bevel=.02)
    p.box((.12, .5, .7), (0, .25, 0), "Dark", bevel=.02)
    for x in (-.33, 0, .33):
        p.cyl(.05, .94, (x, .43, 0), "Steel", (90, 0, 0), seg=10)
    export("belt", p)
    g = Part("Frame")                                                    # Tor mit Schranke, Durchfahrt längs x
    for z in (-2.7, 2.7):
        g.box((.5, 3.2, .5), (0, 1.6, z), "Dark", bevel=.05)
        for y in (.5, 1.3, 2.1):
            g.box((.52, .3, .52), (0, y, z), "Warn", bevel=.02)
        g.cyl(.12, .24, (0, 3.3, z), "Beacon", bevel=.04)
    bar = Part("Bar", (0, 1.0, -2.5))
    for i in range(10):
        bar.box((.16, .28, .5), (0, 0, .25 + i * .5), "Red" if i % 2 else "White", bevel=.02)
        bar.box((.06, .7, .06), (0, -.4, .25 + i * .5), "Steel", bevel=.01)
    export("gate", g, bar)
    p = Part("Tank")                                                     # Silo mit Leiter
    p.cyl(2.2, 5.5, (0, 3.2, 0), "Paint", seg=36, bevel=.2)
    p.cyl(2.2, .7, (0, 6.25, 0), "Paint", r2=.5, seg=36, bevel=.05)
    for y in (1.2, 3.2, 5.2):
        p.ring(2.22, .06, (0, y, 0), "Steel", n=36, seg=6)
    p.tube([(1.6, .4, 1.9), (1.6, 6.2, 1.9)], .05, "Steel", seg=6)
    p.tube([(1.1, .4, 2.2), (1.1, 6.2, 2.2)], .05, "Steel", seg=6)
    for i in range(14):
        p.tube([(1.6, .6 + i * .4, 1.9), (1.1, .6 + i * .4, 2.2)], .03, "Steel", seg=5)
    p.tube([(-2.3, 1, 0), (-3.2, 1, 0), (-3.2, 4, 0), (-4.5, 4, 0)], .22, "Rust", seg=12)
    export("tank", p)


# ---------------------------------------------------------------- Spätspiel: Raumhafen und Geheimlabor
def late():
    p = Part("rocket")                                                   # Triebwerksdüse
    p.cyl(.27, .3, (0, -.12, 0), "Steel", r2=.12, seg=20)
    p.cyl(.13, .2, (0, .12, 0), "HullOrange", seg=16)
    p.box((.24, .1, .24), (0, .26, 0), "Hull", bevel=.02)
    p.tube([(.12, .05, 0), (.22, .12, 0), (.2, .26, 0), (.1, .27, 0)], .025, "Copper")
    p.tube([(-.12, .05, 0), (-.22, .12, 0), (-.2, .26, 0), (-.1, .27, 0)], .025, "Copper")
    export("rocket", p)
    p = Part("star")                                                     # Meteorit mit leuchtenden Adern
    t = bmesh.new()
    bmesh.ops.create_icosphere(t, subdivisions=3, radius=.24)
    for v in t.verts:
        v.co *= 1 + .5 * noise.noise(v.co * 7)
    p._add(t, "Rock", (0, 0, 0), (0, 0, 0))
    rng = random.Random(4)
    for i in range(9):
        d = Vector([rng.uniform(-1, 1) for _ in range(3)]).normalized()
        p.cyl(.05, .2, d * .2, "Star", [rng.uniform(0, 360) for _ in range(3)], r2=.01, seg=5, bevel=0)
    export("star", p)
    p = Part("plasma")                                                   # Plasmazelle
    p.cyl(.12, .36, (0, 0, 0), "Plasma", seg=18, bevel=.04)
    for y in (-.2, .2):
        p.cyl(.17, .08, (0, y, 0), "Dark", seg=18)
        p.cyl(.1, .06, (0, y * 1.3, 0), "Steel", seg=12)
    for i in range(3):
        a = i * math.tau / 3
        p.tube([(math.cos(a) * .15, -.2, math.sin(a) * .15), (math.cos(a) * .15, .2, math.sin(a) * .15)], .02, "Steel", seg=6)
    export("plasma", p)
    p = Part("anti")                                                     # Antimaterie im Käfig
    t = bmesh.new()
    bmesh.ops.create_icosphere(t, subdivisions=3, radius=.14)
    p._add(t, "Anti", (0, 0, 0), (0, 0, 0))
    for rot in ((0, 0, 0), (90, 0, 0), (0, 0, 90)):
        p.ring(.26, .022, (0, 0, 0), "Gold", rot, 28, 7)
    for d in ((0, 1, 0), (0, -1, 0), (1, 0, 0), (-1, 0, 0)):
        p.box((.09, .09, .09), Vector(d) * .26, "Dark", bevel=.02)
    export("anti", p)

    p = Part("Stage")                                                    # abgestürzte Raketenstufe, längs x
    p.cyl(1.05, 3.2, (0, 1.1, 0), "Hull", (0, 0, 90), bevel=.06, seg=32)
    p.cyl(1.07, .5, (-.7, 1.1, 0), "HullOrange", (0, 0, 90), bevel=.02, seg=32)
    p.cyl(1.08, .16, (1.3, 1.1, 0), "Dark", (0, 0, 90), bevel=.02, seg=32)
    for y, z in ((1.55, 0), (.75, .5), (.75, -.5)):
        p.cyl(.46, .8, (1.95, y, z), "Steel", (0, 0, 90), r2=.2, seg=20)
    for a in (40, 140, 270):
        c, sn = math.cos(math.radians(a)), math.sin(math.radians(a))
        p.box((.9, .08, .9), (1.0, 1.1 + sn * 1.3, c * 1.3), "HullOrange", (-a, 0, 0), .03)
    p.cyl(.9, .06, (-1.62, 1.1, 0), "Dark", (0, 0, 90), seg=32)
    export("stage", p.dent(.07, 1.1, 9))
    p = Part("Ufo")
    p.cyl(2.1, .3, (0, .75, 0), "HullTitan", r2=1.3, seg=40, bevel=.05)
    p.cyl(1.3, .35, (0, .45, 0), "Dark", r2=2.1, seg=40, bevel=.05)
    p.ring(2.06, .09, (0, .61, 0), "Steel", n=40, seg=8)
    t = bmesh.new()
    bmesh.ops.create_uvsphere(t, u_segments=28, v_segments=14, radius=.95)
    p._add(t, "Glass", (0, .95, 0), (0, 0, 0))
    for i in range(12):
        a = i * math.tau / 12
        p.cyl(.11, .08, (math.cos(a) * 1.72, .87, math.sin(a) * 1.72), "Cyan", seg=12)
    for i in range(3):
        a = i * math.tau / 3
        p.tube([(math.cos(a) * 1.0, .4, math.sin(a) * 1.0), (math.cos(a) * 1.5, .05, math.sin(a) * 1.5)], .07, "Steel")
        p.cyl(.2, .06, (math.cos(a) * 1.5, .04, math.sin(a) * 1.5), "Dark", seg=12)
    export("ufo", p)
    p = Part("Vault")                                                    # Tresor
    p.box((2.0, 2.0, 1.8), (0, 1.1, 0), "Dark", bevel=.1)
    p.box((1.7, 1.7, .1), (0, 1.1, .92), "Gold", bevel=.04)
    p.cyl(.6, .16, (0, 1.1, 1.0), "Steel", (90, 0, 0), seg=30, bevel=.04)
    p.ring(.42, .05, (0, 1.1, 1.18), "Gold", (90, 0, 0), 28, 8)
    for i in range(3):
        a = i * math.pi / 3
        p.tube([(math.cos(a) * .42, 1.1 + math.sin(a) * .42, 1.18), (-math.cos(a) * .42, 1.1 - math.sin(a) * .42, 1.18)], .035, "Gold", seg=6)
    for x in (-.8, .8):
        for y in (.4, 1.8):
            p.cyl(.08, .08, (x, y, .98), "Steel", (90, 0, 0), seg=8)
        p.cyl(.12, .16, (x, .08, 0), "Steel")
    export("vault", p)

    base = Part("Pad")                                                   # Mondrakete, wächst in fünf Stufen
    base.cyl(3.4, .3, (0, .15, 0), "Dark", seg=40, bevel=.06)
    base.ring(3.2, .07, (0, .32, 0), "Warn", n=48, seg=6)
    for x in (-1, 1):
        for z in (-1, 1):
            base.box((.3, 1.0, .3), (x * 1.0, .7, z * 1.0), "Steel", bevel=.04)
    s1 = Part("Stage1")                                                  # Startturm
    for x in (-.45, .45):
        for z in (-.45, .45):
            s1.box((.12, 11, .12), (-2.6 + x, 5.6, z), "Red", bevel=.02)
    for i in range(11):
        for z in (-.45, .45):
            s1.tube([(-3.05, .4 + i, z), (-2.15, 1.4 + i, z)], .035, "Red", seg=5)
        s1.box((1.0, .06, 1.0), (-2.6, 1.0 + i, 0), "Dark", bevel=0)
    for y in (4.5, 8.0):
        s1.box((1.3, .16, .4), (-1.6, y, 0), "Steel", bevel=.03)
    s2 = Part("Stage2")
    s2.cyl(1.05, 4.0, (0, 3.6, 0), "Hull", seg=36, bevel=.05)
    s2.cyl(1.07, .5, (0, 2.2, 0), "HullOrange", seg=36, bevel=.02)
    for x, z in ((.45, 0), (-.3, .42), (-.3, -.42)):
        s2.cyl(.42, .7, (x, 1.3, z), "Steel", r2=.18, seg=20)
    for i in range(4):
        a = i * 90 + 45
        c, sn = math.cos(math.radians(a)), math.sin(math.radians(a))
        s2.box((1.1, 1.5, .1), (c * 1.35, 2.3, sn * 1.35), "Red", (0, -a, 0), .04)
    s3 = Part("Stage3")
    s3.cyl(1.0, .3, (0, 5.75, 0), "Dark", seg=36)
    s3.cyl(1.0, 2.4, (0, 7.1, 0), "Hull", seg=36, bevel=.05)
    s3.cyl(1.02, .3, (0, 7.9, 0), "Red", seg=36, bevel=.02)
    s4 = Part("Stage4")
    s4.cyl(1.0, 1.3, (0, 8.95, 0), "Hull", r2=.78, seg=36, bevel=.04)
    for a in (30, 90, 150):
        c, sn = math.cos(math.radians(a)), math.sin(math.radians(a))
        s4.cyl(.2, .12, (c * .88, 9.0, sn * .88), "Cyan", (90, 90 - a, 0), seg=18)
        s4.ring(.21, .035, (c * .93, 9.0, sn * .93), "Steel", (90, 90 - a, 0), 18, 6)
    s5 = Part("Stage5")
    s5.cyl(.78, 1.5, (0, 10.35, 0), "Red", r2=.12, seg=36, bevel=.05)
    s5.cyl(.05, .9, (0, 11.4, 0), "Steel", seg=8)
    s5.cyl(.1, .14, (0, 11.85, 0), "Beacon", seg=10)
    export("moonrocket", base, s1, s2, s3, s4, s5)

    p = Part("Dish")                                                     # Satellitenschüssel
    p.cyl(.9, .4, (0, .2, 0), "Dark", seg=24)
    p.cyl(.3, 3.4, (0, 1.9, 0), "Hull", seg=18)
    prof = [(.3, 0), (1.2, .25), (2.0, .75), (2.5, 1.35)]
    for (r0, h0), (r1, h1) in zip(prof, prof[1:]):
        for d in (0, .06):
            t = bmesh.new()
            A = [t.verts.new((math.cos(i * math.tau / 36) * r0, h0 + d, math.sin(i * math.tau / 36) * r0)) for i in range(36)]
            B = [t.verts.new((math.cos(i * math.tau / 36) * r1, h1 + d, math.sin(i * math.tau / 36) * r1)) for i in range(36)]
            for i in range(36):
                q = (A[i], A[(i + 1) % 36], B[(i + 1) % 36], B[i])
                t.faces.new(q if d else q[::-1])
            for f in t.faces:
                f.smooth = True
            t.normal_update()
            p._add(t, "Hull", (0, 3.7, 0), (48, 0, 0))
    m = Matrix.Rotation(math.radians(48), 3, "X")
    tip = Vector((0, 3.7, 0)) + m @ Vector((0, 2.3, 0))
    for i in range(3):
        a = i * math.tau / 3
        p.tube([Vector((0, 3.7, 0)) + m @ Vector((math.cos(a) * 2.2, 1.0, math.sin(a) * 2.2)), tip], .04, "Steel", seg=5)
    p.cyl(.16, .3, tip, "Red", (48, 0, 0), seg=12)
    export("dish", p)
    p = Part("Tube")                                                     # Laborröhre mit leuchtendem Kern
    p.cyl(1.1, .7, (0, .35, 0), "Dark", seg=28, bevel=.08)
    p.cyl(1.1, .6, (0, 4.7, 0), "Dark", seg=28, bevel=.08)
    p.cyl(.62, 3.8, (0, 2.5, 0), "Paint", seg=24, bevel=0)
    for i in range(6):
        a = i * math.tau / 6
        p.cyl(.07, 3.8, (math.cos(a) * .95, 2.5, math.sin(a) * .95), "Steel", seg=8)
    for y in (1.6, 2.5, 3.4):
        p.ring(.95, .06, (0, y, 0), "Steel", n=28, seg=6)
    p.tube([(1.0, .4, 0), (1.9, .3, 0), (2.4, .12, .8)], .12, "Rubber")
    export("tube", p)


# ---------------------------------------------------------------- Früher Anfang: Figur, Schubkarre, Gabelstapler
def torso(b, x=0.0, y=0.0, z=0.0):
    """Oberkörper mit Warnweste, Kopf und Helm; y = Hüfthöhe."""
    b.box((.40, .16, .26), (x, y + .06, z), "Jeans", bevel=.05)
    b.box((.46, .50, .30), (x, y + .37, z), "Vest", bevel=.09)
    b.box((.475, .06, .315), (x, y + .27, z), "Strip", bevel=.01)
    for sx in (-1, 1):
        b.box((.06, .44, .315), (x + .12 * sx, y + .39, z), "Strip", bevel=.01)
    b.cyl(.075, .1, (x, y + .66, z), "Skin")
    b.cyl(.165, .29, (x, y + .82, z), "Skin", r2=.16, bevel=.08)
    b.box((.06, .06, .06), (x, y + .80, z - .17), "Skin", bevel=.025)
    for sx in (-1, 1):
        b.box((.035, .05, .02), (x + .065 * sx, y + .86, z - .158), "Dark", bevel=.008)
    b.cyl(.195, .17, (x, y + .99, z), "Warn", r2=.13, bevel=.07, seg=24)
    b.cyl(.215, .03, (x, y + .92, z), "Warn", seg=24, bevel=.012)
    b.box((.26, .03, .14), (x, y + .915, z - .20), "Warn", bevel=.012)
    b.box((.05, .05, .34), (x, y + 1.06, z), "Warn", bevel=.02)


def limb(name, origin, length, r, mat, end, foot=False):
    p = Part(name, origin)
    p.cyl(r, length, (0, -length / 2, 0), mat, r2=r * 1.15, bevel=r * .5)
    if foot:
        p.box((.16, .12, .30), (0, -length - .02, -.05), end, bevel=.04)
    else:
        p.cyl(r * 1.1, .13, (0, -length - .03, 0), end, bevel=.04)
    return p


def early():
    b = Part("Body")
    torso(b, 0, .62)
    export("worker", b,
           limb("LegL", (-.12, .64, 0), .52, .085, "Jeans", "Dark", True), limb("LegR", (.12, .64, 0), .52, .085, "Jeans", "Dark", True),
           limb("ArmL", (-.29, 1.2, 0), .42, .065, "Vest", "Skin"), limb("ArmR", (.29, 1.2, 0), .42, .065, "Vest", "Skin"))

    b = Part("Body")                                                     # Schubkarre, Wanne um z = -.95
    t = bmesh.new()
    lo = [(-.30, .42, -1.22), (.30, .42, -1.22), (.30, .42, -.62), (-.30, .42, -.62)]
    hi = [(-.50, .84, -1.62), (.50, .84, -1.62), (.46, .80, -.38), (-.46, .80, -.38)]
    inner = [Vector(p) * 1 + Vector((-.04 if p[0] > 0 else .04, 0, .05 if p[2] < -1 else -.05)) for p in hi]
    floor = [Vector(p) + Vector((-.03 if p[0] > 0 else .03, .04, 0)) for p in lo]
    A, B, C, D = [[t.verts.new(p) for p in q] for q in (lo, hi, inner, floor)]
    t.faces.new(A)
    t.faces.new(D)
    for u, v in ((A, B), (B, C), (C, D)):
        for i in range(4):
            t.faces.new((u[i], u[(i + 1) % 4], v[(i + 1) % 4], v[i]))
    b._add(t, "Green", (0, 0, 0), (0, 0, 0))
    b.tube([(-.5, .85, -1.62), (.5, .85, -1.62), (.46, .81, -.38), (-.46, .81, -.38)], .025, "Steel", closed=True)
    for sx in (-1, 1):
        b.tube([(.07 * sx, .24, -1.62), (.2 * sx, .38, -1.2), (.29 * sx, .40, -.6), (.32 * sx, .74, .05), (.32 * sx, .78, .22)], .028, "Steel")
        b.tube([(.32 * sx, .765, .08), (.32 * sx, .79, .26)], .042, "Rubber")
        b.tube([(.27 * sx, .4, -.62), (.3 * sx, .08, -.5), (.3 * sx, .05, -.38)], .025, "Steel")
        b.tube([(.10 * sx, .24, -1.62), (.24 * sx, .74, -1.58)], .02, "Steel")
    w = Part("Wheel", (0, .24, -1.62))
    w.ring(.18, .06, (0, 0, 0), "Rubber", (0, 0, 90), 24, 10)
    w.cyl(.13, .05, (0, 0, 0), "Red", (0, 0, 90))
    w.cyl(.035, .2, (0, 0, 0), "Steel", (0, 0, 90))
    for i in range(3):
        a = i * math.tau / 3
        w.box((.07, .04, .1), (0, math.cos(a) * .08, math.sin(a) * .08), "Dark", (math.degrees(a), 0, 0), .01)
    export("barrow", b, w)

    b = Part("Body")                                                     # Gabelstapler
    b.box((1.0, .34, 1.5), (0, .48, .12), "Orange", bevel=.07)
    b.box((1.06, .62, .42), (0, .66, .92), "Dark", bevel=.12)            # Gegengewicht
    b.box((.78, .07, .03), (0, .72, 1.135), "Warn", bevel=.01)
    b.box((.62, .26, .55), (0, .76, .42), "Orange", bevel=.06)
    b.box((.52, .10, .46), (0, .93, .32), "Rubber", bevel=.04)           # Sitz
    b.box((.52, .5, .1), (0, 1.16, .56), "Rubber", (-8, 0, 0), .04)
    b.box((.9, .3, .1), (0, .74, -.52), "Orange", bevel=.03)
    b.tube([(0, .8, -.5), (0, 1.12, -.26)], .03, "Dark")
    b.ring(.15, .022, (0, 1.14, -.24), "Dark", (-38, 0, 0), 20, 7)
    for sx in (-1, 1):
        b.tube([(.45 * sx, .7, -.55), (.42 * sx, 2.12, -.34), (.42 * sx, 2.14, .58), (.45 * sx, .9, .84)], .04, "Dark")
        b.cyl(.07, .08, (.38 * sx, .98, -.6), "Lamp", (90, 0, 0))
        b.box((.09, 2.0, .1), (.27 * sx, 1.22, -.72), "Dark", bevel=.02)
        b.cyl(.035, 1.5, (.14 * sx, 1.1, -.70), "Steel")
        b.box((.12, .07, .04), (.4 * sx, .98, 1.1), "Tail", bevel=.015)
    for i in range(5):
        b.box((.86, .03, .05), (0, 2.15, -.3 + i * .2), "Dark", bevel=.01)
    b.box((.64, .09, .1), (0, 2.2, -.72), "Dark", bevel=.02)
    b.cyl(.075, .13, (.28, 2.24, .5), "Beacon", r2=.055, bevel=.03)
    torso(b, 0, .93, .28)
    for sx in (-1, 1):
        b.tube([(.27 * sx, 1.5, .26), (.3 * sx, 1.26, .02), (.13 * sx, 1.18, -.2)], .06, "Vest")
        b.tube([(.12 * sx, .98, .2), (.13 * sx, 1.0, -.16), (.13 * sx, .68, -.3)], .08, "Jeans")
    wheels = []
    for n, z, r in (("F", -.48, .29), ("B", .72, .24)):
        for sx in (-1, 1):
            w = Part("Wheel%s%s" % (n, "L" if sx < 0 else "R"), (.52 * sx, r, z))
            w.cyl(r, .22, (0, 0, 0), "Rubber", (0, 0, 90), bevel=.05, seg=24)
            w.cyl(r * .55, .24, (0, 0, 0), "Warn", (0, 0, 90))
            for i in range(5):
                a = i * math.tau / 5
                w.cyl(.022, .27, (0, math.cos(a) * r * .36, math.sin(a) * r * .36), "Dark", (0, 0, 90), seg=6, bevel=0)
            wheels.append(w)
    f = Part("Forks", (0, .12, -.82))
    for y in (.12, .5):
        f.box((.78, .09, .06), (0, y, 0), "Dark", bevel=.02)
    for x in (-.3, 0, .3):
        f.box((.04, .5, .04), (x, .42, .0), "Dark", bevel=.01)
    for sx in (-1, 1):
        f.box((.13, .5, .06), (.24 * sx, .24, -.05), "Steel", bevel=.02)
        f.box((.13, .05, 1.1), (.24 * sx, .0, -.58), "Steel", bevel=.02)
    c = Part("Basket", (0, 0, 0))                                        # Gitterkorb hinten
    c.box((1.0, .06, .8), (0, .98, 1.32), "Steel", bevel=.02)
    for y in (1.12, 1.3):
        c.tube([(-.5, y, .94), (.5, y, .94), (.5, y, 1.72), (-.5, y, 1.72)], .02, "Steel", seg=6, closed=True)
    for x in (-.5, 0, .5):
        for z in (.94, 1.72):
            c.tube([(x, .98, z), (x, 1.3, z)], .02, "Steel", seg=6)
    for x in (-.35, .35):
        c.tube([(x, .5, 1.1), (x, .95, 1.6)], .035, "Dark")
    export("forklift", b, f, c, *wheels)


# ---------------------------------------------------------------- Kulissen: Geheimlabor und Raumhafen
def lattice(p, x, z, w, y0, y1, mat, step=1.0):
    """Gitterturm: vier Stiele mit Diagonalen."""
    h = w / 2
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((.1, y1 - y0, .1), (x + sx * h, (y0 + y1) / 2, z + sz * h), mat, bevel=0)
    n = int((y1 - y0) / step)
    for i in range(n):
        a, b, d = y0 + i * step, y0 + (i + 1) * step, 1 if i % 2 else -1
        for s in (-1, 1):
            p.tube([(x - h * d, a, z + h * s), (x + h * d, b, z + h * s)], .03, mat, seg=4)
            p.tube([(x + h * s, a, z - h * d), (x + h * s, b, z + h * d)], .03, mat, seg=4)


def places():
    p = Part("Labwall")                                                  # Laborwand, 2 m breit, 1 m hoch (wird gestreckt)
    p.box((1.94, .86, .16), (0, .5, 0), "LabWhite", bevel=.03)
    p.box((2.0, .14, .3), (0, .07, 0), "Dark", bevel=.02)
    p.box((.12, 1.0, .26), (-1, .5, 0), "Dark", bevel=.02)
    p.box((1.94, .05, .2), (0, .955, 0), "Cyan", bevel=0)
    for sz in (-1, 1):
        p.box((1.5, .07, .02), (0, .62, sz * .085), "Dark", bevel=0)
    export("labwall", p)

    p = Part("Labhall")                                                  # Forschungshalle, 14 m breit
    p.box((14, 4.6, 5), (0, 2.3, 0), "LabWhite", bevel=.12)
    p.box((14.3, .4, 5.3), (0, .2, 0), "Dark", bevel=.05)
    p.box((14.3, .3, 5.3), (0, 4.7, 0), "Dark", bevel=.05)
    for x in (-5.1, 5.1):                                                # Fensterbänder, dahinter Licht
        p.box((3.2, 1.7, .1), (x, 2.6, 2.5), "Dark", bevel=.03)
        for k in range(3):
            p.box((.92, 1.45, .06), (x - 1.02 + k * 1.02, 2.6, 2.56), "Cyan", bevel=0)
        for k, h in ((-1, .55), (.2, .8), (1.1, .5)):                    # Schatten der Leute und Geräte im Fenster
            p.box((.34, h, .03), (x + k, 1.88 + h / 2, 2.61), "Dark", bevel=0)
            p.cyl(.13, .03, (x + k, 1.95 + h, 2.61), "Dark", (90, 0, 0), seg=12, bevel=0)
    p.box((4.2, 3.7, .3), (0, 1.95, 2.5), "Dark", bevel=.05)              # Panzertor
    for sx in (-1, 1):
        p.box((1.75, 3.2, .16), (sx * .9, 1.8, 2.68), "Steel", bevel=.05)
        p.box((1.3, .5, .06), (sx * .9, 2.6, 2.78), "HullTitan", bevel=.03)
        for k in range(5):
            p.box((.2, .34, .04), (sx * (.2 + k * .34), .55, 2.78), "Warn" if k % 2 else "Dark", (0, 0, -28), 0)
        p.cyl(.12, .2, (sx * 2.35, 3.6, 2.6), "Beacon", (90, 0, 0), seg=14)
    p.box((.08, 3.2, .2), (0, 1.8, 2.7), "Red", bevel=0)
    for x in (-5.4, -3.2, 3.4, 5.6):                                     # Dach: Lüfter und Rohre
        p.cyl(.62, .5, (x, 5.05, -.6), "Steel", seg=20)
        p.cyl(.5, .06, (x, 5.32, -.6), "Dark", seg=20, bevel=0)
        p.box((.9, .03, .12), (x, 5.37, -.6), "Steel", (0, x * 40, 0), 0)
    p.tube([(-6.6, 4.9, 1.2), (6.6, 4.9, 1.2), (6.6, 4.9, -1.6)], .14, "Copper", seg=10)
    p.tube([(-6.6, 4.9, 1.6), (6.9, 4.9, 1.6)], .1, "Steel", seg=10)
    p.cyl(1.25, .9, (0, 5.2, -.4), "LabWhite", r2=.9, seg=28)             # Kuppel mit leuchtendem Spalt
    p.cyl(1.0, .16, (0, 5.7, -.4), "Plasma", seg=28, bevel=0)
    p.cyl(.95, .4, (0, 5.95, -.4), "Dark", r2=.3, seg=28)
    export("labhall", p)

    p = Part("Portal")                                                   # Portalring auf einem Podest
    p.cyl(2.6, .35, (0, .17, 0), "Dark", seg=36, bevel=.06)
    p.cyl(2.2, .2, (0, .42, 0), "LabWhite", seg=36, bevel=.05)
    p.ring(2.4, .05, (0, .38, 0), "Cyan", n=40, seg=6)
    p.ring(2.0, .28, (0, 2.9, 0), "HullTitan", (90, 0, 0), 40, 12)
    p.ring(1.7, .07, (0, 2.9, .12), "Cyan", (90, 0, 0), 40, 6)
    p.cyl(1.66, .05, (0, 2.9, 0), "Vortex", (90, 0, 0), seg=36, bevel=0)
    for r in (.5, .95, 1.35):                                            # Wirbel
        p.ring(r, .045, (r * .08, 2.9, .05), "Anti", (90, 0, 0), 30, 5)
    for i in range(8):
        a = i * math.tau / 8 + .2
        p.box((.5, .8, .74), (math.cos(a) * 2.02, 2.9 + math.sin(a) * 2.02, 0), "Dark", (0, 0, math.degrees(a)), .06)
        p.box((.2, .3, .78), (math.cos(a) * 2.1, 2.9 + math.sin(a) * 2.1, 0), "Copper", (0, 0, math.degrees(a)), .03)
    for sx in (-1, 1):
        p.box((.5, 1.9, 1.1), (sx * 2.15, 1.2, 0), "LabWhite", (0, 0, sx * -14), .08)
        p.tube([(sx * 2.3, .4, .5), (sx * 3.0, .15, .8), (sx * 3.4, .12, .2), (sx * 3.6, .12, -1.2)], .13, "Rubber")
    export("portal", p)

    p = Part("Specimen")                                                 # Tank mit Außerirdischem vor leuchtender Rückwand
    p.cyl(1.05, .8, (0, .4, 0), "Dark", seg=28, bevel=.07)
    p.cyl(1.05, .55, (0, 4.0, 0), "Dark", seg=28, bevel=.07)
    p.cyl(.5, .3, (0, 4.4, 0), "Steel", seg=18)
    pts = [(math.cos(math.radians(a)) * .82, math.sin(math.radians(a)) * .82) for a in range(155, 296, 14)]
    pts2 = [(x * .93, y * .93) for x, y in reversed(pts)]
    p.poly(pts + pts2, 2.95, (0, 2.27, 0), "Slime", (90, 0, 0), 0)
    p.cyl(.86, .05, (0, .84, 0), "Slime", seg=24, bevel=0)
    for a in (150, 185, 225, 265, 300):
        p.cyl(.05, 2.95, (math.cos(math.radians(a)) * .95, 2.27, -math.sin(math.radians(a)) * -.95), "Steel", seg=8, bevel=0)
    t = bmesh.new()                                                      # großer Kopf, schmaler Körper
    bmesh.ops.create_uvsphere(t, u_segments=18, v_segments=12, radius=.36)
    for v in t.verts:
        v.co.y *= 1.2
        if v.co.y < 0:
            v.co.x *= 1 + v.co.y * 1.1
            v.co.z *= 1 + v.co.y * 1.1
    p._add(t, "Alien", (0, 2.85, .05), (12, 0, 0))
    for sx in (-1, 1):
        p.cyl(.1, .05, (sx * .15, 2.8, .36), "Cyan", (80, sx * 25, sx * 30), seg=12, bevel=0)
        p.tube([(sx * .16, 2.2, .05), (sx * .36, 1.85, .1), (sx * .3, 1.45, .22)], .05, "Alien", seg=7)
        p.tube([(sx * .1, 1.6, .05), (sx * .17, 1.25, .12), (sx * .13, .95, .02)], .06, "Alien", seg=7)
    p.cyl(.13, .85, (0, 1.95, .05), "Alien", r2=.2, seg=12, bevel=.05)
    p.cyl(.06, .3, (0, 2.45, .05), "Alien", seg=8, bevel=0)
    p.tube([(0, 3.75, 0), (.1, 3.5, .0), (0, 3.25, -.05)], .035, "Rubber", seg=6)
    p.box((.6, .4, .1), (0, .45, 1.03), "LabWhite", bevel=.02)
    p.box((.4, .2, .04), (0, .48, 1.09), "Cyan", bevel=0)
    export("specimen", p)

    p = Part("Console")                                                  # Schaltpult mit Bildschirmen, Blick nach +z
    p.box((2.3, .75, .55), (0, .4, 0), "LabWhite", bevel=.05)
    p.box((2.4, .08, .8), (0, .82, .08), "Dark", (12, 0, 0), .02)
    for i, m in enumerate(("Cyan", "Slime", "Cyan")):
        p.box((.7, .5, .07), (-.77 + i * .77, 1.3, -.12), "Dark", (-12, 0, 0), .02)
        p.box((.6, .4, .03), (-.77 + i * .77, 1.305, -.075), m, (-12, 0, 0), 0)
    for i in range(9):
        p.box((.09, .05, .09), (-.9 + i * .22, .89, .2 + .12 * (i % 2)), ("Red", "Warn", "Cyan")[i % 3], (12, 0, 0), 0)
    export("console", p)

    p = Part("Server")                                                   # Serverschrank
    p.box((1.0, 2.1, .7), (0, 1.05, 0), "Dark", bevel=.04)
    rng = random.Random(3)
    for i in range(8):
        p.box((.84, .17, .04), (0, .3 + i * .22, .36), "HullTitan", bevel=0)
        for k in range(4):
            p.box((.05, .05, .02), (-.3 + k * .1, .3 + i * .22, .39), rng.choice(("Cyan", "Slime", "Beacon")), bevel=0)
    export("server", p)

    p = Part("Robotarm")
    p.cyl(.75, .4, (0, .2, 0), "Dark", seg=24)
    p.cyl(.5, .6, (0, .65, 0), "Orange", seg=24)
    p.box((.42, 2.2, .5), (0, 1.9, -.25), "Orange", (-14, 0, 0), .08)
    p.cyl(.36, .6, (0, 2.95, -.5), "Dark", (0, 0, 90), seg=20)
    p.box((.34, .4, 2.0), (0, 3.15, .45), "Orange", (12, 0, 0), .07)
    p.cyl(.24, .46, (0, 2.95, 1.42), "Dark", (0, 0, 90), seg=16)
    p.cyl(.12, .6, (0, 2.6, 1.45), "Steel", seg=12)
    for sx in (-1, 1):
        p.box((.07, .45, .14), (sx * .15, 2.12, 1.45), "Steel", (0, 0, sx * 10), .02)
    p.tube([(.25, .9, -.1), (.36, 1.9, -.5), (.3, 3.0, -.7), (.24, 3.4, .2)], .05, "Rubber", seg=7)
    export("robotarm", p)

    # ---- Raumhafen
    p = Part("Portwall")                                                 # 2 m breit, 1 m hoch
    p.box((1.96, .84, .12), (0, .5, 0), "Hull", bevel=.02)
    p.box((1.97, .2, .14), (0, .66, 0), "HullOrange", bevel=0)
    p.box((2.0, .12, .3), (0, .06, 0), "Dark", bevel=.02)
    p.box((.12, 1.0, .22), (-1, .5, 0), "Steel", bevel=.02)
    p.box((.14, .06, .24), (-1, 1.02, 0), "Lamp", bevel=0)
    export("portwall", p)

    p = Part("Tower")                                                    # Kontrollturm
    p.box((4.6, 1.8, 3.6), (0, .9, 0), "Hull", bevel=.1)
    for k in range(4):
        p.box((.8, .7, .06), (-1.5 + k, 1.05, 1.81), "Glass", bevel=0)
    p.cyl(1.15, 7.0, (0, 4.8, 0), "Hull", r2=.85, seg=28, bevel=.04)
    for y in (3.4, 5.6):
        p.cyl(1.12 - (y - 3.4) * .045, .3, (0, y, 0), "HullOrange", seg=28, bevel=0)
    p.cyl(1.2, .7, (0, 8.4, 0), "Dark", r2=2.0, seg=16)
    p.cyl(1.95, 1.3, (0, 9.4, 0), "Glass", r2=2.35, seg=16, bevel=0)
    for i in range(16):
        a = (i + .0) * math.tau / 16
        p.tube([(math.cos(a) * 1.98, 8.75, math.sin(a) * 1.98), (math.cos(a) * 2.38, 10.05, math.sin(a) * 2.38)], .05, "Dark", seg=5)
    p.cyl(2.5, .25, (0, 10.15, 0), "Hull", seg=16, bevel=.05)
    p.cyl(1.0, .4, (0, 10.45, 0), "Dark", seg=16)
    p.box((1.7, .5, .12), (.2, 11.0, 0), "HullOrange", (0, 35, 0), .03)
    p.cyl(.05, 1.8, (-.6, 11.4, 0), "Steel", seg=6, bevel=0)
    p.cyl(.13, .2, (-.6, 12.3, 0), "Beacon", seg=10)
    export("tower", p)

    p = Part("Shuttle")                                                  # Raumfähre auf der Rampe, daneben der Startturm
    p.box((8.4, .7, 6.0), (-.6, .35, 0), "Dark", bevel=.1)
    p.box((8.5, .16, 6.1), (-.6, .5, 0), "Warn", bevel=0)
    p.cyl(.98, 8.0, (0, 5.4, -.6), "HullOrange", seg=32, bevel=.05)       # Außentank
    p.cyl(.98, 1.9, (0, 10.3, -.6), "HullOrange", r2=.1, seg=32, bevel=.04)
    for sx in (-1, 1):                                                   # Feststoffraketen
        p.cyl(.44, 7.6, (sx * 1.45, 5.0, -.6), "Hull", seg=22, bevel=.03)
        p.cyl(.44, .9, (sx * 1.45, 9.25, -.6), "Hull", r2=.06, seg=22, bevel=.02)
        p.cyl(.46, .25, (sx * 1.45, 7.7, -.6), "Dark", seg=22, bevel=0)
        p.cyl(.5, .5, (sx * 1.45, 1.0, -.6), "Dark", r2=.36, seg=22)
    p.cyl(.68, 4.8, (0, 4.7, .95), "Hull", seg=24, bevel=.05)             # Fähre
    p.cyl(.68, 1.5, (0, 7.85, .95), "Hull", r2=.22, seg=24, bevel=.05)
    p.cyl(.24, .2, (0, 8.65, .95), "Dark", r2=.1, seg=16)
    p.box((.62, .3, .1), (0, 7.75, 1.42), "Glass", (-18, 0, 0), .03)
    for sx in (-1, 1):
        p.poly([(0, 0), (sx * 1.75, 0), (sx * 1.75, .5), (sx * .75, 2.4), (0, 3.6)][::sx], .13, (sx * .55, 2.2, .85), "Hull", bevel=.03)
        p.box((1.6, .22, .16), (sx * 1.45, 2.25, .85), "Dark", bevel=.02)
        p.cyl(.24, .7, (sx * .34, 2.3, 1.35), "Hull", r2=.18, seg=14)
    p.poly([(0, 0), (1.35, -.25), (1.35, .45), (.0, 1.9)], .12, (0, 2.5, 1.55), "Hull", (0, -90, 0), .03)
    for x, z in ((0, 1.25), (-.3, .8), (.3, .8)):
        p.cyl(.27, .55, (x, 1.95, z), "Steel", r2=.14, seg=16)
    lattice(p, -3.6, -.4, 1.3, .7, 12.7, "Red")
    for y in (3.4, 5.8, 8.2, 10.6):
        p.box((1.5, .08, 1.5), (-3.6, y, -.4), "Dark", bevel=0)
    for y, l in ((8.3, 2.4), (5.9, 2.2)):
        p.box((l, .3, .5), (-3.0 + l / 2, y, -.2), "Steel", bevel=.03)
    p.box((.2, .2, 2.4), (-3.6, 12.8, .4), "Red", bevel=.02)
    p.cyl(.12, .3, (-3.6, 13.1, -.4), "Beacon", seg=10)
    export("shuttle", p)

    p = Part("Hangar")                                                   # Tonnendach, offenes Tor nach +z mit Licht
    out, inn = arc(3.6, 0, 180, 22), arc(3.35, 180, 0, 22)
    p.poly(out + inn, 6.0, (0, .3, 0), "Hull", bevel=0)
    for z in (-2.9, -1.45, 0, 1.45, 2.95):
        p.poly(arc(3.72, 0, 180, 22) + arc(3.55, 180, 0, 22), .22, (0, .3, z), "HullOrange", bevel=0)
    p.poly(arc(3.4, 0, 180, 22), .15, (0, .3, -2.8), "Dark", bevel=0)
    p.box((7.6, .3, 6.4), (0, .15, 0), "Dark", bevel=.04)
    for x in (-1.8, 0, 1.8):
        p.box((.3, .08, 4.6), (x, 3.0 - abs(x) * .35, 0), "Lamp", bevel=0)
    p.cyl(.75, 3.4, (0, 1.35, .4), "Hull", (90, 0, 0), r2=.35, seg=22, bevel=.05)  # kleines Raumschiff
    p.poly([(-2.1, 0), (2.1, 0), (.5, 2.0), (-.5, 2.0)], .12, (0, 1.15, -.9), "HullOrange", (90, 0, 0), .03)
    p.box((.6, .3, .8), (0, 1.85, .8), "Glass", bevel=.1)
    export("hangar", p)


os.makedirs(OUT, exist_ok=True)
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
if "--nur-kulissen" in sys.argv: # schnelle Probe, lässt die Arbeitsdatei in Ruhe
    places()
    sys.exit()
truck(); press(); shop(); scrap(); decor(); extra(); late(); early(); places()
# Für die Arbeitsdatei nebeneinander aufstellen (nur per Sammlung, Exporte sind schon fertig)
x = 0.0
for c in bpy.context.scene.collection.children:
    if not c.objects:
        continue
    w = max(o.dimensions.x for o in c.objects) + 1.0
    for o in c.objects:
        o.location.x += x + w / 2
    x += w
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "art", "moneyinc_modelle.blend"))
print("FERTIG")
