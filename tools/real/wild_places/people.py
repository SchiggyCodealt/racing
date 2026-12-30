"""people.py (v8.2): the people of the wild tracks, dressed for cold, sand and rain: tools/real/life's bodies, clips and pictures with
other clothes.
  /opt/bpyenv/bin/python tools/real/wild_places/people.py /tmp/places/people [meshes] [bones] [far] [sheet]
  godot --headless --path . --script res://tools/real/wild_places/pack_people.gd -- /tmp/places/people
-> assets/real/models/wild/people/: kit.json (as assets/real/models/life/kit.json; `dir` says where a look's meshes are), bones.res,
far_parts.png, far_shape.png, <look>_<0|1>.res. The first 20 looks are those of v8.0, their meshes are not made again.
"""
import json, os, sys
OUT = sys.argv[1] if len(sys.argv) > 1 else '/tmp/places/people'
WHAT = sys.argv[2:] or ['meshes', 'bones', 'far']
sys.argv = [sys.argv[0], OUT]
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE + '/../life')
import numpy as np
import bake, clips
from body import *
from looks import LOOKS as OLD, P, Cloth, _near_rim, _skirt, ball, dress, solid, tube, vnormals

clips.CLIPS.update(clips.MORE)
clips.NAMES[:] = list(clips.CLIPS)
RES = bake.REPO + '/assets/real/models/wild/people/'
man, woman = dict(sex='male', race='caucasian'), dict(sex='female', race='caucasian')
cold = dict(top='overall', bottom='trousers', hair='short', jacket=0.030, beanie=True, scarf=True, gloves=True)
robe = dict(top='shirt', sleeve=1.9, bottom='trousers', hair='short', robe=True)
rain = dict(top='overall', bottom='trousers', hair='short', poncho=True)
NEW = [
    dict(man, id='c_parka', height=1.80, weight=0.0, muscle=0.2, **cold),
    dict(man, id='c_pom', height=1.76, weight=-0.2, muscle=0.0, **dict(cold, pom=True, jacket=0.024)),
    dict(man, id='c_hood', height=1.84, weight=-0.1, muscle=0.2, **dict(cold, beanie=False, hood=True)),
    dict(man, id='c_old', height=1.74, old=0.6, weight=0.5, muscle=-0.2, **dict(cold, scarf=False, fur=True)),
    dict(woman, id='c_long', height=1.68, weight=-0.2, muscle=0.0, cup=0.1, **dict(cold, hair='long', pom=True, coat=0.62)),
    dict(woman, id='c_wool', height=1.65, old=0.3, weight=0.2, muscle=0.0, cup=0.2, **dict(cold, hair='bob')),
    dict(woman, id='c_fhood', height=1.70, weight=-0.1, muscle=0.0, cup=0.1, **dict(cold, beanie=False, hood=True, coat=0.40)),
    dict(man, id='c_child', height=1.36, child=1.0, **dict(cold, pom=True)),
    dict(man, id='c_marshal', height=1.79, old=0.3, weight=0.2, muscle=0.0, stripes=True, **dict(cold, jacket=0.020)),
    dict(man, id='c_photo', height=1.81, old=0.2, weight=0.1, muscle=0.0, camera=True, **dict(cold, hood=False)),
    dict(man, id='r_thobe', height=1.77, race2='african', weight=0.1, muscle=0.0, **dict(robe, scarf_over=True)),
    dict(man, id='r_turban', height=1.79, old=0.3, weight=-0.2, muscle=0.1, **dict(robe, turban=True)),
    dict(man, id='r_elder', height=1.71, old=0.75, weight=0.3, muscle=-0.3, **dict(robe, turban=True, jacket=0.020, short=True)),
    dict(woman, id='r_veil', height=1.65, weight=0.0, muscle=0.0, cup=0.2, **dict(robe, hijab=True)),
    dict(woman, id='r_veil2', height=1.60, old=0.5, weight=0.4, muscle=0.0, cup=0.3, **dict(robe, hijab=True)),
    dict(man, id='p_cape', height=1.76, weight=-0.1, muscle=0.0, **dict(rain, hood=True)),
    dict(man, id='p_cap', height=1.70, race2='asian', weight=-0.2, muscle=0.0, **dict(rain, hat='cap')),
    dict(woman, id='p_fcape', height=1.62, race2='asian', weight=-0.2, muscle=0.0, **dict(rain, hood=True)),
    dict(man, id='p_child', height=1.34, child=1.0, **dict(rain, hood=True)),
    dict(man, id='p_straw', height=1.66, race2='asian', old=0.3, weight=-0.3, muscle=0.1, top='shirt', sleeve=1.2, bottom='shorts', hair='short', cone=True),
    dict(woman, id='p_fstraw', height=1.57, race2='asian', old=0.3, weight=-0.1, muscle=0.0, top='shirt', sleeve=1.9, bottom='trousers', hair='tail', cone=True),
    dict(man, id='j_man', height=1.81, weight=0.0, muscle=0.1, top='overall', bottom='trousers', hair='messy', jacket=0.014),
    dict(woman, id='j_woman', height=1.67, weight=-0.1, muscle=0.0, cup=0.1, top='overall', bottom='trousers', hair='long', jacket=0.014),
    dict(man, id='j_cap', height=1.75, old=0.3, weight=0.4, muscle=0.0, top='overall', bottom='trousers', hair='short', jacket=0.016, hat='cap'),
]
for L in NEW:
    L['race'] = L.pop('race2', L['race'])
LOOKS = OLD + NEW


def wear(L):
    """dress(), and what is worn over it."""
    b, out = dress(L)
    if L['id'] in (o['id'] for o in OLD):
        return b, out
    J, v, W, q, k = b.J, b.v, b.W, b.q, b.h / 1.75
    child = L.get('child', 0) > .5
    side = np.where(v[:, 0] < 0, 0, 1)
    A = {S: b.limb(S, ['ua', 'fa', 'ha', 'fin']) for S in 'LR'}
    a = np.where(side == 0, A['L'], A['R'])
    pick = lambda n: np.where(side == 0, W[:, [B[x + 'L'] for x in n]].sum(1), W[:, [B[x + 'R'] for x in n]].sum(1))
    armw, legw = pick(['ua', 'fa', 'ha']), pick(['th', 'sh', 'fo'])
    hip, neck = J['thL'][1], J['neck'][1]
    y, f = v[:, 1], -(v[:, 2] - J['neck'][2])
    sel = lambda m: m[q].all(1)
    H = J['head']
    sk = np.unique(q)
    hk = (v[sk, 1].max() - H[1]) / 0.152
    u, hf, x = (y - H[1]) / hk * 10, -(v[:, 2] - H[2]) / hk * 10, np.abs(v[:, 0]) / hk * 10
    head = W[:, B['head']] > 0.5
    drop = lambda name: [p for p in out if p['part'] != name]
    thick = L.get('jacket', 0.024 if L.get('robe') else 0)
    if thick or L.get('robe'):
        torso = (armw < 0.5) & (y > hip - 0.02) & (y + 0.25 * np.maximum(f, -0.03) < neck + 0.055 * k)
        sleeve = (armw >= 0.5) & (a < (1.9 if not L.get('robe') else 1.86))
        low = (legw >= 0.4) & (y > hip - 0.03 * k) & (armw < 0.3)
        o = np.full(len(v), thick * k)
        o *= np.where(sleeve, 0.72 + 0.10 * np.sin(a * 16), 1.0)
        if L.get('robe') and not L.get('jacket'):      # wide sleeves
            o = np.where(sleeve, (0.012 + 0.030 * np.clip((a - .4) / 1.4, 0, 1)) * k, 0.018 * k)
        c = Cloth(b, sel((torso | sleeve | low) & (y > hip - 0.03 * k)), o, 22, folds=0.004 * k, seed=len(L['id']) + int(b.h * 100), fold_dir=(0.2, 1, 0.2))
        out = drop('top') + [c.part('top')]
        if L.get('robe'):
            out.append(_skirt(b, 'top', hip + 0.10 * k, J['foL'][1] + 0.03, 0.016, 0.075))
            out = [p for p in out if p['part'] != 'bottom']
        else:
            long = {True: 0}.get(child, L.get('coat', 0.17))
            out.append(_skirt(b, 'top', hip + 0.12 * k, hip - (long if long else 0.10) * k, thick * k * .8, 0.012 + 0.05 * L.get('coat', 0)))
    if L.get('short'):                                  # a waistcoat over the robe
        mv = (armw < 0.25) & (y > hip - 0.03) & (y + 0.55 * np.maximum(f, -0.03) < neck - 0.015) & (np.abs(v[:, 0]) < 0.165 * k)
        out.append(Cloth(b, sel(mv), 0.036 * k, 20, folds=0.002, seed=9).part('bottom'))
    if L.get('gloves'):
        for p in out:
            if p['part'] == 'skin':
                hand = p['W'][:, [B[n] for n in ('faL', 'haL', 'faR', 'haR')]].sum(1) > .5
                m = hand[p['q']].all(1)
                glove = dict(p, part='prop', q=p['q'][m], v=p['v'] + p['n'] * .004)
                rest = dict(p, q=p['q'][~m])
                out = [r for r in out if r is not p] + [z for z in (clean(glove), clean(rest)) if z is not None]
                break
    if L.get('beanie'):
        line = np.interp(hf, [-0.9, -0.3, 0.1, 0.5, 0.8], [-0.10, 0.0, 0.12, 0.66, 0.78])
        up = np.clip((u - 0.5) / 1.0, 0, 1)
        c = Cloth(b, sel(head & (u > line)), (0.017 + 0.016 * up) * hk, 16)
        c.v[:, 1] += 0.016 * hk * np.clip((c.v[:, 1] - H[1]) / hk / .13 - .3, 0, 1)
        if L.get('fur'):
            c.v += (c.v - np.array([0, c.v[:, 1].mean(), H[2]])) * [0.10, .06, 0.10]
        out = [r for r in out if not (r['part'] == 'hair' and L['hair'] == 'short')] + [c.part('hat')]
        # the turned up brim
        rim = c.v[c.rim]
        cen = rim.mean(0)
        n = 22
        ang = np.arange(n) / n * 2 * np.pi
        ra = np.arctan2(-(rim[:, 2] - cen[2]), rim[:, 0] - cen[0])
        near = [np.argsort(np.abs((ra - z + np.pi) % (2 * np.pi) - np.pi))[:3] for z in ang]
        rr = np.array([np.hypot(rim[i, 0] - cen[0], rim[i, 2] - cen[2]).mean() for i in near])
        hy = np.array([rim[i, 1].mean() for i in near])
        D = np.stack([np.cos(ang), np.zeros(n), -np.sin(ang)], 1)
        fat, tall = (0.022, 0.062) if L.get('fur') else (0.008, 0.042)
        rings = [np.array([cen[0], 0, cen[2]]) + D * (rr + e)[:, None] + UP * (hy + z * hk)[:, None] for e, z in ((-.004, -.006), (fat, 0), (fat + .003, tall * .6), (-.002, tall))]
        out.append(solid('strap' if L.get('fur') else 'hat', *outward(*tube(rings, None), cen), 'head'))
        if L.get('pom'):
            out.append(solid('hat', *ball(np.array([0, c.v[:, 1].max() + 0.022 * hk, H[2] + .01]), 0.034 * hk, (1, .9, 1), 8, 6), 'head'))
    if L.get('scarf') or L.get('hood') is False:
        c0 = (J['neck'] + H) / 2 + np.array([0, -.020 * k, -.005])
        out.append(ring(c0, .088 * k, .096 * k, .030 * k, 'hat', 'neck', 16, tilt=.25))
        if L.get('scarf'):                              # its end hangs down the front
            z = -v[sk][(np.abs(v[sk, 0]) < .08) & (np.abs(v[sk, 1] - (neck - .12 * k)) < .02)][:, 2].min()
            pv, pq = box_at((.035 * k, neck - .13 * k, -z - (thick + .012) * k), (.075 * k, .20 * k, .02))
            out.append(solid('hat', pv, pq, 'chest'))
    if L.get('hood'):
        m = (head | (W[:, B['neck']] > .4) | (y > neck - .02)) & (armw < .2) & (y > neck - .03 * k) & ~((hf > 0.30) & (x < 0.70) & (u < 1.02))
        off = np.where(head, .030 + .012 * np.clip(-hf, 0, 1), .034) * hk
        c = Cloth(b, sel(m), off, 24, folds=.002, seed=4)
        out = [r for r in out if r['part'] != 'hair'] + [c.part('top')]
    if L.get('scarf_over') or L.get('hijab'):
        hj = L.get('hijab')
        m = (head | (W[:, B['neck']] > .3)) & ~((hf > (0.25 if hj else 0.05)) & (x < (0.62 if hj else 0.95)) & (u < 0.86)) & (y > neck - (.02 if hj else -.03) * k)
        c = Cloth(b, sel(m), (.017 if hj else .015) * hk, 18, folds=.002, seed=6)
        out = [r for r in out if r['part'] != 'hair'] + [c.part('hat')]
        # it falls over the shoulders
        top_, end = H[1] + (.0 if hj else .05) * hk, neck - (.13 if hj else .20) * k
        n = 22
        ang = np.linspace(-.35 if not hj else -np.pi / 2 - .001, np.pi + .35 if not hj else np.pi * 1.5, n)
        rings = []
        for i, t in enumerate(np.linspace(0, 1, 7)):
            yy = top_ + (end - top_) * t
            w = np.interp(t, [0, .35, .6, 1], [.088, .105, .165, .215] if hj else [.098, .115, .175, .215]) * k
            d = np.interp(t, [0, .35, .6, 1], [.095, .095, .120, .150] if hj else [.105, .110, .130, .155]) * k
            zc = np.interp(t, [0, 1], [H[2], J['neck'][2] + .01])
            rings.append(np.stack([np.cos(ang) * w, np.full(n, yy) - .012 * np.sin(ang * 5) * t, zc + np.sin(ang) * d], 1))
        pv, pq = outward(*tube(rings, None, close=False), np.array([0, (top_ + end) / 2, H[2]]))
        s = solid('hat', pv, pq, 'head')
        lo = np.clip((neck + .06 - pv[:, 1]) / .12, 0, 1)
        s['W'][:, B['head']], s['W'][:, B['chest']] = 1 - lo, lo
        out.append(s)
        if not hj:                                      # the black cord
            out.append(ring(H + np.array([0, .098 * hk, .004]), .083 * hk, .100 * hk, .012 * hk, 'prop', 'head', 16, tilt=-.12))
    if L.get('turban'):
        out = [r for r in out if r['part'] != 'hair']
        for dy, r, fat, tl in ((.078, .084, .026, -.25), (.104, .080, .028, .18), (.128, .062, .028, -.1)):
            out.append(ring(H + np.array([0, dy * hk, .006]), r * hk, (r + .016) * hk, fat * hk, 'hat', 'head', 16, tilt=tl))
        out.append(solid('hat', *ball(H + np.array([0, .128 * hk, .006]), .078 * hk, (1, .5, 1.1), 10, 7), 'head'))
    if L.get('poncho'):
        zc = J['chest'][2]
        n = 26
        ang = np.arange(n) / n * 2 * np.pi
        rings = []
        ys = [neck + .035 * k, neck - .02 * k, J['uaL'][1] + .035 * k, J['uaL'][1] - .10 * k, hip + .18 * k, hip - .16 * k]
        for i, yy in enumerate(ys):
            w, d = [(.075, .085), (.125, .105), (.225, .135), (.285, .185), (.320, .225), (.365, .265)][i]
            fold = 1 + .045 * np.sin(ang * 7 + 1) * np.clip((i - 2) / 3, 0, 1)
            rings.append(np.stack([np.cos(ang) * w * k * fold, np.full(n, yy) + .03 * k * np.cos(ang * 2) * (i == 5), zc - .01 + np.sin(ang) * d * k * fold], 1))
        pv, pq = outward(*tube(rings, None), np.array([0, hip + .3, zc]))
        s = solid('top', pv, pq, 'chest')
        lo = np.clip((J['chest'][1] - pv[:, 1]) / .3, 0, 1)
        s['W'][:, B['chest']], s['W'][:, B['spine']] = 1 - lo * .7, lo * .7
        out.append(s)
    if L.get('cone'):
        out = [r for r in out if r['part'] != 'hat']
        top_ = v[sk, 1].max() + .045 * hk
        n = 20
        ang = np.arange(n) / n * 2 * np.pi
        rings = [np.stack([np.cos(ang) * r, np.full(n, yy), H[2] - .01 + np.sin(ang) * r], 1) for r, yy in ((.004, top_), (.06, top_ - .035), (.14, top_ - .085), (.225, top_ - .150), (.215, top_ - .150), (.05, top_ - .055))]
        out.append(solid('hat', *outward(*tube(rings, None), np.array([0, top_ - .3, H[2]])), 'head'))
    return b, out


def clean(p):
    if not len(p['q']):
        return None
    i, inv = np.unique(p['q'], return_inverse=True)
    return dict(p, v=p['v'][i], n=p['n'][i], W=p['W'][i], q=inv.reshape(-1, 4))


def outward(v, q, c):
    n = vnormals(v, q)
    return v, (q[:, ::-1] if ((v - c) * n).sum(1).mean() < 0 else q)


def box_at(c, s):
    from looks import box
    return box(np.array(c), s)


def ring(c, rx, rz, fat, part, bone, n=16, tilt=0.0):
    a = np.arange(n) / n * 2 * np.pi
    rings = []
    for e in np.arange(7) / 6 * 2 * np.pi:
        o = np.stack([np.cos(a) * (rx + fat * np.cos(e)), np.full(n, fat * 1.25 * np.sin(e)) + tilt * np.sin(a) * rz, np.sin(a) * (rz + fat * np.cos(e))], 1)
        rings.append(np.asarray(c) + o)
    v, q = tube(rings, None)
    nn = vnormals(v, q)
    mid = np.stack([np.cos(a) * rx, np.zeros(n), np.sin(a) * rz], 1) + c
    if ((v[:n] - mid) * nn[:n]).sum() < 0:
        q = q[:, ::-1]
    return solid(part, v, q, bone)


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(RES, exist_ok=True)
    bake.RES, bake.OUT, bake.LOOKS, bake.dress = RES, OUT, LOOKS, wear
    bake.FAR_POSES = [('stand', 0, 1.34, -0.03), ('stand_cheer', 2, 1.56, -0.03)]
    bake.NEAR = dict(bake.NEAR, top=250, hat=110, prop=70)
    bake.MID = dict(bake.MID, top=52, hat=26, prop=14)
    if 'sheet' in WHAT:
        import view
        cells = []
        for L in NEW:
            b, parts = wear(L)
            for c, fr, yaw in (('stand', 0, 30), ('stand_cheer', 2, 330), ('stand_talk', 4, 200)):
                cells.append((parts, clips.clip(b, c)[fr], yaw, False))
        view.sheet(cells, 150, 225, 12, OUT + '/sheet.png', (-0.5, 0.5, 0.75, 2.25))
        b, parts = wear(NEW[0])
        view.sheet([(parts, clips.clip(b, c)[fr], 60, False) for c in ('stand_walk', 'stand_work') for fr in range(0, 16, 2)], 130, 195, 8, OUT + '/walk.png', (-0.75, 0.75, -0.1, 2.15))
        sys.exit()
    kf = OUT + '/kit.json'
    kit = json.load(open(kf)) if os.path.exists(kf) else {}
    if 'meshes' in WHAT:
        bake.LOOKS = NEW
        kit['tris'] = bake.meshes([wear(L) for L in NEW])
        bake.LOOKS = LOOKS
    if 'bones' in WHAT:
        D = [wear(L) for L in LOOKS]
        kit['bones'] = bake.bones(D)
        kit['heights'] = [round(float(b.h), 3) for b, _ in D]
    if 'far' in WHAT:
        bake.far(LOOKS)
    kit.update(looks=[l['id'] for l in LOOKS], hats=[l.get('hat', '') for l in LOOKS], sex=[l['sex'][0] for l in LOOKS], clips=clips.NAMES, seconds=[clips.CLIPS[c] for c in clips.NAMES],
               frames=clips.FRAMES, hand=B['haR'], own=len(OLD), step=clips.STEP,
               far=dict(across=bake.ACROSS, dirs=bake.DIRS, poses=[[p[0], p[2], round(p[2] * bake.CH / bake.CW, 3), p[3]] for p in bake.FAR_POSES]))
    json.dump(kit, open(kf, 'w'))
