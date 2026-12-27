"""view.py (v8.0): draws people by splatting points of their surface: the far pictures, and contact sheets to look at.

points(parts, M): 3-D points, normals and part numbers of a posed person; splat(...): what a parallel camera sees of them."""
import numpy as np
from body import skin, skin_n
from looks import P


def points(parts, M, n=90000, seed=1, phone=False):
    rng = np.random.default_rng(seed)
    X, N, K, R, NR = [], [], [], [], []
    T = []
    for p in parts:
        if p['part'] == 'phone' and not phone:
            continue
        v = skin(M, p['v'], p['W'])
        nn = skin_n(M, p['n'], p['W'])
        q = p['q']
        t = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]]) if q.shape[1] == 4 else q
        ar = np.linalg.norm(np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), axis=1)
        T.append((v, nn, t, ar, p))
    tot = sum(t[3].sum() for t in T)
    for v, nn, t, ar, p in T:
        k = max(int(n * ar.sum() / tot), 60)
        i = rng.choice(len(t), k, p=ar / ar.sum())
        b = rng.dirichlet((1, 1, 1), k)
        X.append(np.einsum('kj,kjd->kd', b, v[t[i]]))
        N.append(np.einsum('kj,kjd->kd', b, nn[t[i]]))
        R.append(np.einsum('kj,kjd->kd', b, p['v'][t[i]]))
        K.append(np.full(k, P[p['part']]))
    N = np.concatenate(N)
    return np.concatenate(X), N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9), np.concatenate(K), np.concatenate(R)


def splat(X, N, yaw, w, h, x0, x1, y0, y1, pitch=0.0):
    """Seen from the direction yaw (degrees; 0: from the front, i.e. from -z). -> index of the point per pixel (-1: none), n in view space"""
    a = np.radians(yaw)
    back = np.array([-np.sin(a), 0, -np.cos(a)])  # to the camera
    right = np.array([-np.cos(a), 0, np.sin(a)])
    up = np.array([0, 1.0, 0])
    if pitch:
        p = np.radians(pitch)
        back, up = back * np.cos(p) + up * np.sin(p), up * np.cos(p) - back * np.sin(p)
    px = ((X @ right - x0) / (x1 - x0) * w).astype(int)
    py = ((y1 - X @ up) / (y1 - y0) * h).astype(int)
    d = X @ back
    ok = (px >= 0) & (px < w) & (py >= 0) & (py < h)
    k = np.nonzero(ok)[0]
    o = k[np.argsort(d[k])]
    img = np.full(h * w, -1)
    img[py[o] * w + px[o]] = o
    nv = np.stack([N @ right, N @ up, N @ back], 1)
    return img.reshape(h, w), nv


COL = np.array([[.72, .50, .38], [.75, .2, .16], [.16, .2, .32], [.13, .08, .05], [.92, .9, .85], [.85, .85, .85], [.72, .50, .38], [.03, .03, .03], [.9, .9, .6], [.03, .03, .04]])


def sheet(cells, w, h, cols, file, box=(-0.7, 0.7, -0.5, 1.6)):
    """cells: [(parts, M, yaw, phone)]"""
    from PIL import Image
    rows = -(-len(cells) // cols)
    out = np.full((rows * h, cols * w, 3), 0.55)
    L = np.array([0.45, 0.7, 0.55])
    for i, (parts, M, yaw, phone) in enumerate(cells):
        X, N, K, R = points(parts, M, phone=phone)
        S = 1
        im, nv = splat(X, N, yaw, w, h, *box, pitch=8)
        m = im >= 0
        c = COL[K[im[m]]]
        sh = 0.35 + 0.75 * np.clip(nv[im[m]] @ L, 0, 1)
        r, k = divmod(i, cols)
        t = out[r * h:(r + 1) * h, k * w:(k + 1) * w]
        t[m] = c * sh[:, None]
    Image.fromarray((np.clip(out, 0, 1) ** (1 / 1.6) * 255).astype(np.uint8)).save(file)
