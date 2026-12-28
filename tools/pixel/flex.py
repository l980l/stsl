"""휘는 인형: 조각을 돌려 붙이지 않고 그림을 뼈의 곡선을 따라 휜다. 몸통·목은 활처럼, 팔꿈치·무릎은 이음새 없이 둥글게 굽는다.

자세는 모두 화면 기준(그림 픽셀)이다. 각도: 0 아래, 90 앞, 180 위. 몸통 body·head 는 0 곧게 섬, + 앞으로 숙임.
"""
import math
import numpy as np
from pathlib import Path
from PIL import Image, ImageDraw
from skeleton import DOT, ang, cut_pieces, dress, near

WEAPONS = Path(__file__).resolve().parent / "cut/weapons"  # 카드 그림에서 오려 온 무기
SOFT = ("tail", "cloth", "limb", "spine", "wing")


def rot(deg):
    t = np.radians(deg)
    return np.cos(t), np.sin(t)


def turn(v, deg):
    c, s = rot(deg)
    return np.stack([v[..., 0] * c - v[..., 1] * s, v[..., 0] * s + v[..., 1] * c], -1)


def ramp(t, a, b):
    t = np.clip((t - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ik(S, G, l1, l2, side):
    """어깨 S 에서 손 G 까지: (관절, 닿은 끝). side +1 이면 관절이 앞으로 나온다"""
    d = np.subtract(G, S).astype(float)
    D = max(np.hypot(*d), 1e-6)
    m = np.clip(D, abs(l1 - l2) + 1, (l1 + l2) * .998)
    G = S + d / D * m
    u = d / D
    a = (l1 * l1 + m * m - l2 * l2) / (2 * l1 * m)
    h = l1 * math.sqrt(max(0, 1 - a * a))
    return S + u * l1 * a + np.array([u[1], -u[0]]) * h * side, G


class Flex:
    def __init__(self, im, s, k):
        self.s, self.scale, self.foot = s, DOT * k, np.array(s["foot"], float)
        self.B = {b["name"]: b for b in s["bones"]}
        raw = {n: np.asarray(p) for n, p in cut_pieces(im, {**s, "bones": [b for b in s["bones"] if not b.get("image")]}).items()}
        raw.update({b["name"]: np.asarray(Image.open(WEAPONS / b["image"]).convert("RGBA")) for b in s["bones"] if b.get("image")})  # a·b 는 그 그림의 좌표
        up = lambda n: self.B[n].get("up")
        host = {}
        for n, b in self.B.items():  # 팔과 다리는 한 장으로 잇는다
            r = n
            while self.B[r]["role"] in ("fore", "shin", "foot"):
                r = up(r)
            host[n] = r
        self.limb = {}
        for n, r in host.items():
            self.limb.setdefault(r, {})[self.B[n]["role"]] = self.B[n]
        whole = {"body": raw["body"]}
        for n, r in host.items():
            if self.B[n].get("copy"):
                continue
            a = raw[n]
            whole[r] = np.where((a[..., 3:] > whole[r][..., 3:]), a, whole[r]) if r in whole else a
        for n, b in self.B.items():
            if b.get("copy"):
                whole[n] = whole[b["copy"]]
        self.pix = {}
        for n, a in whole.items():
            y, x = np.where(a[..., 3] > 8)
            if len(x):
                self.pix[n] = (np.stack([x, y], -1).astype(float), a, a[y, x].astype(float))
        self.z = {"body": 0, **{r: self.B[r]["z"] for r in self.limb}}
        self.z.update({r: max(b["z"] for b in L.values()) for r, L in self.limb.items() if "fore" in L})
        self.faces = {}
        neck, hip, self.R = np.array(s["trunk"][0], float), np.array(s["trunk"][1], float), float(s["trunk"][2])
        self.hip, self.L = hip, np.hypot(*(neck - hip))
        self.d = (neck - hip) / self.L
        self.n = np.array([-self.d[1], self.d[0]])  # 앞(오른쪽)

    # ── 몸통과 목 ──
    def spine(self, v):
        t = np.linspace(-1.5, 3, 451)
        th = v["pelvis"] + (v["body"] - v["pelvis"]) * ramp(t, -.05, .95) + v["curl"] * ramp(t, .35, 1)
        chest = v["body"] + v["curl"]
        th = th + (v["head"] - chest) * ramp(t, .93, 1.26)
        dv = turn(np.tile(self.d, (len(t), 1)), th) * (self.L * .01) * np.where((t > 0) & (t < 1), v["puff"], 1)[:, None]
        C = np.cumsum(dv, 0)
        C -= C[150]
        C += self.hip + [v["x"], v["squat"]]
        return t, th, C

    def trunk(self, P, sp, v, wide=1.0):
        t, th, C = sp
        q = np.atleast_2d(P) - self.hip
        a, n = q @ self.d / self.L, q @ self.n
        R = self.R * 1.1 * wide
        ph = np.arcsin(np.clip(n / R, -1, 1))
        tw = np.radians(v["twist"]) * ramp(a, .05, .75) * (1 - .6 * ramp(a, 1, 1.25))
        n = n + R * (np.sin(np.clip(ph + tw, -1.6, 1.6)) - np.sin(ph))
        g = np.interp(a, t, th)
        base = np.stack([np.interp(a, t, C[:, 0]), np.interp(a, t, C[:, 1])], -1)
        return base + turn(np.outer(n, self.n), g), g

    # ── 뼈마다의 휨 ──
    def pose(self, v, at=0.0):
        sp = self.spine(v)
        T = {"body": lambda P: self.trunk(P, sp, v)}
        self.hand = {}
        order = sorted(self.limb, key=lambda r: (self.B[r]["role"] == "tool", self.B[r].get("hand") != "A"))
        tools = {b["key"]: b for b in self.B.values() if b["role"] == "tool"}

        def grip_point(b, f):
            a, e = np.array(b["a"], float), np.array(b["b"], float)
            c, s_ = rot(ang(a, e) - v[b["key"]])
            d = (e - a) * f * b.get("size", 1)
            return self.hand[b["hand"]] + [d[0] * c - d[1] * s_, d[0] * s_ + d[1] * c]
        self.grip_point = grip_point
        arms = sorted((r for r in order if self.B[r]["role"] == "arm"), key=lambda r: r[-1] != next((b["hand"] for b in tools.values() if not b.get("hidden")), "A"))
        for r in arms:
            L, k = self.limb[r], r[-1]
            if "fore" not in L:
                continue
            u, f = L["arm"], L["fore"]
            S = self.trunk(u["a"], sp, v, 1.25)[0][0]
            A, E, H = (np.array(p, float) for p in (u["a"], f["a"], f["b"]))
            l1, l2 = np.hypot(*(E - A)), np.hypot(*(H - E))
            if len(v[k]) == 3:  # 땅을 짚은 앞발
                G = H + [v[k][0], -v[k][1]]
            else:
                g, dist = v[k]
                G = S + dist * (l1 + l2) * np.array([math.sin(math.radians(g)), math.cos(math.radians(g))])
            w = v["grab"] if k != arms[0][-1] else 0
            if w > .01:
                b = next(b for b in tools.values() if b["hand"] != k)
                G = G + (grip_point(b, b.get("second", .1)) - G) * w
            side = -v["bow"][0 if k == "A" else 1] * u.get("bow", 1)
            E2, G = ik(S, G, l1, l2, side)
            self.hand[k] = G
            r1, r2 = ang(A, E) - ang(S, E2), ang(E, H) - ang(E2, G)
            r2 = r1 + near(r2 - r1)
            T[r] = self.bend(E, E2, r1, r2, (E - A) / l1 + (H - E) / l2, u["r"])
        legs = sorted((r for r in order if self.B[r]["role"] == "thigh"), key=lambda r: -self.B[r]["b"][0])
        for i, r in enumerate(legs):
            L = self.limb[r]
            if "shin" not in L:
                continue
            half = "F" if i < (len(legs) + 1) // 2 else "K"
            X, lift, toe = v[half]
            A, K, F = (np.array(p, float) for p in (L["thigh"]["a"], L["shin"]["a"], L["shin"]["b"]))
            S = self.trunk(A, sp, v)[0][0]
            l1, l2 = np.hypot(*(K - A)), np.hypot(*(F - K))
            heel = L["foot"]["b"] if "foot" in L else F
            pivot = np.array(heel, float)  # 발끝을 딛고 뒤꿈치를 든다
            G = pivot + [X, -lift] + turn(F - pivot, toe)
            K2, G2 = ik(S, G, l1, l2, 1 if L["thigh"].get("knee", 1) > 0 else -1)
            r1, r2 = ang(A, K) - ang(S, K2), ang(K, F) - ang(K2, G2)
            r2 = r1 + near(r2 - r1)
            T[r] = self.bend(K, K2, r1, r2, (K - A) / l1 + (F - K) / l2, L["thigh"]["r"], (F, G2, r2 + near(toe - r2), L["shin"]["r"] * .5) if "foot" in L else None)
        for r in order:
            b = self.B[r]
            if r in T:
                continue
            a, e = np.array(b["a"], float), np.array(b["b"], float)
            if b["role"] == "head" and b.get("up") in (None, "body"):
                T[r] = T["body"]
            elif b["role"] == "tool":
                T[r] = self.stiff(b, a, e, self.hand[b["hand"]], ang(a, e) - v[b["key"]])
            elif b["role"] == "skirt":
                T[r] = self.robe(b, a, e, sp, v)
        for r in order:  # 꼬리·날개·천: 붙은 곳에서 시작해 끝으로 갈수록 더 휜다
            if r not in T:
                T[r] = self.soft(self.B[r], T, v, at)
        return T

    def bend(self, J, J2, r1, r2, axis, r, end=None):
        axis = axis / np.hypot(*axis)
        def f(P):
            P = np.atleast_2d(P)
            g = r1 + (r2 - r1) * ramp((P - J) @ axis, -r * .9, r * .9)
            Q = J2 + turn(P - J, g)
            if end:
                F, G, toe, w = end
                k = ramp((P - F) @ np.array([.25, .97]), -w, w * .4)
                g3 = r2 + (toe - r2) * k
                on = (P - F) @ axis > -w
                Q = np.where(on[:, None], G + turn(P - F, g3), Q)
            return Q, g
        return f

    def stiff(self, b, a, e, at, g):
        """무기는 휘지 않는다. axis=[(손에서의 거리, 원래 그림의 휜 정도)] 로 그림에 있던 휨까지 편다"""
        L = np.hypot(*(e - a))
        u = (e - a) / L
        n = np.array([-u[1], u[0]])
        ax = np.array(b.get("axis", [(0, 0), (1, 0)]), float)
        def f(P):
            P = np.atleast_2d(P)
            t, m = (P - a) @ u, (P - a) @ n
            m = (m - np.interp(t, ax[:, 0], ax[:, 1])) * b.get("thick", 1)
            return at + turn(np.outer(t, u) + np.outer(m, n), g) * b.get("size", 1), np.full(len(P), g)
        return f

    def robe(self, b, a, e, sp, v):
        X, lift, _ = v[b.get("leg", "F")] if b.get("leg") else tuple((p + q) / 2 for p, q in zip(v["F"], v["K"]))
        def f(P):
            P = np.atleast_2d(P)
            w = np.clip((P[:, 1] - a[1]) / (e[1] - a[1]), 0, 1)
            top, g = self.trunk(np.stack([P[:, 0], np.minimum(P[:, 1], a[1])], -1), sp, v)
            hem = np.stack([P[:, 0] + X, np.full(len(P), e[1] - lift)], -1)
            w2 = w[:, None]
            x = top[:, :1] + (hem[:, :1] - top[:, :1]) * w2 ** 1.4
            y = top[:, 1:] + (hem[:, 1:] - top[:, 1:]) * w2 + np.maximum(P[:, 1:] - e[1], 0)
            return np.hstack([x, y]), g * (1 - w)
        return f

    def soft(self, b, T, v, at):
        a, e = np.array(b["a"], float), np.array(b["b"], float)
        L = max(np.hypot(*(e - a)), 1)
        u = (e - a) / L
        up = b.get("up") or "body"
        for r, group in self.limb.items():
            if any(o["name"] == up for o in group.values()):
                up = r
        base, g0 = T[up](a) if up in T else T["body"](a)
        if b["role"] in ("ground", "head"):  # 몸이 휘는 뱀의 머리는 up 에 적은 뼈의 끝을 따라간다
            g0 = g0 + (v["head"] if b["role"] == "head" else 0)

            def f(P):
                return base[0] + turn(np.atleast_2d(P) - a, g0[0]), g0
            return f
        amp = v.get(b["role"], 0) * (1 if b["role"] != "wing" or b["b"][0] < b["a"][0] else -1) + v.get(b["name"], 0)
        i = sum(map(ord, b["name"]))
        live = {"tail": 9, "cloth": 7, "limb": 4, "spine": 3, "wing": 4}.get(b["role"], 0) * math.sin(at + i)
        t = np.linspace(-.5, 1.6, 211)
        k = .35 if b["role"] == "wing" else 1
        th = g0[0] + (amp + live) * ((1 - k) + k * 1.6 * np.clip(t, 0, 1.3))
        C = np.cumsum(turn(np.tile(u, (len(t), 1)), th) * L * .01, 0)
        C += base[0] - C[50]
        n = np.array([-u[1], u[0]])
        def f(P):
            q = np.atleast_2d(P) - a
            s, m = q @ u / L, q @ n
            g = np.interp(s, t, th)
            return np.stack([np.interp(s, t, C[:, 0]), np.interp(s, t, C[:, 1])], -1) + turn(np.outer(m, n), g), g
        return f

    # ── 그리기 ──
    def draw(self, v, size, at, t=0.0):
        T = self.pose(v, t)
        W, H = size
        out = np.zeros((H, W, 4))
        k = self.scale
        fine = max(1, math.ceil(k / .62))
        off = (np.arange(fine) + .5) / fine - .5
        host = next((n for n, b in self.B.items() if b["role"] == "head" and b.get("face", True)), "body")
        for n in sorted(self.pix, key=lambda n: v.get("z", {}).get(n, self.z[n])):
            if v.get("hide", {}).get(n, self.B.get(n, {}).get("hidden", False)):
                continue
            P, a, c = self.pix[n]
            if n == host and self.s.get("face") and v.get("face"):
                key = v["face"]
                if key not in self.faces:
                    f = self.s["face"]
                    im = np.asarray(dress(Image.fromarray(a), f, key, f.get("ink", (28, 20, 24))))
                    self.faces[key] = im[P[:, 1].astype(int), P[:, 0].astype(int)].astype(float)
                c = self.faces[key]
            Q = np.concatenate([(T[n](P + [ox, oy])[0] - self.foot) * k + at for oy in off for ox in off]).astype(np.float32) - .5
            tint = np.tile(c, (fine * fine, 1)).astype(np.float32)
            lo = np.maximum(np.floor(Q.min(0)).astype(int), 0)
            hi = np.minimum(np.floor(Q.max(0)).astype(int) + 2, (W, H))
            w_, h_ = hi - lo
            if w_ < 1 or h_ < 1:
                continue
            Q -= lo
            base = np.floor(Q).astype(int)
            fr = Q - base
            col = np.zeros((h_ * w_, 4))
            for dx in (0, 1):
                for dy in (0, 1):
                    w = np.abs(1 - dx - fr[:, 0]) * np.abs(1 - dy - fr[:, 1]) * tint[:, 3] / 255
                    X, Y = base[:, 0] + dx, base[:, 1] + dy
                    ok = (X >= 0) & (X < w_) & (Y >= 0) & (Y < h_)
                    i, w = Y[ok] * w_ + X[ok], w[ok]
                    for j in range(3):
                        col[:, j] += np.bincount(i, w * tint[ok, j], h_ * w_)
                    col[:, 3] += np.bincount(i, w, h_ * w_)
            m = col[:, 3]
            rgb = (col[:, :3] / np.maximum(m, 1e-6)[:, None]).reshape(h_, w_, 3)
            al = np.clip(m * (k / fine) ** 2 / .5 - .15, 0, 1).reshape(h_, w_, 1)
            box = out[lo[1]:hi[1], lo[0]:hi[0]]
            box[..., :3] = rgb * al + box[..., :3] * (1 - al)
            box[..., 3:] = al + box[..., 3:] * (1 - al)
        for g in self.s.get("strings", []):  # 활시위: 활의 두 끝을 잇고, pull 만큼 당기는 손까지 끌려온다
            if v.get("hide", {}).get(g["tool"], self.B[g["tool"]].get("hidden", False)):
                continue
            p, q = (T[g["tool"]](np.array(e, float))[0][0] for e in (g["a"], g["b"]))
            m = (p + q) / 2
            m = m + (self.hand[g["hand"]] - m) * v.get("pull", 0)
            line = Image.new("L", size)
            ImageDraw.Draw(line).line([tuple((o - self.foot) * k + at) for o in (p, m, q)], fill=255, width=DOT + 1, joint="curve")
            al = np.asarray(line)[..., None] / 255
            out[..., :3] = np.array(g.get("color", (214, 204, 180))) * al + out[..., :3] * (1 - al)
            out[..., 3:] = al + out[..., 3:] * (1 - al)
        a = out[..., 3:]
        rgb = np.where(a > 1e-3, out[..., :3] / np.maximum(a, 1e-3), 0)
        return Image.fromarray(np.dstack([rgb.clip(0, 255), out[..., 3] * 255]).round().astype(np.uint8))
