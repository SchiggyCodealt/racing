"""preview.py: quick pictures of a Model with Cycles (four cores, no graphics card), for judging shapes while modelling.
	shoot(model, {"front34": VIEWS["front34"], ...}, "/tmp/car/p", size=(960, 540), spp=24, clay=False)"""
import math
import os
import numpy as np
import lib
from lib import *

VIEWS = {
	# name: (camera, target, vertical field of view)
	"front34": ((4.2, 1.7, 5.2), (0, 0.5, 0.25), 32), "rear34": ((-4.2, 2.0, -5.2), (0, 0.55, -0.25), 32),
	"side": ((9.0, 0.9, 0.0), (0, 0.55, 0.05), 26), "front": ((0, 0.9, 9.0), (0, 0.55, 0), 18), "rear": ((0, 1.2, -9.0), (0, 0.6, 0), 18),
	"top": ((0.0, 12.0, 0.0), (0, 0, 0), 14), "low": ((2.6, 0.5, 4.6), (0.1, 0.45, 0.4), 40),
	"cockpit": ((1.5, 1.75, 1.5), (0, 0.62, -0.1), 40), "wheel": ((2.6, 0.7, 2.7), (0.9, 0.4, 1.45), 22), "chase": ((0, 3.4, -9.0), (0, 1.0, 6.0), 58),
	"eye": ((0, .945, -.425), (0, .80, .30), 62), "eyedown": ((0, .945, -.425), (0, .55, .10), 62), "ck": ((.55, 1.25, -.75), (0, .62, .15), 45), "over": ((0, 1.9, -.9), (0, .45, .0), 45),
	"nose": ((1.1, 0.95, 4.3), (0.35, 0.4, 2.0), 34), "tail": ((-1.3, 0.9, -4.3), (-0.2, 0.55, -2.0), 36), "rwheel": ((2.7, 0.75, -2.6), (0.95, 0.45, -1.42), 24),
}
COL = {PAINT: (0.62, 0.02, 0.03), ACCENT: (0.012, 0.012, 0.014), STRIPE: (0.85, 0.85, 0.83)}
# kind: roughness, metallic, coat
LOOK = {PAINT: (0.35, 0.1, 1), ACCENT: (0.35, 0.1, 1), STRIPE: (0.4, 0, 1), GLOSS: (0.25, 0, 0.6), MATTE: (0.8, 0, 0), METAL: (0.22, 1, 0),
	CARBON: (0.3, 0.2, 0.7), DARK_GLASS: (0.05, 0.6, 0), HEAD: (0.2, 0, 0), TAIL: (0.3, 0, 0), TYRE: (0.8, 0, 0), FABRIC: (0.95, 0, 0), SATIN: (0.45, 0.3, 0),
	BRUSHED: (0.35, 1, 0), DISC: (0.35, 0.9, 0), REFLECTOR: (0.1, 1, 0), DISPLAY: (0.1, 0, 0), DECAL: (0.4, 0, 0), MIRROR: (0.02, 1, 0),
	SCREEN: (0.02, 0, 0), LENS: (0.02, 0, 0), GRILLE: (0.6, 0.3, 0), VISOR: (0.04, 0.8, 0)}


def _mat(kind, clay):
	import bpy
	m = bpy.data.materials.new(KIND_NAMES[kind])
	m.use_nodes = True
	nt = m.node_tree
	b = nt.nodes["Principled BSDF"]
	r, me, coat = LOOK[kind]
	if clay:
		b.inputs["Base Color"].default_value = (0.5, 0.5, 0.52, 1)
		b.inputs["Roughness"].default_value = 0.3
		return m
	b.inputs["Roughness"].default_value = r
	b.inputs["Metallic"].default_value = me
	b.inputs["Coat Weight"].default_value = coat
	b.inputs["Coat Roughness"].default_value = 0.02
	if kind in COL:
		b.inputs["Base Color"].default_value = COL[kind] + (1,)
	else:
		at = nt.nodes.new("ShaderNodeAttribute")
		at.attribute_name = "Col"
		nt.links.new(at.outputs["Color"], b.inputs["Base Color"])
	if kind in (SCREEN, LENS):
		b.inputs["Transmission Weight"].default_value = 1.0
		b.inputs["IOR"].default_value = 1.05
		b.inputs["Base Color"].default_value = (0.95, 0.97, 1, 1) if kind == LENS else (0.55, 0.62, 0.7, 1)
	if kind == HEAD:
		b.inputs["Emission Color"].default_value = (1, 0.95, 0.85, 1)
		b.inputs["Emission Strength"].default_value = 3
	if kind == TAIL:
		b.inputs["Emission Color"].default_value = (1, 0.01, 0.01, 1)
		b.inputs["Emission Strength"].default_value = 2
	return m


def setup(size, spp, hdri):
	import bpy
	bpy.ops.wm.read_factory_settings(use_empty=True)
	sc = bpy.context.scene
	sc.render.engine = "CYCLES"
	sc.cycles.device = "CPU"
	sc.cycles.samples = spp
	sc.cycles.use_denoising = True
	sc.cycles.max_bounces = 5
	sc.cycles.transparent_max_bounces = 6
	sc.render.threads_mode = "FIXED"
	sc.render.threads = 4
	sc.render.resolution_x, sc.render.resolution_y = size
	sc.view_settings.view_transform = "Standard"
	sc.view_settings.exposure = -0.7
	w = bpy.data.worlds.new("w")
	sc.world = w
	w.use_nodes = True
	nt = w.node_tree
	bg = nt.nodes["Background"]
	if hdri and os.path.exists(hdri):
		e = nt.nodes.new("ShaderNodeTexEnvironment")
		e.image = bpy.data.images.load(hdri)
		mp = nt.nodes.new("ShaderNodeMapping")
		tc = nt.nodes.new("ShaderNodeTexCoord")
		mp.inputs["Rotation"].default_value = (math.pi / 2, 0, 1.0)
		nt.links.new(tc.outputs["Generated"], mp.inputs["Vector"])
		nt.links.new(mp.outputs["Vector"], e.inputs["Vector"])
		nt.links.new(e.outputs["Color"], bg.inputs["Color"])
	else:
		bg.inputs["Color"].default_value = (0.5, 0.65, 0.9, 1)
	return sc


def shoot(model, views, out, size=(960, 540), spp=24, clay=False, hdri=None, only=None, sun=3.0):
	import bpy
	from mathutils import Matrix, Vector
	import os
	sc = setup(size, spp, hdri or os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/real/sky/riviera.hdr"))
	by = {}
	for p in model.parts:
		if only and not any(p.name.startswith(o) for o in only):
			continue
		by.setdefault(p.kind, []).append(p)
	for kind, ps in by.items():
		q = merge(ps)
		if q is None:
			continue
		C = q.C if q.C is not None else np.concatenate([np.tile(p.col, (len(p.P), 1)) for p in ps])
		me = bpy.data.meshes.new("k%d" % kind)
		me.from_pydata(q.P.tolist(), [], q.T.tolist())
		me.update()
		at = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
		at.data.foreach_set("color", np.c_[C, np.ones(len(C))].ravel().astype(np.float32))
		me.shade_smooth()
		me.normals_split_custom_set_from_vertices(q.N.tolist())
		me.materials.append(_mat(kind, clay))
		sc.collection.objects.link(bpy.data.objects.new(me.name, me))
	# the ground
	me = bpy.data.meshes.new("g")
	s = 60
	me.from_pydata([(-s, 0, -s), (-s, 0, s), (s, 0, s), (s, 0, -s)], [], [(0, 1, 2, 3)])
	g = bpy.data.materials.new("ground")
	g.use_nodes = True
	b = g.node_tree.nodes["Principled BSDF"]
	b.inputs["Base Color"].default_value = (0.09, 0.09, 0.095, 1)
	b.inputs["Roughness"].default_value = 0.85
	me.materials.append(g)
	sc.collection.objects.link(bpy.data.objects.new("g", me))
	if sun:
		l = bpy.data.lights.new("sun", "SUN")
		l.energy = sun
		l.angle = 0.01
		l.color = (1, 0.95, 0.87)
		o = bpy.data.objects.new("sun", l)
		o.matrix_world = Matrix(np.r_[np.c_[lib.frame(norm(np.array([0.55, 0.9, 0.5]))), np.zeros(3)], [[0, 0, 0, 1]]].tolist())
		sc.collection.objects.link(o)
	cam = bpy.data.cameras.new("c")
	co = bpy.data.objects.new("c", cam)
	cam.clip_start = 0.02
	sc.collection.objects.link(co)
	sc.camera = co
	files = []
	for nm, v in views.items():
		v = VIEWS[v] if isinstance(v, str) else v
		c, t, fov = np.array(v[0], float), np.array(v[1], float), v[2]
		up = (1, 0, 0) if nm.startswith("top") else (0, 1, 0)
		F = lib.frame(c - t, up)
		co.matrix_world = Matrix(np.r_[np.c_[F, c], [[0, 0, 0, 1]]].tolist())
		cam.sensor_fit = "VERTICAL"
		cam.angle = math.radians(fov)
		sc.render.filepath = "%s_%s.png" % (out, nm)
		bpy.ops.render.render(write_still=True)
		files.append(sc.render.filepath)
	return files


def sheet_of(files, out, cols=2):
	from PIL import Image
	ims = [Image.open(f).convert("RGB") for f in files]
	w, h = ims[0].size
	rows = (len(ims) + cols - 1) // cols
	o = Image.new("RGB", (w * cols, h * rows))
	for i, im in enumerate(ims):
		o.paste(im, ((i % cols) * w, (i // cols) * h))
	o.save(out)
