"""Offline horizontal signal probe, PyMuPDF. No book data or screen capture."""
import pymupdf as mu


def scale(row, width):
    pix = mu.Pixmap(mu.csGRAY, len(row), 8, row * 8, False)
    clip = mu.mupdf.FzIrect(0, 0, width, 8)
    raw = mu.mupdf.fz_scale_pixmap(pix.this, 0, 0, width, 8, clip)
    out = mu.Pixmap(raw)
    return out.samples[:width * out.n:out.n]


def modulation(row):
    # Mean adjacent gray-level difference away from padded borders.
    return sum(abs(row[i] - row[i-1]) for i in range(64, 1008)) / 944


# 2144 x 2896, 2-pixel vertical ink and paper stripes. Contrast boost off.
# Previous fit: 1255 x 1696 on a 1272-wide white canvas, then 1072-wide.
row = bytes([0, 0, 255, 255]) * 536
width = int(2144 * 1696 / 2896)
left = (1272 - width) // 2
canvas = bytes([255]) * left + scale(row, width) + bytes([255]) * (1272 - width - left)
old = modulation(scale(canvas, 1072))
new = modulation(scale(row, 1072))
print(f"MuPDF {mu.VersionFitz} | synthetic adjacent gray delta: {old:.1f} -> {new:.1f}")
assert new > old


# Match the Lanczos probe dimensions. Desktop timings include different runtime
# overheads and are not measurements of Kindle or its installed MuPDF build.
from statistics import median
from time import perf_counter

for w, h, dw, dh in [(2144, 2896, 1072, 1448), (1800, 2400, 1272, 1696)]:
    pix = mu.Pixmap(mu.csGRAY, w, h, bytes([0, 0, 255, 255]) * (w*h//4), False)
    clip = mu.mupdf.FzIrect(0, 0, dw, dh)
    times = []
    for _ in range(5):
        start = perf_counter()
        raw = mu.mupdf.fz_scale_pixmap(pix.this, 0, 0, dw, dh, clip)
        times.append((perf_counter() - start)*1000)
    out = mu.Pixmap(raw)
    values = out.samples[:dw*out.n:out.n]
    delta = sum(abs(values[i]-values[i-1]) for i in range(64, dw-64))/(dw-128)
    print(f"{w}x{h} -> {dw}x{dh}: {median(times):.1f} ms median, delta {delta:.1f}")
