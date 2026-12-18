"""Découpe la planche de 12 avatars (PNG transparent, 2 rangées x 6) en 12 fichiers.

Principe : on casse les contacts à la jonction des deux rangées, on étiquette les
12 personnages, puis chaque pixel visible est attribué au personnage le plus proche.
"""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

SRC, OUT = sys.argv[1], sys.argv[2]
TARGET_H = 900   # hauteur commune de chaque avatar (px)
PAD = 8          # marge transparente autour de chaque personnage
MIN_BODY = 20000  # taille minimale (px) d'un vrai personnage

img = Image.open(SRC).convert("RGBA")
rgba = np.array(img)
mask = rgba[..., 3] > 10
H, W = mask.shape

# 1) jonction des rangées : ligne la moins remplie près du milieu
rows = mask.sum(axis=1)
lo, hi = H // 2 - 80, H // 2 + 80
cut = lo + int(np.argmin(rows[lo:hi]))
print("jonction des rangées : y =", cut)

# 2) étiquetage des personnages (contacts entre rangées coupés temporairement)
cut_mask = mask.copy()
cut_mask[cut - 1:cut + 2, :] = False
lab, n = ndi.label(cut_mask, structure=np.ones((3, 3)))
sizes = ndi.sum(cut_mask, lab, range(1, n + 1))
bodies = [i + 1 for i, s in enumerate(sizes) if s > MIN_BODY]
print("personnages détectés :", len(bodies))
assert len(bodies) == 12, "il doit y avoir exactement 12 avatars"

# 3) chaque pixel visible est attribué au corps le plus proche
body_map = np.where(np.isin(lab, bodies), lab, 0)
_, (iy, ix) = ndi.distance_transform_edt(body_map == 0, return_indices=True)
owner = np.where(mask, body_map[iy, ix], 0)

# 4) ordre de lecture : rangée du haut puis rangée du bas, de gauche à droite
info = []
for b in bodies:
    ys, xs = np.where(owner == b)
    info.append((b, xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))
info.sort(key=lambda t: (0 if (t[2] + t[4]) / 2 < cut else 1, t[1]))

for i, (b, x0, y0, x1, y1) in enumerate(info, 1):
    piece = rgba.copy()
    piece[owner != b, 3] = 0                      # efface les voisins
    crop = Image.fromarray(piece).crop((x0, y0, x1, y1))
    canvas = Image.new("RGBA", (crop.width + 2 * PAD, crop.height + 2 * PAD), (0, 0, 0, 0))
    canvas.paste(crop, (PAD, PAD))
    s = TARGET_H / canvas.height
    canvas = canvas.resize((round(canvas.width * s), TARGET_H), Image.LANCZOS)
    path = f"{OUT}/avatar_{i:02d}.png"
    canvas.save(path, optimize=True)
    print(f"avatar_{i:02d}", (x0, y0, x1, y1), "->", canvas.size)
