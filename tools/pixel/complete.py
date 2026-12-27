"""액자 끝에서 곧게 잘린 그림의 바깥쪽을 이어 만든다: 끊긴 변 근처의 원본 무늬를 바깥으로 늘여, 불룩한 테두리로 마무리한다."""
import numpy as np
from PIL import Image

# 어느 변을 얼마나 불룩하게 이을지. L 왼쪽, R 오른쪽, T 위, B 아래
OPEN = {
    "buddhist_garuda": dict(L=.3, R=.3), "buddhist_mahoraga": dict(L=.3), "daoist_cloud_beast": dict(R=.4), "daoist_iron_guard": dict(R=.2),
    "egyptian_isis_phantom": dict(L=.2), "egyptian_isis_phantom_p1": dict(L=.2), "egyptian_scarab": dict(L=.35), "egyptian_sekhmet_p2": dict(L=.3),
    "greek_erinyes": dict(L=.2, R=.2), "greek_erinyes_p1": dict(L=.2, R=.2), "greek_griffin_cub": dict(L=.3, R=.3), "greek_harpy": dict(L=.25, R=.25),
    "greek_lamia": dict(L=.3, R=.3), "greek_scylla": dict(L=.5, R=.5), "greek_snake": dict(R=.3), "greek_stymphalian_bird": dict(L=.3, R=.3, T=.35, B=.2),
    "japanese_dragon_serpent": dict(L=.35, R=.35), "japanese_koropokkuru": dict(T=.25, R=.25), "japanese_shuten_doji_p2": dict(L=.2),
    "japanese_ushi_oni": dict(L=.3), "norse_surtr": dict(L=.3),
}
TURN = {"R": 0, "T": 3, "L": 2, "B": 1}  # 그 변이 오른쪽에 오도록 돌리는 횟수 (np.rot90)


def runs(on, gap):
    """[시작, 끝) 구간들. gap 보다 좁은 틈은 이어 붙인다."""
    out = []
    for i in np.where(on)[0]:
        if out and i - out[-1][1] <= gap:
            out[-1][1] = i + 1
        else:
            out.append([i, i + 1])
    return out


def grow_right(a, bulge, least):
    """오른쪽 끝에 닿은 줄을 구간마다 불룩하게 늘인다. 안쪽 경계에서는 원래 배율 그대로라 이음매가 없다."""
    h, w = a.shape[:2]
    a = a.copy()
    edge = (a[:, -4:, 3] > 128).all(1)
    spans = [(s, e) for s, e in runs(edge, 4) if e - s >= least * h]
    far = int(max([bulge * (e - s) for s, e in spans], default=0)) + 2
    out = np.zeros((h, w + far, 4))
    pre = a.astype(float)
    pre[..., :3] *= pre[..., 3:] / 255
    out[:, :w] = pre
    for s, e in spans:
        n, y = e - s, np.arange(s, e)
        t = (y - s + .5) / n * 2 - 1
        ext = bulge * n * np.sqrt(np.clip(1 - np.abs(t) ** 2.4, 0, 1))
        band = min(max(bulge * n * 1.6, 12), w * .4)  # 늘일 안쪽 폭
        for yy, x in zip(y, ext):
            if x < 1:
                continue
            # u: 띠 안에서의 자리 0..1 → 원본 자리. 시작에서 기울기가 1 이 되게 한다
            m = band + x
            u = np.arange(0, int(m)) / m
            p = m / band
            src = w - 1 - band + band * (p * u + (1 - p) * u ** (p / (p - 1)) if p < 2 else u * (2 - u) if p == 2 else u)
            src = np.clip(src, 0, w - 1)
            i = np.floor(src).astype(int)
            f = (src - i)[:, None]
            row = pre[yy, i] * (1 - f) + pre[yy, np.minimum(i + 1, w - 1)] * f
            x0 = int(round(w - 1 - band))
            out[yy, x0:x0 + len(row)] = row
    al = out[..., 3:]
    out[..., :3] = np.where(al > 0, out[..., :3] * 255 / np.maximum(al, 1), 0)
    return out.clip(0, 255).round().astype(np.uint8)


def complete(im, sides, least=.05):
    """sides: {"L": 불룩한 정도, …}. 돌려주는 값: (그림, 왼쪽·위로 늘어난 픽셀)"""
    a, off = np.asarray(im.convert("RGBA")), [0, 0]
    for s, bulge in sides.items():
        before = a.shape
        a = np.rot90(grow_right(np.rot90(a, TURN[s]), bulge, least), -TURN[s])
        if s == "L":
            off[0] += a.shape[1] - before[1]
        if s == "T":
            off[1] += a.shape[0] - before[0]
    return Image.fromarray(np.ascontiguousarray(a)), tuple(off)
