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
ash = "46372f"
dark = "1b1719"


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


def bake(tris, skull=False):
    v, f, _, _ = marching_cubes(d, 0)
    v, f = simplify(v, f, target_count=tris)
    v = v * spacing + origin
    a, b, c = v.T
    colors = np.tile([0.91, 0.84, 0.68], (len(v), 1))
    if skull:
        orbit = np.sqrt(((np.abs(a) - 32) / 24) ** 2 + ((b - 2) / 22) ** 2)
        nose = np.sqrt((a / 13) ** 2 + ((b + 23) / 18) ** 2)
        deep = np.maximum(
            (orbit < 1.1) * np.clip((74 - c) / 21, 0, 1),
            (nose < 1.2) * np.clip((86 - c) / 15, 0, 1),
        )
        colors *= 1 - 0.92 * (deep * (c > 20))[:, None]
    surface(v, f, bone, np.zeros(3), colors=colors)


def cranium():
    field([-95, -117, -117], [95, 125, 122], 1.65)
    sculpt((0, 41, -11), (74, 69, 94))
    sculpt((0, 13, -44), (66, 51, 59), 10)
    sculpt((0, 42, 43), (65, 53, 45), 10)
    sculpt((0, 0, 29), (60, 38, 48), 7)
    sculpt((0, -32, 66), (38, 27, 29), 5)
    sculpt((0, 3, 84), (10, 29, 13), 6)
    for s in (-1, 1):
        sculpt((s * 31, 23, 72), (30, 12, 17), 4, xy=-s * 0.25)
        sculpt((s * 54, -12, 51), (14, 20, 24), 6)
        sculpt((s * 62, -10, 24), (7, 8, 38), 5)
        sculpt((s * 41, -20, 67), (21, 10, 15), 6, xy=s * 0.6)
        sculpt((s * 31, -34, 59), (12, 21, 21), 4, xy=-s * 0.4)
        sculpt((s * 32, 1, 78), (22, 19, 33), 2, True, xy=-s * 0.13, xz=-s * 0.20)
        sculpt((s * 5, -24, 89), (6.6, 13, 20), 1.7, True, xy=s * 0.19)
    sculpt((0, -12, 90), (6, 12, 20), 1.5, True)
    bake(6200, True)
    # Mandible, condyles and dental arch.
    for s in (-1, 1):
        rings(
            [
                (s * 53, -15, 11),
                (s * 50, -37, 13),
                (s * 47, -70, 18),
                (s * 37, -80, 53),
                (s * 22, -87, 74),
                (0, -89, 81),
            ],
            [[8, 8], [6, 13], [6, 15], [8, 9], [8, 10], [7, 11]],
            bone,
            14,
        )
        oval([s * 51, -16, 12], [9, 8, 9])
    oval([0, -90, 80], [21, 10, 10])
    oval([0, -65, 68], [32, 12, 16], dark)
    for i in range(-6, 7):
        t = i * 0.205
        for row in (0, 1):
            oval(
                [
                    34 * np.sin(t),
                    -56 - row * 13 + 4 * abs(t),
                    53 + (39 - row * 3) * np.cos(t),
                ],
                [3.95, 8, 5],
                ivory,
                9,
            )
    save("skull")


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


# Industrial chassis with bevelled steel castings, hard lines and pivot caps.


iron = "394754"
black = "17242d"
silver = "b9cacd"
brass = "d68c39"
paint = "efad45"
rubber = "0d171e"
blue = "61f8ed"
red = "c14a2a"


def box(p, size, color, k=2):
    half = np.array(size) / 2
    bevel = min(k, half.min() * 0.82)
    points = [
        p + np.array(sign) * (half - axis * bevel)
        for sign in product([-1, 1], repeat=3)
        for axis in np.eye(3)
    ]
    hull = ConvexHull(points)
    f = hull.simplices.copy()
    a, b, c = np.asarray(points)[f].transpose((1, 0, 2))
    flip = np.sum(np.cross(b - a, c - a) * hull.equations[:, :3], axis=1) < 0
    f[flip] = f[flip, ::-1]
    surface(points, f, color, smooth=False)


def pipe(a, b, r, color, n=12):
    a, b = np.array(a), np.array(b)
    edge = unit(b - a) * min(r * 0.15, np.linalg.norm(b - a) / 4)
    rings([a, a + edge, b - edge, b], [r * 0.91, r, r, r * 0.91], color, n)


def pin(p, r, w):
    pipe(p - X * w, p + X * w, r, black, 20)
    for side in [-1, 1]:
        d = side * X
        for start, end, diameter, hue in [
            (0, 4, 0.88, silver),
            (4, 9, 0.72, iron),
            (9, 11, 0.51, brass),
            (11, 15, 0.29, black),
        ]:
            pipe(
                p + d * (w + start),
                p + d * (w + end),
                r * diameter,
                hue,
                16 if start != 11 else 6,
            )
        for a in np.arange(6) * np.pi / 3:
            q = p + d * (w + 9) + r * 0.61 * (Y * np.sin(a) + Z * np.cos(a))
            pipe(q, q + d * 3, 2.5, silver, 6)


def machine():
    # Offset rangefinder and inspection lamp
    box([0, 6, -7], [152, 117, 146], iron, 18)
    box([0, 36, -10], [165, 73, 154], paint, 14)
    box([0, 12, 53], [150, 75, 44], black, 12)
    for j in [-1, 1]:
        box([j * 74, -8, -13], [20, 71, 89], brass, 7)
        pipe([j * 78, 0, -8], [j * 95, 0, -8], 27, black, 18)
        pipe([j * 95, 0, -8], [j * 100, 0, -8], 17, silver)
        pipe([j * 100, 0, -8], [j * 104, 0, -8], 9, iron, 6)
        for h in range(4):
            box([j * 45, -37 + h * 6, 57], [25, 4, 8], silver, 1)
        pipe([j * 52, -13, -61], [j * 52, 80, -61], 7, black)
    for x, r in [(-24, 33), (36, 19)]:
        for z1, z2, f, color in [
            (66, 80, 1, silver),
            (80, 89, 0.91, iron),
            (89, 96, 0.82, rubber),
            (96, 99, 0.68, blue),
            (99, 101, 0.48, "e5fff9"),
        ]:
            pipe([x, 13, z1], [x, 13, z2], r * f, color, 24)
    box([0, -36, 37], [70, 37, 68], black, 5)
    for j in range(-3, 4):
        box([j * 9, -37, 73], [4, 23, 6], silver, 1)
    pipe([54, 56, -62], [54, 149, -62], 3.4, silver)
    pipe([54, 131, -62], [54, 153, -62], 5, red)
    save("sensor")

    box([0, -94, -17], [186, 202, 136], iron, 25)
    box([0, -63, -7], [252, 128, 161], black, 18)
    box([0, -47, -22], [300, 79, 133], paint, 17)
    box([0, -73, 60], [191, 121, 67], brass, 14)
    box([0, -81, 87], [128, 107, 27], black, 8)
    for j in range(8):
        box([0, -41 - j * 11, 104], [111, 5, 14], silver if j == 0 else iron)
    box([0, -23, 103], [74, 9, 6], blue)
    box([0, -135, -107], [185, 142, 67], black, 9)
    for j in range(7):
        box([0, -85 - j * 16, -143], [146, 9, 11], iron)
    for s in [-1, 1]:
        box([s * 100, -65, 77], [36, 128, 27], paint, 9)
        for t in [-1, 1]:
            pipe([s * 98, -65 + t * 46, 86], [s * 98, -65 + t * 46, 96], 7, iron, 6)
        pipe([s * 122, -15, 5], [s * 175, -15, 5], 39, iron, 16)
        pipe([s * 148, -15, 5], [s * 166, -15, 5], 42, silver, 16)
        pipe([s * 111, -167, -75], [s * 111, 12, -75], 25, iron)
        for h in [-162, -42, -12]:
            pipe([s * 111, h, -75], [s * 111, h + 10, -75], 26, brass)
        for j in range(2):
            path = [
                [s * (69 + 12 * j), -132, 72],
                [s * (63 + 13 * j), -156, 80],
                [s * (59 + 13 * j), -192, 69],
                [s * (60 + 14 * j), -215, 36],
                [s * 74, -230, -17],
                [s * 87, -184, -59],
            ]
            rings(path, 6, red if j == 0 else rubber)
        pipe([s * 69, -137, 72], [s * 69, -126, 72], 11, silver, 8)
    save("engine")
    box([0, 4, 0], [181, 96, 121], iron, 14)
    box([0, 28, 0], [199, 26, 137], black, 6)
    box([0, 7, 66], [122, 72, 22], paint, 8)
    box([0, 12, 80], [84, 29, 10], black, 4)
    for j in range(-2, 3):
        box([j * 14, 12, 85], [8, 14, 4], blue if j < 1 else iron, 1)
    for s in [-1, 1]:
        pipe([s * 71, 0, 0], [s * 108, 0, 0], 41, black)
    save("axle")

    # Open box section, twin rails and conductor on each long segment.
    for name, length, r, proximal in [
        ("boom", 300, 37, True),
        ("gauntlet", 260, 32, False),
        ("thigh", 420, 48, True),
        ("calf", 420, 42, False),
    ]:
        pin(zero, r, r * 0.94)
        pipe([0, -r * 0.55, 0], [0, -length, 0], r * 0.49, black)
        for s in [-1, 1]:
            pipe(
                [s * r * 0.49, -r, 0],
                [s * r * 0.49, -length * 0.885, 0],
                r * 0.205,
                silver,
            )
            box(
                [0, -length * 0.42, s * r * 0.72],
                [r * 1.2, length * 0.55, r * 0.24],
                iron,
                4,
            )
        for frac in [0.18, 0.72, 0.88]:
            box([0, -length * frac, 0], [1.58 * r, 0.46 * r, 1.7 * r], black, 5)
        body_y = length * (0.32 if proximal else 0.39)
        box([0, -body_y, 0], [1.56 * r, 0.284 * length, 1.79 * r], paint, 9)
        box([0.795 * r, -body_y, 0], [7, 0.191 * length, 1.03 * r], iron, 3)
        for j in [-1, 0, 1]:
            box(
                [0, -body_y + j * 0.056 * length, 0.91 * r],
                [r, 0.024 * length, 7],
                black,
                2,
            )
        rings(
            [
                [-r * 0.36, -length * 0.41, -r * 0.73],
                [-r * 0.34, -length * 0.49, -r * 1.13],
                [0, -length * 0.68, -r * 1.18],
                [0, -length * 0.81, -r * 0.66],
            ],
            5,
            red,
        )
        box([0, -length * 0.93, 0], [1.17 * r, 0.73 * r, 1.2 * r], iron, 5)
        if not proximal:
            pin(-length * Y, r * 0.73, r * 0.83)
        save(name)
    box([0, 24, 89], [105, 48, 188], iron, 12)
    box([0, 10, 95], [109, 20, 190], rubber, 5)
    box([0, 54, 64], [89, 54, 107], brass, 9)
    for j in [-1, 1]:
        pipe([j * 45, 16, 155], [j * 45, 16, 198], 10, black)
    save("boot")
    box([0, 18, 30], [112, 36, 65], rubber, 7)
    box([0, 31, 33], [108, 23, 67], paint, 6)
    for j in [-1, 0, 1]:
        box([j * 27, 42, 28], [12, 7, 39], iron, 2)
    save("pad")


if __name__ == "__main__":
    with Path("parts.bin").open("wb") as file:
        cranium()
        pelvis()
        cage()
        shoulder()
        long_bones()
        machine()
