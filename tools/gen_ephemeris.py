"""Generate assets/data/ephemeris.bin - a compact Chebyshev ephemeris.

Source data: NASA/JPL DE440s (public domain), read with Skyfield (MIT).
Result: for Sun, Moon, Mercury..Saturn, the geocentric APPARENT ecliptic
longitude (light time, deflection and aberration applied) referred to the MEAN
equinox of date (no nutation), as a function of UT. This is the convention
used for Vedic sidereal work: sidereal = this longitude - mean Lahiri ayanamsa.

Delta-T (TT - UT1) from Skyfield's tables is baked into the fit, so the app
needs no Delta-T code.

Usage:
    python tools/gen_ephemeris.py <dir with de440s.bsp> assets/data/ephemeris.bin

File format (little endian):
    char[4] 'GVEP', u32 version(=1), f64 jdStart, f64 jdEnd, u32 nBodies
    nBodies x { u32 bodyId, f64 segDays, u32 nCoef, u32 nSeg, u32 dataOffset }
    data: per body, nSeg records of { f64 c0, f32 c1..c(nCoef-1) }
Body ids: 0 Sun, 1 Moon, 2 Mercury, 3 Venus, 4 Mars, 5 Jupiter, 6 Saturn.
Longitude(jd) = sum_k c_k T_k(x), x in [-1, 1] across the segment (degrees,
unwrapped within the segment; callers normalise to 0..360).
"""
import struct
import sys
from pathlib import Path

import numpy as np
from skyfield.api import Loader
from skyfield.nutationlib import mean_obliquity
from skyfield.precessionlib import compute_precession

src_dir, out_path = Path(sys.argv[1]), Path(sys.argv[2])
load = Loader(str(src_dir))
eph = load("de440s.bsp")
ts = load.timescale()
earth = eph["earth"]

BODIES = [
    (0, "sun", "sun", 32, 10),
    (1, "moon", "moon", 4, 11),
    (2, "mercury", "mercury", 8, 12),
    (3, "venus", "venus", 16, 12),
    (4, "mars", "mars barycenter", 16, 12),
    (5, "jupiter", "jupiter barycenter", 32, 10),
    (6, "saturn", "saturn barycenter", 32, 10),
]
# allow quick tuning from the command line: id=segDays:nCoef
for arg in sys.argv[3:]:
    k, v = arg.split("=")
    s, n = v.split(":")
    BODIES = [(i, nm, key, int(s), int(n)) if i == int(k) else (i, nm, key, sd, nc)
              for (i, nm, key, sd, nc) in BODIES]

JD_START = ts.utc(1850, 1, 1).ut1  # UT1 ~ UT
SPAN = 64 * ((int(ts.utc(2149, 12, 31).ut1 - JD_START)) // 64)  # multiple of every segDays
JD_END = JD_START + SPAN


def longitude_deg(body_key, jd_ut):
    """Apparent geocentric longitude (deg) of date, mean equinox, for UT JDs."""
    t = ts.ut1_jd(jd_ut)
    pos = earth.at(t).observe(eph[body_key]).apparent().position.au
    p = np.einsum("ijn,jn->in", compute_precession(t.tdb), pos)
    eps = np.radians(mean_obliquity(t.tdb) / 3600.0)
    y = p[1] * np.cos(eps) + p[2] * np.sin(eps)
    return np.degrees(np.arctan2(y, p[0])) % 360.0


def cheb_nodes(n):
    j = np.arange(n)
    return np.cos(np.pi * (j + 0.5) / n)  # descending in x


def fit_body(key, seg_days, ncoef):
    nseg = int(round(SPAN / seg_days))
    x = cheb_nodes(ncoef)[::-1]  # ascending in time
    mids = JD_START + (np.arange(nseg) + 0.5) * seg_days
    jds = (mids[:, None] + x[None, :] * seg_days / 2).ravel()
    lon = np.empty_like(jds)
    CH = 60000
    for a in range(0, len(jds), CH):
        lon[a:a + CH] = longitude_deg(key, jds[a:a + CH])
    lon = np.degrees(np.unwrap(np.radians(lon.reshape(nseg, ncoef)), axis=1))
    lon -= 360.0 * np.floor(lon.mean(axis=1, keepdims=True) / 360.0)
    k = np.arange(ncoef)
    # nodes in descending-x order for the cosine transform
    vals = lon[:, ::-1]
    j = np.arange(ncoef)
    basis = np.cos(np.outer(k, np.pi * (j + 0.5) / ncoef))
    c = (2.0 / ncoef) * vals @ basis.T
    c[:, 0] *= 0.5
    return c, nseg


def evaluate(c, seg_days, jd):
    """Replicates the Dart evaluation using the float32-rounded storage."""
    seg = np.floor((jd - JD_START) / seg_days).astype(int)
    x = ((jd - JD_START) - (seg + 0.5) * seg_days) / (seg_days / 2)
    cc = c.copy()
    cc[:, 1:] = cc[:, 1:].astype(np.float32).astype(np.float64)
    coef = cc[seg]
    n = coef.shape[1]
    b1 = np.zeros_like(x)
    b2 = np.zeros_like(x)
    for k in range(n - 1, 0, -1):
        b1, b2 = 2 * x * b1 - b2 + coef[:, k], b1
    return (x * b1 - b2 + coef[:, 0]) % 360.0


rng = np.random.default_rng(7)
samples = np.concatenate([
    rng.uniform(JD_START, JD_END - 1e-3, 6000),
    JD_START + np.array([0.0, 1e-6, 63.99999, 64.0, 64.00001]),
    JD_END - np.array([1e-3, 0.5, 5.0]),
])

blobs, table, offset_base = [], [], 0
worst = {}
for bid, name, key, seg_days, ncoef in BODIES:
    c, nseg = fit_body(key, seg_days, ncoef)
    truth = longitude_deg(key, samples)
    err = ((evaluate(c, seg_days, samples) - truth + 180.0) % 360.0 - 180.0) * 3600.0
    worst[name] = float(np.abs(err).max())
    bad = int(np.abs(err).argmax())
    # NOTE: Skyfield's own value for Venus at the 2016-06-06 inferior conjunction
    # has an isolated ~8 arcsec blip (Swiss Ephemeris agrees with the fit there),
    # which is why p99.9 is reported next to the maximum.
    print(f"  worst sample: JD {samples[bad]:.5f} ({ts.ut1_jd(samples[bad]).utc_iso()}) "
          f"err {err[bad]:+.3f} arcsec; median |err| {np.median(np.abs(err)):.5f}")
    rec = bytearray()
    for row in c:
        rec += struct.pack("<d", row[0]) + struct.pack(f"<{ncoef - 1}f", *row[1:])
    blobs.append(bytes(rec))
    table.append((bid, seg_days, ncoef, nseg))
    print(f"{name:8s} seg={seg_days:3d}d coef={ncoef:2d} nseg={nseg:6d} "
          f"bytes={len(rec):8d}  max err {worst[name]:.4f}\"  p99.9 {np.percentile(np.abs(err), 99.9):.4f}\"")

header_size = 4 + 4 + 8 + 8 + 4 + len(table) * (4 + 8 + 4 + 4 + 4)
out = bytearray(b"GVEP" + struct.pack("<IddI", 1, JD_START, JD_END, len(table)))
off = header_size
for (bid, sd, nc, ns), blob in zip(table, blobs):
    out += struct.pack("<IdIII", bid, sd, nc, ns, off)
    off += len(blob)
for blob in blobs:
    out += blob
out_path.parent.mkdir(parents=True, exist_ok=True)
out_path.write_bytes(bytes(out))
print(f"\nwrote {out_path} ({len(out) / 1e6:.2f} MB), JD {JD_START:.1f} .. {JD_END:.1f}")
