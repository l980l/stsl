"""관절 인형: 그림 한 장을 뼈대대로 나눠 팔다리·머리·날개·꼬리를 따로 움직인다. 그림은 원본 조각만 쓴다.

뼈 = dict(a=관절, b=끝, r=굵기, up=붙은 뼈, z=앞뒤, role=역할). 좌표는 손질을 마친 그림(build.prepare)의 픽셀.
역할: head jaw / arm fore (팔) / thigh shin foot (다리) / wing / tail / spine (뱀 몸) / limb (곤충 다리·촉수) / cloth (천·불꽃)
몸통은 trunk=(위, 골반, 굵기). 무기는 손에 이어진 곳이라 저절로 아래팔을 따라간다. 몸을 가로지르거나 긴 무기는 hold=[(한쪽 끝, 다른 끝, 굵기)] 나 cut=[다각형] 으로 알려 준다.
그림은 모두 오른쪽을 본다. 각도는 시계 방향이 +.
"""
import math
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import binary_dilation, distance_transform_edt, gaussian_filter, label, zoom
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra

DOT = 3  # 조각을 돌릴 때 한 점의 픽셀 수
LOW = 4  # 나눌 때는 이만큼 줄여서 셈한다


def seg_dist(shape, a, b, step=1):
    y, x = np.mgrid[0:shape[0], 0:shape[1]] * step
    ax, ay, dx, dy = a[0], a[1], b[0] - a[0], b[1] - a[1]
    t = np.clip(((x - ax) * dx + (y - ay) * dy) / max(dx * dx + dy * dy, 1e-6), 0, 1)
    return np.hypot(x - ax - t * dx, y - ay - t * dy)


def assign(im, bones, trunk, aura):
    """픽셀마다 가장 가까운 뼈 번호 (0 = 몸통). 그림 안쪽 길로만 재고, 색이 바뀌는 선은 넘기 어렵게 한다."""
    a = np.asarray(im).astype(float)[::LOW, ::LOW]
    h, w = a.shape[:2]
    on = a[..., 3] > 60
    ids = np.arange(h * w).reshape(h, w)
    rs, cs, vs = [], [], []
    rgb = gaussian_filter(a[..., :3], (0.6, 0.6, 0))
    for dy, dx in ((0, 1), (1, 0), (1, 1), (1, -1)):
        s0, s1 = (slice(0, h - dy), slice(max(0, -dx), w - max(0, dx))), (slice(dy, h), slice(max(0, dx), w - max(0, -dx)))
        ok = on[s0] & on[s1]
        c = math.hypot(dx, dy) * LOW * (1 + np.abs(rgb[s0] - rgb[s1]).sum(-1) / 90)
        rs.append(ids[s0][ok]); cs.append(ids[s1][ok]); vs.append(c[ok])
    n = h * w
    g = coo_matrix((np.concatenate(vs), (np.concatenate(rs), np.concatenate(cs))), (n, n)).tocsr()
    cost = []
    for b in [dict(a=trunk[0], b=trunk[1], r=trunk[2])] + bones:
        d = seg_dist((h, w), b["a"], b["b"], LOW)
        core = (d < max(b["r"] * .55, LOW)) & on
        if not core.any():
            core = (d == np.where(on, d, 1e9).min())
        c = dijkstra(g, directed=False, indices=np.where(core.ravel())[0], min_only=True).reshape(h, w)
        reach = b.get("reach", 3.2 if b.get("role") in ("arm", "thigh", "shin") else 9e9)
        if aura and b.get("role") in ("head", "arm", "fore"):
            reach = min(reach, b.get("reach", 1.9))
        c = c / b["r"] ** .5
        c[seg_dist((h, w), b["a"], b["b"], LOW) > reach * b["r"]] = np.inf
        cost.append(c)
    cost = np.array(cost)
    lab = np.where(np.isfinite(cost.min(0)), cost.argmin(0), 0)
    H, W = im.height, im.width
    soft = [gaussian_filter((lab == i).astype(np.float32), .7) for i in range(len(cost))]
    full = np.array([zoom(s, LOW, order=1)[:H, :W] if s.shape[0] * LOW >= H else s for s in soft]).argmax(0)
    return full


def inside(shape, poly):
    m = Image.new("L", (shape[1], shape[0]))
    ImageDraw.Draw(m).polygon([tuple(p) for p in poly], fill=255)
    return np.asarray(m) > 0


def rejoin(lab, on, bones, trunk, aura):
    """제 뼈와 떨어진 조각(손 너머의 창끝 따위)은 가장 길게 맞닿은 쪽에 붙인다."""
    for _ in range(3):
        moved = False
        for i, b in enumerate([dict(a=trunk[0], b=trunk[1], r=trunk[2])] + bones):
            parts, n = label((lab == i) & on, np.ones((3, 3)))
            if n < 2 or (i == 0 and aura):
                continue
            core = np.bincount(parts[(seg_dist(lab.shape, b["a"], b["b"]) < b["r"] * .7) & (parts > 0)], minlength=n + 1)
            for h in b.get("hold", []):
                core += np.bincount(parts[(seg_dist(lab.shape, h[0], h[1]) < h[2]) & (parts > 0)], minlength=n + 1)
            for poly in b.get("cut", []) if b.get("role") in ("tool", "ground") else []:  # 손에 가려 끊긴 자루도 무기다
                core += np.bincount(parts[inside(lab.shape, poly) & (parts > 0)], minlength=n + 1)
            for j in range(1, n + 1):
                if core[j]:
                    continue
                m = parts == j
                ring = binary_dilation(m, iterations=3) & ~m & on
                if ring.any():
                    lab[m] = np.bincount(lab[ring]).argmax()
                    moved = True
        if not moved:
            break


def cut_pieces(im, s):
    """{뼈 이름: 조각}, "body" 는 남은 몸통. 가려져 있던 몸은 둘레 색으로 메운다."""
    src = np.asarray(im)
    bones, trunk = s["bones"], s["trunk"]
    pad = [(0, -src.shape[0] % LOW), (0, -src.shape[1] % LOW), (0, 0)]
    big = Image.fromarray(np.pad(src, pad))
    lab = assign(big, bones, trunk, s.get("aura", False))[:src.shape[0], :src.shape[1]].copy()
    for i, b in enumerate(bones):
        for poly in b.get("cut", []):
            lab[inside(lab.shape, poly) & (src[..., 3] > 0)] = i + 1
        for p, q, r in b.get("hold", []):  # 손에 든 것: 선에서 r 안쪽
            lab[(seg_dist(lab.shape, p, q) < r) & (src[..., 3] > 0)] = i + 1
        for poly in b.get("keep", []):  # 이 뼈가 가져가면 안 되는 곳 → 몸통
            lab[inside(lab.shape, poly) & (lab == i + 1)] = 0
    rejoin(lab, src[..., 3] > 60, bones, trunk, s.get("aura", False))
    order = {b["name"]: i + 1 for i, b in enumerate(bones)}
    out = {}
    for i, b in enumerate(bones):
        m = lab == i + 1
        joint = seg_dist(lab.shape, b["a"], b["a"]) < b["r"] * .95
        near = [0, order.get(b.get("up"), 0)] + [order[c["name"]] for c in bones if c.get("up") == b["name"]]
        m |= joint & np.isin(lab, near)  # 관절 둘레는 양쪽이 함께 가져 이음매가 벌어지지 않는다
        for c in bones:
            if c.get("up") == b["name"]:
                m |= (seg_dist(lab.shape, c["a"], c["a"]) < c["r"] * .95) & (lab == order[c["name"]])
        a = src.copy()
        a[~m] = 0
        for poly in b.get("mend", []):  # 무기를 떼어 낸 자리를 둘레 색으로 메운다
            patch(a, inside(lab.shape, poly) & (a[..., 3] < 200), a[..., 3] > 250)
        for poly, (dx, dy) in b.get("clone", []):  # 손에 가렸던 자루: 보이는 자루 조각을 옮겨 잇는다
            c = np.zeros_like(a)
            my, mx = np.where(inside(lab.shape, poly))
            c[my + dy, mx + dx] = src[my, mx]
            gap = a[..., 3] < 128
            a[gap] = c[gap]
        out[b["name"]] = a
    # 몸통: 팔·무기에 가려진 자리를 메운다
    behind = {i + 1 for i, b in enumerate(bones) if b["z"] < 0}
    hull = seg_dist(lab.shape, *trunk[:2]) < trunk[2]
    body = lab == 0
    for b in bones:
        if b.get("up", "body") == "body":
            body |= (seg_dist(lab.shape, b["a"], b["a"]) < b["r"] * .9) & (lab == order[b["name"]])
    a = src.copy()
    a[~body] = 0
    hole = hull & ~body & (src[..., 3] > 0) & ~np.isin(lab, list(behind))
    good = body & (src[..., 3] > 250)
    patch(a, hole, good)
    out["body"] = a
    # 다리·천도 앞의 팔과 무기에 가려진 곳을 메운다
    for i, b in enumerate(bones):
        if b["z"] >= 0 or b["role"] not in ("thigh", "shin", "cloth", "wing"):
            continue
        a = out[b["name"]]
        front = np.isin(lab, [j + 1 for j, o in enumerate(bones) if o["z"] > 0])
        hole = (seg_dist(lab.shape, b["a"], b["b"]) < b["r"]) & front & (a[..., 3] == 0)
        patch(a, hole, a[..., 3] > 250)
    return {k: Image.fromarray(v) for k, v in out.items()}


def patch(a, hole, good):
    if not hole.any() or not good.any():
        return
    _, (iy, ix) = distance_transform_edt(~good, return_indices=True)
    near = a[iy, ix, :3].astype(float)
    near = np.dstack([gaussian_filter(near[..., i], 2) for i in range(3)])
    a[hole, :3] = near[hole].round()
    a[hole, 3] = 255


def dress(im, face, look, ink):
    """표정: 눈을 감거나 크게 뜨고, 입을 벌린다. 살색은 그 얼굴에서 떠 온다."""
    big = Image.new("RGBA", (im.width * 4, im.height * 4))
    d, a = ImageDraw.Draw(big), np.asarray(im)
    def skin(x, y, r):
        p = a[max(0, int(y - r)):int(y + r) + 1, max(0, int(x - r)):int(x + r) + 1].reshape(-1, 4)
        p = p[p[:, 3] > 200]
        return (*(int(v) for v in np.median(p[:, :3], 0)), 255) if len(p) else (120, 90, 80, 255)
    dot = lambda x, y, rx, ry, c: d.ellipse([(x - rx) * 4, (y - ry) * 4, (x + rx) * 4, (y + ry) * 4], fill=c)
    line = lambda x, y, u, v, w, c: d.line([x * 4, y * 4, u * 4, v * 4], fill=c, width=round(w * 4))
    dark = (*ink, 255)
    eyes = face.get("eyes", [])
    mid = sum(e[0] for e in eyes) / max(1, len(eyes))
    for x, y, r in eyes:
        if look in ("shut", "pain"):
            dot(x, y, r * 1.25, r * .95, skin(x, y + r * 1.7, r * .5))
            t = 0 if look == "shut" or len(eyes) < 2 else (r * .45 if x < mid else -r * .45)
            line(x - r, y - t, x + r, y + t, max(2.4, r * .45), dark)
        elif look in ("wide", "shout"):
            if look == "wide":
                dot(x, y, r, r * .95, (246, 242, 234, 255))
                dot(x, y, r * .42, r * .55, dark)
            else:
                t = r * .5 if x < mid else -r * .5
                line(x - r * 1.2, y - r * 1.1 - t, x + r * 1.2, y - r * 1.1 + t, max(2.4, r * .45), dark)
    if "mouth" in face and look in ("shout", "wide", "pain"):
        x, y, r = face["mouth"]
        k = {"shout": 1, "wide": .7, "pain": .8}[look]
        dot(x, y, r * k, r * k * .8, (74, 18, 24, 255))
        if look != "wide":
            line(x - r * k * .6, y - r * k * .45, x + r * k * .6, y - r * k * .45, max(1.8, r * .3), (238, 230, 220, 255))
    im = im.copy()
    small = big.resize(im.size, Image.BOX)
    m = np.asarray(small).copy()
    m[..., 3] = np.minimum(m[..., 3], a[..., 3])
    im.alpha_composite(Image.fromarray(m))
    return im


def aff(deg, p, to=None, sx=1.0, sy=1.0):
    """p 를 축으로 돌려 to 로 옮기는 행렬"""
    t = math.radians(deg)
    c, s = math.cos(t), math.sin(t)
    m = np.eye(3)
    m[:2, :2] = np.array([[c, -s], [s, c]]) @ np.diag([sx, sy])
    m[:2, 2] = np.array(to if to is not None else p) - m[:2, :2] @ np.array(p)
    return m


def ang(a, b):
    """0 아래, 90 앞(오른쪽), 180 위"""
    return math.degrees(math.atan2(b[0] - a[0], b[1] - a[1]))


def near(d):
    return (d + 180) % 360 - 180


class Puppet:
    def __init__(self, im, s, k):
        self.s, self.scale = s, DOT * k
        self.bones = {b["name"]: b for b in s["bones"]}
        self.pieces = {}
        for n, p in cut_pieces(im, s).items():
            box = p.getbbox()
            if box:
                self.pieces[n] = (p.crop(box), box[:2])
        self.faces = {}
        self.poles = set()
        for n, (p, off) in self.pieces.items():
            b = self.bones.get(n, {})
            if b.get("role") == "fore":
                far = .9 * math.hypot(b["b"][0] - b["a"][0], b["b"][1] - b["a"][1])
                if b["b"][1] - off[1] > far * 1.6 and off[1] + p.height - b["b"][1] > far * 1.6:
                    self.poles.add(n)
        self.foot = s["foot"]

    def world(self, q):
        """자세 → 조각마다의 행렬 (그림 좌표)"""
        s, B = self.s, self.bones
        neck, hip, _ = s["trunk"]
        root = aff(q.get("tilt", 0), self.foot, (self.foot[0] + q.get("x", 0), self.foot[1] - q.get("y", 0)))
        W = {"root": root, "body": root @ aff(q.get("body", 0), hip, (hip[0] + q.get("hipx", 0), hip[1] + q.get("squat", 0)), sy=q.get("puff", 1))}
        legs = {}
        for n, b in B.items():
            if b["role"] == "thigh":
                shin = next((c for c in B.values() if c.get("up") == n), None)
                if shin:
                    legs[n] = shin
        def of(n):
            if n in W:
                return W[n]
            b = B[n]
            up = of(b.get("up", "body"))
            if n in legs and not q.get("limp"):
                shin = legs[n]
                foot = next((c for c in B.values() if c.get("up") == shin["name"]), None)
                P = np.linalg.inv(root) @ (up @ [*b["a"], 1])
                F = np.array(shin["b"], float) + q.get(n, (0, 0))
                a0, k0, f0 = map(np.array, (b["a"], shin["a"], shin["b"]))
                l1, l2 = np.hypot(*(k0 - a0)), np.hypot(*(f0 - k0))
                v = F - P[:2]
                D = max(np.hypot(*v), abs(l1 - l2) + 1)
                st = max(1, D / (l1 + l2) * 1.0001)
                l1, l2 = l1 * st, l2 * st
                side = np.cross(f0 - a0, k0 - a0)
                side = 1 if abs(side) < .04 * D * D and b.get("knee", 1) > 0 else np.sign(side) * -1 if side else 1
                c = np.clip((l1 * l1 + D * D - l2 * l2) / (2 * l1 * D), -1, 1)
                t = math.acos(c) * side
                u = v / D
                K = P[:2] + l1 * np.array([u[0] * math.cos(t) + u[1] * math.sin(t), -u[0] * math.sin(t) + u[1] * math.cos(t)])
                W[n] = root @ aff(near(ang(a0, k0) - ang(P[:2], K)), b["a"], P[:2], sx=1, sy=1)
                W[shin["name"]] = root @ aff(near(ang(k0, f0) - ang(K, F)), shin["a"], K)
                if foot:
                    W[foot["name"]] = root @ aff(0, foot["a"], F + np.array(foot["a"]) - f0)
                return W[n]
            if b["role"] == "skirt":  # 옷자락: 골반을 따라가되 밑단은 땅에 남는다
                P = np.linalg.inv(root) @ (up @ [*b["a"], 1])
                L = max(b["b"][1] - b["a"][1], 1)
                m = np.eye(3)
                m[1, 1] = (b["b"][1] - P[1]) / L
                m[0, 1] = -(P[0] - b["a"][0]) / L + q.get(n, 0) / L
                m[:2, 2] = P[:2] - m[:2, :2] @ np.array(b["a"])
                W[n] = root @ m
                return W[n]
            v = q.get(n, 0)
            if b["role"] == "ground":
                W[n] = up
                return up
            W[n] = up @ aff(v if np.isscalar(v) else v[0], b["a"], sx=q.get(n + "_s", 1), sy=q.get(n + "_s", 1))
            return W[n]
        for n in B:
            of(n)
        return W

    def draw(self, q, size, at):
        """at: 발밑이 놓일 자리(픽셀)"""
        W = self.world(q)
        k = self.scale
        view = np.array([[k, 0, at[0] - self.foot[0] * k], [0, k, at[1] - self.foot[1] * k], [0, 0, 1]])
        z = {n: b["z"] for n, b in self.bones.items()} | {"body": 0}
        out = Image.new("RGBA", size)
        host = next((n for n, b in self.bones.items() if b["role"] == "head" and b.get("face", True)), "body")
        for n in sorted(self.pieces, key=lambda n: z[n]):
            piece, off = self.pieces[n]
            if n == host and self.s.get("face") and q.get("face"):
                key = q["face"]
                if key not in self.faces:
                    f = self.s["face"]
                    loc = {"eyes": [(x - off[0], y - off[1], r) for x, y, r in f.get("eyes", [])]}
                    if "mouth" in f:
                        loc["mouth"] = (f["mouth"][0] - off[0], f["mouth"][1] - off[1], f["mouth"][2])
                    self.faces[key] = dress(piece, loc, key, f.get("ink", (28, 20, 24)))
                piece = self.faces[key]
            m = view @ W[n] @ np.array([[1, 0, off[0]], [0, 1, off[1]], [0, 0, 1]])
            c = m[:2, :2] @ np.array([[0, piece.width, 0, piece.width], [0, 0, piece.height, piece.height]]) + m[:2, 2:]
            x0, y0 = np.floor(c.min(1)).astype(int) - 1
            x1, y1 = np.ceil(c.max(1)).astype(int) + 1
            m2 = m.copy(); m2[:2, 2] -= (x0, y0)
            t = piece.convert("RGBa").transform((x1 - x0, y1 - y0), Image.AFFINE, tuple(np.linalg.inv(m2)[:2].ravel()), Image.BICUBIC).convert("RGBA")
            cx, cy = max(0, -x0), max(0, -y0)
            if cx < t.width and cy < t.height:
                out.alpha_composite(t, (max(0, x0), max(0, y0)), (int(cx), int(cy)))
        return out
