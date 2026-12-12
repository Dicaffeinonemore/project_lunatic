"""AutoSprite 장에 남은 회색 얼룩을 지운다 (build_hero_atlas.py가 비에사 4차 시트에 쓴다).

AutoSprite는 머리카락 다발 사이 빈틈을 배경 대신 회색으로 칠하거나, 머리카락 둘레에 반투명
막(회색·검붉은색)을 남긴다. 게임 배경 위에서는 이것이 머리 주변의 회색 테두리로 보인다.

  pocket_mask  머리카락에 둘러싸인 불투명 회색 덩어리(주머니)와 그 가장자리 1px 섞임
  film_mask    불투명 몸에서 2px보다 떨어진 반투명 막
               - 회색 막: 작은 조각(FILM_PIECE_MAX px 이하)만. 큰 막은 연기·먼지 같은 효과라 남긴다
               - 어두운 막: 머리카락 12px 안에서만
갑옷·금속은 테두리가 머리카락이 아니어서 주머니로 잡히지 않는다.
scipy가 없어도 돌도록 numpy와 순수 파이썬 BFS만 쓴다.
"""
from itertools import product

import numpy as np

POCKET_MAX = 4000
FILM_PIECE_MAX = 2500


def label(mask):
    """8방향 연결 성분 번호 (0 = 배경)."""
    h, w = mask.shape
    lab = np.zeros((h, w), np.int32)
    n = 0
    ys, xs = np.nonzero(mask)
    for y0, x0 in zip(ys.tolist(), xs.tolist()):
        if lab[y0, x0]:
            continue
        n += 1
        stack = [(y0, x0)]
        lab[y0, x0] = n
        while stack:
            y, x = stack.pop()
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    ny, nx = y + dy, x + dx
                    if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not lab[ny, nx]:
                        lab[ny, nx] = n
                        stack.append((ny, nx))
    return lab, n


def dilate(m, n):
    for _ in range(n):
        g = m.copy()
        g[1:] |= m[:-1]; g[:-1] |= m[1:]; g[:, 1:] |= m[:, :-1]; g[:, :-1] |= m[:, 1:]
        g[1:, 1:] |= m[:-1, :-1]; g[:-1, :-1] |= m[1:, 1:]; g[1:, :-1] |= m[:-1, 1:]; g[:-1, 1:] |= m[1:, :-1]
        m = g
    return m


def _channels(im):
    r, g, b, a = [im[..., k].astype(np.int32) for k in range(4)]
    mx = np.maximum(np.maximum(r, g), b)
    mn = np.minimum(np.minimum(r, g), b)
    return r, g, b, a, mx, mn


def pocket_mask(im):
    r, g, b, a, mx, mn = _channels(im)
    cand = (a > 40) & (mx - mn <= 50) & (mx >= 100) & (mx <= 235)
    hair = (a > 40) & (r >= 45) & (r >= g * 2.2) & (r >= b * 1.8)
    blend = (a > 40) & (r - g >= 12) & (r - g <= 90) & (mx >= 100) & (mx <= 230) & (b >= g - 15)
    dark = (a > 40) & (mx < 60)
    clear = a <= 40
    lab, n = label(cand)
    if n == 0:
        return np.zeros_like(cand)
    h, w = cand.shape
    pad = np.pad(lab, 1)
    tot = np.zeros(n + 1); fh = np.zeros(n + 1); fo = np.zeros(n + 1)
    other = ~(hair | dark | clear | blend)
    for dy, dx in product((-1, 0, 1), (-1, 0, 1)):
        if dy == 0 and dx == 0:
            continue
        sh = pad[1 + dy:1 + dy + h, 1 + dx:1 + dx + w]
        edge = (sh > 0) & (lab == 0)
        idx = sh[edge]
        np.add.at(tot, idx, 1)
        np.add.at(fh, idx, hair[edge].astype(float))
        np.add.at(fo, idx, other[edge].astype(float))
    size = np.bincount(lab.ravel(), minlength=n + 1)
    with np.errstate(invalid="ignore", divide="ignore"):
        ph, po = fh / tot, fo / tot
    ok = ((ph >= 0.15) & (po <= 0.15)) | ((ph >= 0.35) & (po <= 0.3))
    keep = np.zeros(n + 1, bool)
    keep[1:] = (size[1:] <= POCKET_MAX) & ok[1:]
    m = keep[lab]
    # 주머니 가장자리의 분홍빛·회색 섞임 1px (밝은 피부·금속 하이라이트는 제외)
    grow = m.copy()
    grow[1:] |= m[:-1]; grow[:-1] |= m[1:]; grow[:, 1:] |= m[:, :-1]; grow[:, :-1] |= m[:, 1:]
    return m | (grow & (blend | cand))


def film_mask(im, keep_px=2):
    r, g, b, a, mx, mn = _channels(im)
    opaque = a >= 230
    semi = (a > 0) & (a < 230) & ~dilate(opaque, keep_px)
    gray = semi & (mx - mn <= 40) & (mx <= 200)
    if gray.any():
        lab, n = label(gray)
        size = np.bincount(lab.ravel(), minlength=n + 1)
        small = size <= FILM_PIECE_MAX
        small[0] = False
        gray = small[lab]
    hair = opaque & (r >= 45) & (r >= g * 2.2) & (r >= b * 1.8)
    dark = semi & (mx < 170) & dilate(hair, 12)
    return gray | dark


def clean(im):
    """RGBA uint8 배열 → 회색 얼룩을 투명하게 지운 복사본, 지운 픽셀 수."""
    m = pocket_mask(im) | film_mask(im)
    out = im.copy()
    out[m] = 0
    return out, int(m.sum())
