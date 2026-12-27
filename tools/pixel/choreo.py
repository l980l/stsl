"""캐릭터마다 따로 짜는 동작. 핵심 자세(key)를 적으면 사이를 이어 프레임을 만들고 flex.py 가 그린다.

key(tick, ease, **값): 앞 자세에서 tick 칸에 걸쳐 이 자세로 온다. 한 칸 = 1/FPS 초. 길이는 640 높이 그림의 픽셀.
  x 골반의 앞뒤, squat 골반이 내려간 만큼(-면 뜬다)
  F=(앞뒤, 들기, 발목) K=뒷발: 처음 선 자리에서 잰 땅 위의 위치라 x 가 바뀌어도 디딘 발은 미끄러지지 않는다. 발목 + 이면 뒤꿈치를 든다
  pelvis 골반, body 가슴, curl 등의 굽이, head 머리: 화면 기준, 0 곧게, + 앞으로 숙임. twist 몸통 비틀기(+ 면 뒤쪽 어깨가 앞으로)
  손 A=(어깨에서 본 방향, 거리) B=…: 거리는 팔 길이의 몇 배(.4 바짝 굽힘 ~ .95 거의 폄). bow=(±1, ±1) 팔꿈치가 나오는 쪽
     팔이 넷이면 C D 도 있다. 땅을 짚은 팔(네발짐승의 앞발)은 발처럼 (앞뒤, 들기, 발목) 세 값이다
  무기 T U = 화면 기준 각도. 이어지는 값이라 230 → 40 은 머리 위를 지나 앞으로 내려친다. grab 다른 손으로 자루를 잡는 정도, pull 활시위를 손까지 당긴 정도
  방향은 모두 0 아래, 90 앞, 180 위, 270 뒤.
  face, hide, z, tail wing cloth limb spine 끝의 휨
  arc=("T", 넓이) 오는 동안 무기가 지나간 자리를 남긴다. hit=True 맞는 순간. hold 멈춤
"""
import numpy as np
from PIL import Image, ImageDraw
from skeleton import ang
from flex import Flex

FPS = 24
EASE = {
    "lin": lambda t: t, "in": lambda t: t ** 2.4, "out": lambda t: 1 - (1 - t) ** 2.6,
    "io": lambda t: t * t * (3 - 2 * t), "snap": lambda t: 1 - (1 - t) ** 5, "over": lambda t: 1 + 2.7 * (t - 1) ** 3 + 1.7 * (t - 1) ** 2,
}
ZERO = dict(x=0, squat=0, F=(0, 0, 0), K=(0, 0, 0), pelvis=0, body=0, curl=0, head=0, twist=0, puff=1, grab=0, pull=0, bow=(1, 1),
            wing=0, tail=0, spine=0, cloth=0, limb=0, jaw=0, face="", hide={}, z={})
CTRL = ("tick", "ease", "arc", "hit", "hold", "rest")
LIGHT = np.array([(250, 253, 255), (150, 200, 232)])


def key(tick, ease="io", **v):
    return dict(tick=tick, ease=ease, **v)


def mix(a, b, e):
    if isinstance(b, (str, bool, dict)):
        return b
    return tuple(p + (q - p) * e for p, q in zip(a, b)) if isinstance(b, tuple) else a + (b - a) * e


def arm_weapons(s):
    """아래팔의 hold 로만 적힌 무기를 손에 쥔 단단한 무기(tool)로 바꾼다. 이미 tool 이 있거나 keep_hold 면 그대로 둔다"""
    if s.get("keep_hold") or any(b["role"] == "tool" for b in s["bones"]):
        return
    keys = iter("TU")
    for f in [b for b in s["bones"] if b["role"] == "fore" and b.get("hold")][:2]:
        hand = np.array(f["b"], float)
        ends = [np.array(p, float) for h in f["hold"] for p in h[:2]]
        tip = max(ends, key=lambda p: np.hypot(*(p - hand)))
        if np.hypot(*(tip - hand)) < 40:
            continue
        s["bones"].append(dict(name="tool" + f["name"][-1], key=next(keys), role="tool", hand=f["name"][-1], up=f["name"], a=tuple(hand), b=tuple(tip), r=1, z=f["z"] - .05, hold=f.pop("hold")))


def letter_arms(s):
    """팔의 이름 끝을 A B C D 로 맞추고, 땅을 짚은 팔(네발짐승의 앞발)에 plant 를 단다"""
    arms = [b for b in s["bones"] if b["role"] == "arm"]
    free = [c for c in "ABCDEFGH" if c not in {b["name"][-1] for b in arms}]
    for b in arms:
        fore = [f for f in s["bones"] if f.get("up") == b["name"] and f["role"] == "fore"]
        if b["name"][-1] not in "ABCDEFGH":
            old, b["name"] = b["name"], "arm" + free.pop(0)
            for o in s["bones"]:
                if o.get("up") == old:
                    o["up"] = b["name"]
        for f in fore:
            old, f["name"] = f["name"], "fore" + b["name"][-1]
            for o in s["bones"]:
                if o.get("up") == old:
                    o["up"] = f["name"]
            b.setdefault("plant", f["b"][1] > s["foot"][1] - 45)


class Stage:
    def __init__(self, im, s, k, twos=False):
        """twos: 천천히 움직이는 자세는 두 칸에 한 장만 그린다 (수가 많은 적의 그림 크기를 줄인다)"""
        letter_arms(s)
        arm_weapons(s)
        self.twos = twos
        self.p = Flex(im, s, k)
        self.rest = dict(ZERO)
        for b in s["bones"]:
            if b["role"] == "arm":
                f = next((f for f in s["bones"] if f.get("up") == b["name"] and f["role"] == "fore"), None)
                if f and b["plant"]:
                    self.rest[b["name"][-1]] = (0, 0, 0)
                elif f:
                    L = sum(np.hypot(*np.subtract(o["b"], o["a"])) for o in (b, f))
                    self.rest[b["name"][-1]] = (ang(b["a"], f["b"]), float(np.hypot(*np.subtract(f["b"], b["a"])) / L))
            if b["role"] == "tool":
                self.rest[b["key"]] = b.get("rest", ang(b["a"], b["b"]))
        self.feet = ["F", "K"] + [b["name"][-1] for b in s["bones"] if b["role"] == "arm" and b["plant"]]
        self.tool = {b["key"]: b for b in s["bones"] if b["role"] == "tool"}

    def frames(self, keys):
        """[(자세, 칸, 맞는 순간, 칼빛)]"""
        out, now = [], dict(self.rest)
        for k in keys:
            to = dict(self.rest) if k.get("rest") else {**now, **{n: v for n, v in k.items() if n not in CTRL}}
            n, ease = k["tick"], EASE[k["ease"]]
            pose = lambda t: {a: mix(now.get(a, v), v, ease(t)) for a, v in to.items()}
            step = 2 if self.twos and n > 3 and not k.get("arc") else 1
            for i in range(step, n + 1, step) if n % step == 0 else [*range(step, n, step), n]:
                light = None
                if k.get("arc"):
                    light = [pose(q) for q in np.linspace(max(0, (i - 1.6) / n), i / n, 13)], *k["arc"], 0
                out.append([pose(i / n), step if i % step == 0 else 1, bool(k.get("hit") and i == n), light])
            left = k.get("hold", 0)
            for fade in (.45, .75):  # 멈춘 동안 칼빛이 가늘어지며 사라진다
                if left > 1 and light:
                    out.append([out[-1][0], 1, False, (*light[:3], fade)])
                    left -= 1
            if left and light:
                out.append([out[-1][0], left, False, None])
            elif left:
                out[-1][1] += left
            now = to
        return out

    def origin(self, v):
        """이 프레임을 옮길 거리 (앞, 위): 시트에는 몸을 가운데 두고 그린다"""
        return v["x"], max(0, min(v[f][1] for f in self.feet))

    def center(self, v):
        x, y = self.origin(v)
        return {**v, "x": 0, "squat": v["squat"] + y, **{f: (v[f][0] - x, v[f][1] - y, v[f][2]) for f in self.feet}}

    def draw(self, v, size, at, t=0.0):
        return self.p.draw(self.center(v), size, at, t)

    def light(self, light, v, size, at):
        """칼빛 층(도트로 줄이기 전): 바깥은 희고 안쪽은 푸르다"""
        poses, name, wide, fade = light
        o = Image.new("RGBA", size)
        x, y = self.origin(v)
        poses = poses[int(fade * (len(poses) - 3)):]
        tip, inn, mid = [], [], []
        for i, q in enumerate(poses):
            self.p.pose({**q, "x": q["x"] - x, "squat": q["squat"] + y, **{f: (q[f][0] - x, q[f][1] - y, q[f][2]) for f in self.feet}})
            w = wide * .5 * (1 - fade * .7) * (i / (len(poses) - 1)) ** 1.2
            for arr, f in ((tip, 1), (mid, 1 - w * .45), (inn, 1 - w)):
                arr.append(tuple((self.p.grip_point(self.tool[name], f) - self.p.foot) * self.p.scale + at))
        d = ImageDraw.Draw(o)
        d.polygon(tip + inn[::-1], fill=(*LIGHT[1], 255))
        d.polygon(tip + mid[::-1], fill=(*LIGHT[0], 255))
        return o
