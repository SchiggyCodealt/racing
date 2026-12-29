"""bake.py: from a Model to the numbers Godot loads: vertices put together, baked ambient occlusion, the index lists of
the levels of detail's parts, the side view for the menu's silhouette, the rig. tools/real/car/pack_car.gd turns
the folder it writes into assets/real/cars/<car>.res."""
import json
import math
import os
import numpy as np
from lib import *

SPINS = range(SPIN0, SPIN0 + 4)


def rays(n):
	"""n directions over the hemisphere about +z, more towards its top."""
	i = np.arange(n) + .5
	r = np.sqrt(i / n)
	a = i * 2.399963
	return np.stack([r * np.cos(a), r * np.sin(a), np.sqrt(1 - r * r)], 1)


def occlusion(P, N, parts, n=56, far=.9):
	from embreex import rtcore_scene as rtcs
	from embreex.mesh_construction import TriangleMesh
	V = np.concatenate([p.P[p.T] for p in parts]).astype(np.float32)
	sc = rtcs.EmbreeScene()
	TriangleMesh(sc, V)
	D = rays(n)
	X = np.where(np.abs(N[:, 1:2]) < .9, [[0, 1.0, 0]], [[1.0, 0, 0]])
	T = norm(np.cross(X, N))
	B = np.cross(N, T)
	o = (P + N * .0022).astype(np.float32)
	occ = np.zeros(len(P))
	for d in D:
		w = (T * d[0] + B * d[1] + N * d[2]).astype(np.float32)
		t = sc.run(o, w, query="DISTANCE")
		t = np.where(np.isfinite(t) & (t < 1e6) & (t > 0), t, 1e6)
		occ += np.clip(1 - t / far, 0, 1) ** .7
	return 1 - occ / n


FAR, FARTHER = 8, 16 # Part.lod: only in the coarse levels (from about 15 m; from about 30 m)


FAR_SKIP = ("small", "switch", "pedal", "arm", "hub", "swheel.button", "swheel.knob", "body.lip", "body.louvre", "body.gill", "shell.gap", "wing.bolt", "wing.foot", "window.seal", "window.catch", "window.slider", "screen.seal", "lamp.barrel",
	"lamp.unit", "exhaust.ring", "wiper", "dash.dial", "dash.label", "kit.cable", "kit.pipe", "kit.plug", "driver.buckle", "driver.adjuster", "helmet.vent", "helmet.pivot", "helmet.post", "cage.pad", "cage.foot", "seat.mount", "engine.bolt")


def coarse(model, skins, wheels=None, want=9500, less=3700, skip=(), given=("body.skin",), weight=None, source=None):
	"""The whole car from about 15 m on: skins(bit, kw) gives its big skins, cut again with surf.trim(**kw) (instead of the parts named in
	`given`); wheels: (WHEELS, rally.far_wheel's options) or None (thinned like the rest); all other parts through far()."""
	if wheels:
		import rally
		skip = (*skip, "wheel")
	for bit, k in ((FAR, 1.0), (FARTHER, 2.4)):
		for p in skins(bit, dict(flange=None, tol=.0025 * k, hmin=.03 * k, hmax=.24 * k, edge_tol=.002 * k, edge_hmax=.14 * k)):
			model.add(p, lod=bit)
		for i, (q, r, w, f) in enumerate(wheels[0] if wheels else ()):
			rally.far_wheel(model, np.array(q), r, w, i, r * .68, bit, seg=22 if bit == FAR else 14, **wheels[1])
	far(model, want, less, (*FAR_SKIP, *skip), {**dict.fromkeys(("dash", "seat", "cabin", "door", "swheel", "driver", "under", "well", "tub", "kit", "shell", "floor.tub"), .35), "helmet": .7, "cage": .5, "roll": 1.1, **(weight or {})}, given, source)


def far(model, want=9000, less=3200, skip=(), weight=None, given=(), source=None):
	"""Adds the parts of the coarse levels to the model: every part of some size thinned by itself, so none of them vanishes, as wheels and
	lamps do when the whole car is simplified at once. skip: names left out; weight: {name: how important}; given: names the
	car brings its own coarse parts for (lod FAR and FARTHER). source: other parts to thin (a light model's) than the model's own.
	pack_car.gd takes them with extra={"small": True}."""
	parts = []
	for p in source or model.parts:
		if p.kind in GLASS_KINDS or p.lod & (1 | FAR | FARTHER) or p.name.startswith(tuple(skip) + tuple(given) + ("\0",)):
			continue
		if np.linalg.norm(p.P.max(0) - p.P.min(0)) < .07:
			continue
		parts.append(p)
	def size(p):
		a = np.linalg.norm(np.cross(p.P[p.T[:, 1]] - p.P[p.T[:, 0]], p.P[p.T[:, 2]] - p.P[p.T[:, 0]]), axis=1).sum() / 2
		w = 1.0
		for k, v in (weight or {}).items():
			if p.name.startswith(k):
				w = v
		return w * math.sqrt(a)
	S = np.array([size(p) for p in parts])
	N = np.array([len(p.T) for p in parts])
	for bit, n in ((FAR, want), (FARTHER, less)):
		n = n - sum(len(p.T) for p in model.parts if p.lod & bit)
		lo, hi = 1.0, 1e5
		for _ in range(40):
			k = math.sqrt(lo * hi)
			if np.minimum(np.maximum(S * k, 8), N).sum() > n:
				hi = k
			else:
				lo = k
		for p, s in zip(parts, S):
			q = decimate(p, int(max(8, s * lo)), 55.0)
			q = q.copy() if q is p else q
			if q.bone2 != p.bone2 or p.w2 is not None: # (a blended part keeps one bone)
				q.bone2, q.w2 = -1, None
			q.C, q.col = None, (p.col if p.C is None else p.C.mean(0))
			q.tex, q.UV = False, np.zeros((len(q.P), 2))
			q.lod = bit
			if len(q.T):
				model.parts.append(q)


def join(parts):
	"""All parts in one set of arrays (bones two a vertex)."""
	P, N, C, K, UV, B, W, T, L = [], [], [], [], [], [], [], [], []
	off = 0
	for p in parts:
		n = len(p.P)
		P.append(p.P)
		N.append(norm(p.N))
		C.append(p.C if p.C is not None else np.tile(p.col, (n, 1)))
		K.append(np.full(n, p.kind))
		UV.append(p.UV if p.tex or p.kind in (DISPLAY, GRILLE) else np.zeros((n, 2)))
		w = np.ones(n) if p.w2 is None else 1 - p.w2
		B.append(np.tile([p.bone, max(p.bone2, 0)], (n, 1)))
		W.append(np.stack([w, 1 - w], 1))
		T.append(p.T + off)
		L.append(np.full(len(p.T), p.lod))
		off += n
	return [np.concatenate(q) for q in (P, N, C, K, UV, B, W, T, L)]


def dedupe(A):
	P, N, C, K, UV, B, W, T, L = A
	v_lod = np.zeros(len(P))
	v_lod[T.ravel()] = np.repeat(L & 28, 3) # (the coarse levels keep corners of their own)
	key = np.concatenate([np.round(P * 20000), np.round(N * 200), np.round(C * 400), K[:, None], np.round(UV * 8192), B, np.round(W * 200), v_lod[:, None]], 1).astype(np.int64)
	_, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
	inv = inv.reshape(-1)
	T = inv[T]
	ok = (T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])
	# (keep the parts together: the order of first use)
	order = np.argsort(first)
	rank = np.empty(len(order), int)
	rank[order] = np.arange(len(order))
	f = first[order]
	return [P[f], N[f], C[f], K[f], UV[f], B[f], W[f], rank[T[ok]], L[ok]]


def soften(ao, T, k, rounds):
	"""The occlusion of the vertices k evened out along the triangles' edges (light paint shows every grain of it)."""
	E = np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]])
	E = E[k[E[:, 0]] & k[E[:, 1]]]
	E = np.concatenate([E, E[:, ::-1]])
	n = np.bincount(E[:, 0], minlength=len(ao))
	for _ in range(rounds):
		s = np.bincount(E[:, 0], ao[E[:, 1]], minlength=len(ao))
		ao = np.where(n > 0, (ao + s) / (1 + n), ao)
	return ao


def save(model, out, rig=None, extra=None, fleet=None, low=None, grain=56, even=0):
	"""Writes car.bin and car.json. low: a Model of its own for low graphics (else pack_car.gd thins the full one);
	grain: rays a vertex for the occlusion; even: how often it is evened out over the paint."""
	os.makedirs(out, exist_ok=True)
	head = {"sets": {}, "rig": _plain(rig or {}), **_plain(extra or {})}
	f = open(os.path.join(out, "car.bin"), "wb")

	def put(a, t):
		at = f.tell()
		f.write(np.ascontiguousarray(a, t).tobytes())
		return [at, int(np.asarray(a).size)]
	opaque = [p for p in model.parts if p.kind not in GLASS_KINDS]
	glass = [p for p in model.parts if p.kind in GLASS_KINDS]
	light = [p for p in low.parts if p.kind not in GLASS_KINDS] if low else []
	for name, parts in (("opaque", opaque), ("glass", glass), ("light", light)):
		if not parts:
			continue
		A = dedupe(join(parts))
		P, N, C, K, UV, B, W, T, L = A
		ao = np.ones(len(P))
		if name != "glass":
			seen = [p for p in parts if not p.lod & 4] # (without the stand-ins, lib.stand_in: they lie where the fine parts do, so they neither darken nor are darkened)
			b0 = B[:, 0]
			stand = np.zeros(len(P), bool)
			if len(seen) < len(parts):
				stand[np.unique(T[(L & 4) > 0])] = True
			v_lod = np.zeros(len(P), int)
			np.bitwise_or.at(v_lod, T.ravel(), np.repeat(L, 3))
			for bit in (0, FAR, FARTHER): # (each set of levels sees only itself)
				of = (lambda q: q & (FAR | FARTHER) == 0) if bit == 0 else (lambda q, bit=bit: q & bit > 0)
				mine = of(v_lod) & ~stand
				if not mine.any():
					continue
				still = [p for p in seen if of(p.lod)]
				k = mine & ~np.isin(b0, list(SPINS))
				# what stands still sees everything; a wheel sees only itself (it turns)
				ao[k] = occlusion(P[k], N[k], still, n=grain if bit == 0 else 32)
				if even and bit == 0:
					ao = soften(ao, T, K <= STRIPE, even)
				for s in SPINS:
					k = mine & (b0 == s)
					if k.any():
						ao[k] = occlusion(P[k], N[k], [p for p in still if p.bone == s], far=.5) * .92
			ao[stand] = .8
		head["sets"][name] = {"n": len(P), "tris": len(T), "pos": put(P, "f4"), "nor": put(N, "f4"), "col": put(np.clip(np.c_[C, ao], 0, 1), "f4"),
			"kind": put(K, "f4"), "uv": put(UV, "f4"), "bones": put(B, "i4"), "weights": put(W, "f4"), "idx": put(T, "i4"), "lod": put(L, "i4")}
		print(name, len(P), "vertices", len(T), "triangles")
	for name, g in (fleet or {}).items():
		head["sets"][name] = {"n": len(g.P), "tris": len(g.T), "pos": put(g.P, "f4"), "nor": put(g.N, "f4"), "idx": put(g.T, "i4")}
		print(name, len(g.T), "triangles")
	f.close()
	json.dump(head, open(os.path.join(out, "car.json"), "w"), indent=1)


def _plain(o):
	if isinstance(o, dict):
		return {k: _plain(v) for k, v in o.items()}
	if isinstance(o, (list, tuple)):
		return [_plain(v) for v in o]
	if isinstance(o, np.ndarray):
		return [_plain(v) for v in o.tolist()]
	if isinstance(o, np.generic):
		return o.item()
	return o


def silhouette(model, names=None, kinds=None, res=.004, eps=.006, skip=()):
	"""The side view of some parts as polygons [(z, y)]: their shadow from the left, simplified."""
	import shapely
	from shapely.geometry import Polygon
	from shapely.ops import unary_union
	t = []
	for p in model.parts:
		if (names and not any(p.name.startswith(n) for n in names)) or (kinds and p.kind not in kinds) or any(p.name.startswith(n) for n in skip):
			continue
		q = p.P[p.T][:, :, [2, 1]]
		a = np.abs(np.cross(np.c_[q[:, 1] - q[:, 0], np.zeros(len(q))], np.c_[q[:, 2] - q[:, 0], np.zeros(len(q))])[:, 2])
		t.append(q[a > 1e-7])
	t = np.concatenate(t)
	u = unary_union(shapely.buffer(shapely.polygons(t), .0015)).buffer(.004).buffer(-.004).simplify(eps)
	g = list(u.geoms) if hasattr(u, "geoms") else [u]
	return [np.round(np.array(q.exterior.coords)[:-1], 3) for q in g if q.area > .002]
