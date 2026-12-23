"""Schriftzug für Steam: blender --background --factory-startup --python art/build_logo.py  ->  steam/logo.png"""
import bpy, math, os
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = bpy.utils.system_resource("DATAFILES")
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
font = bpy.data.fonts.load(os.path.join(DATA, "fonts", "Inter.woff2"))


def mat(name, col, metal, rough):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    return m


def text(body, size, y, front, side, tilt):
    for depth, off, m, z in ((.10, .034, front, .12), (.16, .085, side, -.02)):  # vorn Metall, dahinter dunkler Rand
        c = bpy.data.curves.new(body, "FONT")
        c.body, c.font, c.size, c.align_x, c.align_y = body, font, size, "CENTER", "CENTER"
        c.extrude, c.offset, c.bevel_depth, c.bevel_resolution = depth, off * size * .55, .022, 3
        c.space_character = 1.08
        c.materials.append(m)
        o = bpy.data.objects.new(body, c)
        o.location, o.rotation_euler = (0, y, z), (0, 0, math.radians(tilt))
        sc.collection.objects.link(o)


gold = mat("Gold", (1.0, .52, .06), .9, .24)
steel = mat("Steel", (.75, .80, .86), .9, .3)
dark = mat("Dark", (.03, .035, .05), .3, .45)
text("MONEY", 2.0, .62, gold, dark, 2)
text("INC", 1.35, -.92, steel, dark, 2)
w = bpy.data.worlds.new("W")
sc.world = w
w.use_nodes = True
env = w.node_tree.nodes.new("ShaderNodeTexEnvironment")
env.image = bpy.data.images.load(os.path.join(DATA, "studiolights", "world", "sunset.exr"))
bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
w.node_tree.links.new(env.outputs[0], bg.inputs[0])
bg.inputs[1].default_value = 1.2
for loc, e, s in (((-4, 5, 7), 900, 5), ((5, -3, 6), 350, 4)):
    l = bpy.data.lights.new("L", "AREA")
    l.energy, l.size = e, s
    o = bpy.data.objects.new("L", l)
    o.location = loc
    o.rotation_euler = (-o.location).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(o)
cam = bpy.data.cameras.new("C")
cam.type, cam.ortho_scale = "ORTHO", 9.6
co = bpy.data.objects.new("C", cam)
co.location, co.rotation_euler = (0, -1.6, 12), (math.radians(7.6), 0, 0)
sc.collection.objects.link(co)
sc.camera = co
sc.render.engine = "CYCLES"
sc.cycles.samples = 96
sc.cycles.use_denoising = True
sc.render.film_transparent = True
sc.view_settings.view_transform = "Standard"
sc.render.resolution_x, sc.render.resolution_y = 1920, 960
sc.render.filepath = os.path.join(ROOT, "dev", "shots", "key", "logo_roh.png")
bpy.ops.render.render(write_still=True)
print("FERTIG")
