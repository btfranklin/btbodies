"""Build original rigid pieces. Coordinates in millimetres, +Y up, +Z forward.
Run in a work folder with NumPy, SciPy, scikit-image and fast-simplification.
The Godot packer converts the exchange file into standalone meshes.
"""

import struct
from itertools import product
from pathlib import Path

import numpy as np
from fast_simplification import simplify
from scipy.spatial import ConvexHull
from skimage.measure import marching_cubes

parts = []
X, Y, Z = np.eye(3)
zero = np.zeros(3)
bone = "e5d3a9"
ivory = "f5e6c7"
umber = "b49b76"


def unit(v):
    return v / np.maximum(1e-8, np.linalg.norm(v, axis=-1, keepdims=True))


def surface(v, faces, hue, center=None, smooth=True, colors=None):
    v = np.asarray(v, dtype=float)
    f = np.asarray(faces, dtype=int)
    p = v[f]
    n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    if center is not None and np.sum((p[:, 0] - center) * n) < 0:
        f = f[:, ::-1]
        n *= -1
    if smooth:
        normals = np.zeros_like(v)
        for idx in f.T:
            np.add.at(normals, idx, n)
        norm = unit(normals)[f]
    else:
        norm = np.repeat(unit(n)[:, None, :], 3, axis=1)
    rgb = np.array(list(bytes.fromhex(hue))) / 255.0
    c = np.broadcast_to(rgb, p.shape) if colors is None else colors[f]
    # Godot uses a clockwise front face.
    parts.append(
        np.concatenate([v[f] * 0.001, norm, c], axis=-1)[:, ::-1, :].reshape(-1, 9)
    )


def save(name):
    a = np.vstack(parts)
    assert np.isfinite(a).all()
    file.write(struct.pack("<II", len(name), len(a)) + name.encode())
    file.write(a.astype("<f4").tobytes())
    print(name, len(a) // 3, flush=True)
    parts.clear()


def rings(path, radii, color=bone, n=10, side=None):
    path = np.array(path, float)
    tangent = unit(np.gradient(path, axis=0))
    x = np.array(side if side is not None else (X if abs(tangent[0, 0]) < 0.94 else Z))
    a = np.arange(n) * np.pi * 2 / n
    verts = []
    shape = (
        np.broadcast_to(radii, (len(path), 2))
        if np.ndim(radii) != 1
        else np.repeat(np.array(radii)[:, None], 2, axis=1)
    )
    for p, t, (w, d) in zip(path, tangent, shape):
        y = unit(np.cross(t, x))
        x = unit(np.cross(y, t))
        verts.extend(p + np.outer(w * np.cos(a), x) + np.outer(d * np.sin(a), y))
    faces = []
    for i in range(len(path) - 1):
        for j in range(n):
            l = i * n + j
            r = i * n + (j + 1) % n
            faces.extend([[l, r, r + n], [l, r + n, l + n]])
    k = len(verts) - n
    for j in range(1, n - 1):
        faces.extend([[0, j + 1, j], [k, k + j, k + j + 1]])
    surface(verts, faces, color)


def oval(p, size, hue=bone, n=12):
    a = np.linspace(-1.56, 1.56, max(7, n // 2))
    x, y, z = size
    rings([p + Y * y * s for s in np.sin(a)], np.outer(np.cos(a), [x, z]), hue, n, X)


def field(lo, hi, step):
    global x, y, z, d, origin, spacing
    spacing = step
    origin = lo
    x, y, z = np.meshgrid(
        *[np.arange(a, b, step, dtype="f") for a, b in zip(lo, hi)],
        indexing="ij",
        sparse=True,
    )
    d = np.full((x.size, y.size, z.size), 999.0, dtype="f")


def sculpt(p, r, k=3, cut=False, xy=0, yz=0, xz=0):
    global d
    a, b, c = x - p[0], y - p[1], z - p[2]
    sd = (
        np.sqrt(
            ((a + b * xy + c * xz) / r[0]) ** 2
            + ((b + c * yz) / r[1]) ** 2
            + (c / r[2]) ** 2
        )
        - 1
    ) * min(r)
    if cut:
        d = -d
    d = np.minimum(d, sd) - np.maximum(k - np.abs(d - sd), 0) ** 2 / (4 * k)
    if cut:
        d = -d


def bake(tris):
    v, f, _, _ = marching_cubes(d, 0)
    v, f = simplify(v, f, target_count=tris)
    v = v * spacing + origin
    colors = np.tile([0.91, 0.84, 0.68], (len(v), 1))
    surface(v, f, bone, np.zeros(3), colors=colors)


def pelvis():
    field([-165, -96, -125], [165, 149, 125], 2.0)
    sculpt((0, 43, -47), (43, 60, 30), 5)
    for s in (-1, 1):
        sculpt((s * 76, 76, -29), (56, 52, 22), 6, xy=-s * 0.45, xz=-s * 0.59)
        sculpt((s * 87, 20, -6), (32, 42, 25), 8, xy=s * 0.11)
        sculpt((s * 66, -10, -17), (17, 52, 23), 6, xy=-s * 0.32)
        sculpt((s * 45, -21, 21), (49, 39, 24), 5, xy=-s * 0.45, xz=s * 0.79)
        sculpt((s * 44, -23, 23), (26, 23, 53), 3, True, xy=-s * 0.48, xz=s * 0.76)
    bake(3100)
    save("pelvis")


def cage():
    for s in [-1, 1]:
        for j, radius in enumerate(
            [75, 98, 113, 122, 128, 132, 133, 130, 125, 117, 101, 83]
        ):
            path = []
            # Ribs wrap down and forward. The last two pairs float.
            end = [2.99, 3.0, 3.0, 3.0, 3.0, 2.99, 2.99, 2.80, 2.54, 2.26, 1.78, 1.4][j]
            for t in np.linspace(0.08, end, 19):
                q = (1 - np.cos(t)) * 0.5
                height = (
                    -9 - j * 18 - 50 * q - 20 * np.sin(t) ** 2 + max(0, j - 6) * 7 * q
                )
                path.append(
                    [s * radius * np.sin(t), height, -66 + (131 + min(j, 4) * 9) * q]
                )
            rings(path, [[4, 6.2]] * len(path), bone, 8, Y)
            if j < 10:
                rings(
                    [
                        path[-1],
                        [
                            s * (14 + max(0, j - 6) * 7),
                            -55 - min(j, 7) * 19,
                            70 + min(j, 4) * 8,
                        ],
                    ],
                    4.8,
                    umber,
                    8,
                )
    rings(
        [[0, 7, 65], [0, -47, 70], [0, -99, 90], [0, -161, 103], [0, -199, 98]],
        [[17, 8], [12, 8], [14, 7], [10, 6], [3, 3]],
        ivory,
        10,
    )
    save("cage")


def shoulder():
    # One side in the reach study's rest frame. Origin at the socket.
    rings(
        [
            [-179, 5, 63],
            [-165, 7, 49],
            [-126, 14, 53],
            [-81, 22, 36],
            [-40, 18, 7],
            [-9, 24, 0],
        ],
        [10, 9, 7, 7, 8, 10],
        ivory,
    )
    save("clavicle")

    # Broad medial edge, tapering below the spine of the scapula.
    rings(
        [
            [-84, 10, -57],
            [-83, -10, -61],
            [-90, -37, -66],
            [-106, -67, -68],
            [-123, -87, -64],
            [-119, -116, -61],
        ],
        [[45, 6], [53, 8], [46, 7], [33, 6], [19, 5], [4, 4]],
        bone,
        16,
        [1, 0, 0.26],
    )
    rings(
        [[-131, -10, -79], [-94, -4, -75], [-54, 7, -62], [-29, 21, -32], [-9, 24, 0]],
        [5, 9, 11, 10, 9],
        ivory,
    )
    rings(
        [[-100, -62, -62], [-59, -30, -51], [-22, -7, -23], [-16, 0, -9]],
        [5, 9, 12, 15],
    )
    oval([-19, 0, -10], [10, 21, 17], ivory)
    save("scapula")


def long_bones():
    # Piece lengths are normalized to the nominal spacing of the pivots.
    rings(
        [
            [0, 0, 0],
            [20, -17, 1],
            [30, -35, 0],
            [27, -63, 1],
            [14, -206, 9],
            [4, -354, 1],
            [0, -391, 0],
            [0, -420, 0],
        ],
        [
            [21, 19],
            [22, 16],
            [23, 21],
            [16, 15],
            [13, 13],
            [17, 17],
            [30, 25],
            [29, 16],
        ],
        bone,
        14,
        X,
    )
    oval([0, 0, 0], [24, 24, 24])
    oval([33, -19, 0], [17, 22, 20])
    for s in (-1, 1):
        oval([s * 17, -412, -3], [17, 22, 28])
    oval([0, -412, 28], [16, 19, 9], ivory)
    save("femur")
    rings(
        [
            [-5, 0, 0],
            [-5, -23, 0],
            [-8, -125, 6],
            [-10, -327, 0],
            [-9, -400, 0],
            [-10, -420, 0],
        ],
        [[32, 24], [24, 23], [13, 13], [10, 10], [16, 15], [18, 14]],
        bone,
        14,
        X,
    )
    rings(
        [[26, -13, 0], [24, -35, 0], [17, -208, -6], [15, -395, -4], [17, -427, 0]],
        [11, 7, 5, 7, 11],
        ivory,
    )
    save("shin")
    oval(zero, [23, 24, 23])
    rings(
        [[0, 0, 0], [7, -21, 1], [7, -59, 0], [2, -171, 1], [0, -266, 1], [0, -300, 0]],
        [19, 20, 15, 10, 14, 20],
        bone,
        14,
    )
    for i in [-1, 1]:
        oval([i * 12, -298, 0], [11, 14, 16])
    save("humerus")
    for i in [-1, 1]:
        rings(
            [
                [i * 10, -2, -5],
                [i * 11, -23, -3],
                [i * 14, -102, 0],
                [i * 11, -221, 0],
                [i * 10, -260, 0],
            ],
            [11, 8, 6, 7, 10],
            bone,
        )
    save("forearm")


# Rigid hardware in local millimetres. Primary colors select the three
# identity finishes in machine.gdshader. All other colors are stock metals.
paint, brass, lamp = "ff0000", "00ff00", "0000ff"
iron, black, rubber = "424e59", "1b252e", "0e151b"
silver, edge, red, marking = "8e9ca4", "63717a", "a64829", "d2cebb"
sides = (-1, 1)


def hull(points, color):
    points = np.asarray(points)
    mesh = ConvexHull(points)
    faces = mesh.simplices.copy()
    a, b, c = points[faces].transpose((1, 0, 2))
    flip = np.sum(np.cross(b - a, c - a) * mesh.equations[:, :3], axis=1) < 0
    faces[flip] = faces[flip, ::-1]
    surface(points, faces, color, smooth=False)


def box(p, size, color, k=2):
    half = np.array(size) / 2
    bevel = min(k, half.min() * 0.82)
    hull(
        [
            p + np.array(sign) * (half - axis * bevel)
            for sign in product(sides, repeat=3)
            for axis in np.eye(3)
        ],
        color,
    )


def plate(p, size, color, cut=8, taper=0):
    # Cut the corners of the blank, then bevel the lip on both faces.
    w, h, d = np.array(size) / 2
    bevel = min(2.5, d * 0.6, cut * 0.5)
    points = []
    for x, y, z in product(sides, repeat=3):
        for b, depth in [(0, d - bevel), (bevel, d)]:
            width = w - (taper if y < 0 else 0)
            for dx, dy in [(cut, 0), (0, cut)]:
                points.append(
                    p + np.array([x * (width - dx - b), y * (h - dy - b), z * depth])
                )
    hull(points, color)


def pipe(a, b, r, color, n=16):
    a, b = np.array(a), np.array(b)
    edge = unit(b - a) * min(r * 0.15, np.linalg.norm(b - a) / 4)
    if not close:
        rings([a, b], r, color, min(n, 8 if distant else 14))
    else:
        rings([a, a + edge, b - edge, b], [r * 0.91, r, r, r * 0.91], color, n)


def bolt(p, direction=Z, r=4):
    if close:
        pipe(p - direction, p + direction * 1.4, r * 1.32, rubber, 8)
        pipe(p + direction, p + direction * 3, r, silver, 6)
        pipe(p + direction * 2.8, p + direction * 3.3, r * 0.5, black, 6)


def flange(p, axis, radius, count=6):
    # A bearing face, measured from the end of its housing.
    for start, stop, ratio, hue in [
        (-3, 2, 1.0, edge),
        (1, 6, 0.92, black),
        (5, 9, 0.8, iron),
        (8, 11, 0.56, brass),
        (10, 14, 0.45, rubber),
        (13, 16, 0.29, silver),
    ]:
        if close or stop in (6, 14) or (not distant and stop in (9, 16)):
            pipe(
                p + axis * (start if close else -3),
                p + axis * stop,
                radius * ratio,
                hue,
                24,
            )
    if close:
        for a in np.arange(count) * 2 * np.pi / count:
            offset = (Z if axis[0] else X) * np.cos(a) + Y * np.sin(a)
            bolt(p + axis * 9 + radius * 0.685 * offset, axis, radius * 0.063)


def vent(p, width, height, rows, direction=1):
    p = np.array(p)
    plate(p, [width, height, 6], rubber, 4)
    if distant:
        return
    for j in range(rows):
        dy = (j - (rows - 1) / 2) * (height - 7) / rows
        box(
            p + Y * dy + Z * direction * 4,
            [width - 11, 0.44 * (height - 7) / rows, 7],
            edge,
            1,
        )


def tag(p, width):
    if not close:
        return
    p = np.array(p)
    box(p, [width, 11, 1.6], black)
    for i, w in enumerate([1, 2, 1, 1, 3, 1, 2, 2]):
        box(p + X * (i - 3.5) * width / 10 + Z, [w * width / 42, 6, 0.8], marking)


def chest(style):
    # Origin is the collar. The lower bulkhead picks up the spine at -214.
    open_frame = style in ("bridge", "lattice")
    box([0, -18, 0], [310, 52, 120], black, 13)
    pipe(-Y * 20, Y * 14, 62, iron, 24)
    pipe(Y * 10, Y * 19, 54, brass, 24)
    plate([0, -212, 0], [186, 43, 135], iron, 12, 12)
    for s in sides:
        pipe([s * 112, -14, 0], [s * 166, -14, 0], 42, edge)
        pipe([s * 125, -14, 0], [s * 141, -14, 0], 46, black)
    if not open_frame:
        plate([0, -110, -17], [262, 218, 140], black, 30, 28)
        plate([0, -103, -76], [203, 184, 57], paint, 21, 12)
        vent([0, -97, -106], 142, 122, 10, -1)
        for s in sides:
            x = s * 109
            pipe([x, -172, -74], [x, 8, -74], 25, iron)
            for h in [-162, -42, -12]:
                pipe([x, h, -74], [x, h + 10, -74], 26, brass)
            if not distant:
                rings(
                    [
                        [s * 78, -129, 62],
                        [s * 79, -180, 76],
                        [s * 73, -222, 45],
                        [s * 76, -233, -13],
                        [s * 88, -174, -65],
                    ],
                    8,
                    red,
                )
    if style == "diesel":
        plate([0, -81, 54], [258, 174, 62], paint, 21, 22)
        plate([0, -81, 84], [166, 159, 20], edge, 16)
        vent([0, -84, 95], 141, 117, 10)
        box([0, -15, 95], [65, 5, 5], lamp)
        tag([0, -151, 95], 48)
        for s in sides:
            box([s * 93, -72, 85], [17, 127, 19], brass, 4)
            for y in (-23, -118):
                bolt(np.array([s * 93, y, 94]), Z, 5)
            pipe([s * 111, -122, 43], [s * 111, -29, 43], 21, iron)
        plate([0, -188, 60], [134, 46, 35], iron, 10, 13)
    elif style == "tanks":
        for s in sides:
            p = X * s * 73 + Z * 55
            rings(
                [p + Y * y for y in [-212, -200, -177, -37, -13, -4]],
                [29, 47, 58, 58, 45, 24],
                paint,
                12 if distant else 32,
            )
            for y in [-174, -51]:
                pipe(p + Y * (y - 11), p + Y * (y + 11), 61, black, 24)
                pipe(p + Y * (y - 6), p + Y * (y + 6), 63, brass, 24)
                bolt(p + Y * y + Z * 63)
            plate([s * 73, -113, 113], [35, 82, 8], iron, 6)
            vent([s * 73, -114, 118], 29, 60, 6)
            if not distant:
                pipe(p - Y * 22, p + Y * 4, 23, edge)
                rings(
                    [p, p + Y * 13, p + Y * 19 - Z * 29, p - Z * 56 - Y * 4], 8, rubber
                )
        plate([0, -106, 71], [33, 195, 28], black)
        box([0, -68, 86], [5, 54, 4], lamp)
    elif style == "turbine":
        plate([0, -96, 41], [293, 191, 75], paint, 34, 32)
        p = Y * -108
        for z, stop, r, color in [
            (54, 91, 108, iron),
            (90, 98, 102, brass),
            (97, 104, 95, edge),
            (103, 107, 86, rubber),
        ]:
            pipe(p + Z * z, p + Z * stop, r, color, 40)
        if not distant:
            for a in np.arange(22) * np.pi / 11:
                points = []
                for z in [106, 116]:
                    for r, angle in [
                        (31, a),
                        (81, a + 0.33),
                        (81, a + 0.45),
                        (31, a + 0.17),
                    ]:
                        points.append(
                            p + r * (X * np.cos(angle) + Y * np.sin(angle)) + Z * z
                        )
                hull(points, edge)
        pipe(p + Z * 106, p + Z * 119, 37, black, 24)
        flange(p + Z * 117, Z, 32)
        for s in sides:
            bolt(np.array([s * 116, -49, 78]), Z, 6)
    elif style == "capsule":
        plate([0, -93, 29], [282, 218, 136], paint, 43, 31)
        plate([0, -93, 90], [181, 195, 36], iron, 31, 12)
        plate([0, -80, 107], [154, 147, 15], paint, 20, 11)
        vent([0, -75, 116], 117, 69, 6)
        tag([0, -132, 116], 47)
        for s in sides:
            plate([s * 111, -85, 91], [34, 111, 24], edge, 10)
            for y in (-50, -118):
                bolt(np.array([s * 111, y, 103]))
        box([0, -24, 116], [54, 5, 3], lamp)
    else:
        for z in [-51, 51]:
            for s in sides:
                a, b = np.array([148 * s, -20, z]), np.array([76 * s, -213, z])
                pipe(a, b, 18, paint)
                pipe(a * 0.85 + b * 0.15, a * 0.72 + b * 0.28, 20, brass)
                if style == "lattice":
                    pipe(a, b - X * s * 152, 10, edge)
                else:
                    pipe(a - X * s * 148, b, 14, edge)
                    pipe(a, [0, -133, z], 10, iron)
                for end in [a, b]:
                    pipe(end - Z * 21, end + Z * 21, 23, iron)
                    bolt(end + Z * 21, Z, 6)
        plate([0, -36, 61], [239, 69, 43], paint, 13, 15)
        vent([0, -36, 84], 119, 49, 4)
        for s in sides:
            bolt(np.array([s * 81, -32, 82]), Z, 6)
            if not distant:
                rings(
                    [
                        [s * 110, -21, 0],
                        [s * 122, -98, 0],
                        [s * 103, -171, 0],
                        [s * 58, -212, 1],
                    ],
                    7,
                    red,
                )
        if style == "bridge":
            plate([0, -116, 0], [60, 160, 73], black)
            plate([0, -137, 62], [76, 122, 36], paint, 13, 12)
            vent([0, -135, 82], 44, 75, 7)
        else:
            pipe([0, -117, -69], [0, -117, 75], 32, black)
            flange(np.array([0, -117, 75]), Z, 32)
        box([0, -213, 69], [56, 6, 3], lamp)


def shoulder_mount(style):
    if style in ("pod", "disc"):
        r = 66 if style == "pod" else 54
        pipe(-X * 43, X * 47, r, paint, 28)
        pipe(X * 27, X * 37, r + 2, black, 28)
        if style == "pod":
            plate([0, 29, 0], [106, 82, 142], iron, 20)
            vent([0, 34, 71], 72, 43, 4)
        flange(X * 46, X, r * 0.91, 8)
    elif style == "fork":
        for s in sides:
            plate([-12, 7, s * 48], [113, 84, 28], paint, 16, 9)
            pipe([0, 0, 44 * s], [0, 0, 63 * s], 31, black)
        pipe([0, 0, -51], [0, 0, 51], 29, edge)
        flange(Z * 61, Z, 29)
    else:
        plate([0, 0, 0], [116, 112, 142], iron, 23, 14)
        plate([0, 18, 0], [126, 100, 158], paint, 16, 7)
        if style == "guard":
            plate([3, 48, 0], [148, 58, 174], edge, 12)
            plate([4, 63, 0], [144, 36, 176], paint, 10)
            box([31, 64, 0], [16, 38, 177], marking)
        vent([0, 15, 81], 74, 41, 4)
        flange(X * 56, X, 44)


def pelvis_drive(style):
    if style == "drum":
        pipe(-X * 113, X * 113, 69, iron, 28)
        for s in sides:
            pipe(X * s * 38, X * s * 81, 74, paint, 28)
            pipe(X * s * 80, X * s * 92, 73, brass, 28)
    elif style == "truss":
        pipe(-X * 111, X * 111, 27, iron)
        for s in sides:
            pipe(X * 92 * s, Y * 78, 19, paint)
        box([0, 59, 0], [95, 48, 91], black, 10)
    else:
        plate([0, 6, 0], [202, 118, 127], iron, 16, 27)
        box([0, 33, 0], [218, 32, 141], black, 6)
        if style == "saddle":
            plate([0, 49, 0], [229, 48, 162], paint, 11, 14)
    for s in sides:
        pipe(X * 73 * s, X * 114 * s, 44, black)
        flange(X * 112 * s, X * s, 40)
    plate([0, 8, 55], [142, 81, 37], paint, 14, 13)
    plate([0, 13, 74], [98, 42, 11], black)
    for s in sides:
        bolt(np.array([s * 58, 16, 73]))
    for j in range(6):
        box([-32.5 + j * 13, 14, 80], [7, 17, 4], lamp if j < 2 else iron)


def segment(style):
    # A single 300 mm blank scales along each bone, with the drive to +X.
    if style in ("rails", "braced"):
        for s in sides:
            z = 32 * s
            pipe([0, -8, z], [0, -294, z], 12, edge)
            if style == "braced":
                pipe([0, -37, z], [0, -148, -z], 7, iron)
                pipe([0, -148, -z], [0, -266, z], 7, iron)
            for y in [-63, -213]:
                pipe([0, y, z], [0, y - 39, z], 16, paint)
                pipe([0, y, z], [0, y - 8, z], 17, brass)
        for y in [-18, -280]:
            plate([0, y, 0], [54, 44, 90], iron, 7)
            bolt(np.array([0, y, 45]))
        plate([0, -92, 41], [40, 101, 19], paint, 7, 3)
        vent([0, -83, 51], 32, 47, 5)
        tag([0, -123, 51], 28)
        if not distant:
            rings(
                [[-11, -54, -31], [-19, -96, -38], [-15, -219, -35], [-9, -269, -21]],
                5,
                red,
            )
        return

    pipe(zero, -Y * 300, 20, black)
    for s in sides:
        pipe([s * 21, -44, -11], [s * 21, -270, -11], 8, silver)
    for y in (-55, -212, -264):
        pipe(Y * y, Y * (y - 17), 34, iron)
        pipe(Y * y, Y * (y - 5), 35, brass)
    if style == "shell":
        rings(
            [Y * y for y in [-39, -58, -85, -192, -223, -237]],
            [(29, 31), (39, 46), (41, 49), (36, 40), (32, 34), (27, 29)],
            paint,
            10 if distant else 24,
        )
        plate([0, -131, 39], [56, 137, 24], iron, 12, 7)
        vent([0, -109, 52], 37, 65, 7)
        tag([0, -166, 52], 28)
        if close:
            for s in sides:
                box([s * 31, -108, 30], [6, 84, 9], brass)
    elif style in ("spindle", "sleeve"):
        r = 38 if style == "sleeve" else 30
        pipe(-Y * 60, -Y * 211, r, paint, 24)
        for y in (-72, -198):
            pipe(Y * y, Y * (y - 11), r + 2, black, 24)
            pipe(Y * (y - 3), Y * (y - 8), r + 3, edge, 24)
        if style == "spindle":
            for s in sides:
                pipe([s * 22, -67, 26], [s * 22, -212, 26], 6, silver)
            plate([0, -137, 29], [25, 114, 10], iron, 5)
            box([0, -111, 35], [4, 35, 4], lamp)
        else:
            plate([0, -141, 33], [49, 97, 22], edge, 10)
            vent([0, -128, 45], 37, 53, 6)
            tag([0, -173, 45], 29)
    else:
        # Hydraulic booms and pylons use a box beam with a bolt-on cover.
        plate([0, -125, 0], [57, 177, 64], iron, 8)
        plate([0, -115, 17], [73, 148, 61], paint, 12, 5)
        plate([0, -198, 29], [45, 98, 22], edge, 7, 4)
        vent([0, -96, 49], 48, 64, 6)
        tag([0, -148, 48], 39)
        for x in [-21, 21]:
            bolt(np.array([x, -57, 47]), Z, 3)
            bolt(np.array([x, -167, 47]), Z, 3)
    if not distant:
        rings([[-3, -74, -22], [0, -92, -49], [0, -200, -47], [0, -260, -22]], 6, red)


def bearing(style):
    # Hub and ring covers revolve with the output link inside the fixed stator.
    if style in ("ring", "hub"):
        r = 66 if style == "ring" else 55
        pipe(X * 43, X * 50, r * 0.9, paint, 28)
        flange(X * 49, X, r * 0.84, 9)
        for a in np.arange(3) * 2 * np.pi / 3 if style == "ring" else [0]:
            direction = Y * np.cos(a) + Z * np.sin(a)
            pipe(
                X * 59 + direction * r * 0.42,
                X * 59 + direction * r * 0.72,
                3.5,
                marking,
                8,
            )
    else:
        pipe(-X * 32, X * 30, 37, black, 24)
        flange(X * 29, X, 34)
        pipe(-X * 36, -X * 30, 28, edge)
        pipe(-X * 38, -X * 35, 20, black)
        pipe(-X * 40, -X * 37, 12, brass, 6)


def terminal(style):
    if style == "palm":
        plate([0, 0, 0], [49, 70, 80], iron)
        box([25, 0, 0], [12, 56, 64], paint, 5)
        flange(X * 26, X, 19)
    elif style in ("pad", "split"):
        width = 47 if style == "split" else 110
        box([0, 11, 32], [width, 22, 65], rubber, 4)
        plate([0, 28, 34], [width - 3, 28, 61], paint, 6)
        for x in [0] if style == "split" else [-34, 0, 34]:
            box([x, 41, 30], [12, 7, 42], edge)
    else:
        box([0, 24, 91], [105, 44, 184], iron, 10)
        box([0, 54, 67], [87, 58, 109], paint, 10)
        for s in sides:
            pipe([45 * s, 30, 45], [45 * s, 31, 150], 10, brass)
            flange(np.array([40 * s, 55, 61]), X * s, 25)
        plate([0, 44, 133], [83, 32, 65], black)
        for i in range(4):
            box([0, 58, 112 + i * 13], [69, 9, 6], edge)
        if style == "tracks":
            for i in range(6):
                box([0, 9, (i + 0.5) * 190 / 6], [115, 18, 25], rubber, 3)
        else:
            box([0, 9, 95], [109, 18, 190], rubber, 5)


def coupling(style):
    # +Y is the line joining the two mounts. The piston is normalized to
    # a 100 mm stroke housing, the spine to a single 100 mm vertebra.
    if style == "barrel":
        pipe(zero, Y * 100, 15, iron)
        pipe(Y * 12, Y * 79, 16, paint)
        for y in [10, 78, 92]:
            pipe(Y * y, Y * (y + 6), 17.5, black)
            pipe(Y * (y + 1), Y * (y + 3), 17.8, silver)
        if not distant:
            pipe(Y * 26, Y * 33, 16.6, brass)
            pipe(Y * 66, Y * 69, 16.6, edge)
    elif style == "stator":
        # Recess the inner race into the fixed side of the drive.
        pipe(-X * 37, X * 44, 55, iron, 28)
        pipe(-X * 31, -X * 23, 56, brass, 28)
        pipe(X * 24, X * 33, 56, black, 28)
        flange(-X * 36, -X, 39)
    else:
        pipe(-Y * 3, Y * 103, 42, black, 20)
        pipe(Y * 16, Y * 83, 51, iron, 24)
        for y in [12, 72]:
            pipe(Y * y, Y * (y + 10), 53, edge, 24)
            pipe(Y * (y + 3), Y * (y + 7), 54, brass, 24)
        if not distant:
            for s in sides:
                box([s * 27, 47, 37], [16, 45, 22], black, 4)
                pipe([s * 27, 20, 46], [s * 27, 77, 46], 5, silver)
                pipe([s * 23, 0, -40], [s * 23, 100, -40], 7, rubber)
            plate([0, 47, 52], [35, 51, 9], paint, 6)
            vent([0, 48, 57], 29, 35, 4)


def machine():
    global close, distant
    groups = [
        (chest, "diesel tanks turbine capsule lattice bridge"),
        (shoulder_mount, "guard yoke fork pod disc"),
        (pelvis_drive, "axle saddle drum truss"),
        (segment, "rails braced sleeve spindle shell boom"),
        (bearing, "hinge ring hub"),
        (coupling, "vertebra barrel stator"),
        (terminal, "palm pad split boot tracks"),
    ]
    for suffix in ("", "_medium", "_far"):
        close, distant = suffix == "", suffix == "_far"
        for build, styles in groups:
            for style in styles.split():
                build(style)
                save(style + suffix)


if __name__ == "__main__":
    with Path("parts.bin").open("wb") as file:
        pelvis()
        cage()
        shoulder()
        long_bones()
        machine()
