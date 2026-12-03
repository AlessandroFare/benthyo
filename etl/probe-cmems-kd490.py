"""Probe: KD490 -> Secchi estimate for Mediterranean dive sites, from the public
CMEMS ARCO Zarr store. No account, no API key.

Verdict (2026-12-03): not adopted — see docs/apis.md, "Copernicus Marine — probed,
not adopted". L3 300 m is the wrong product for coastal sites (cloud gaps); the L4
gap-free 1 km daily is the one to sample.

Run:
  python -m pip install --target <tmpdir> numcodecs numpy
  PYTHONPATH=<tmpdir> python etl/probe-cmems-kd490.py

ponytail: probe only, not a pipeline. If this ever ships it becomes an ETL job that
downloads one file per day and writes a table, not a client call.
"""
import json
import sys
import urllib.request
from datetime import date, timedelta

import numpy as np
import numcodecs

BASE = (
    "https://s3.waw3-1.cloudferro.com/mdl-arco-time-045/arco/"
    "OCEANCOLOUR_MED_BGC_L4_NRT_009_142/"
    "cmems_obs-oc_med_bgc-transp_nrt_l4-gapfree-multi-1km_P1D-m_202611/timeChunked.zarr"
)

def get(path):
    with urllib.request.urlopen(f"{BASE}/{path}", timeout=60) as r:
        return r.read()

def dec(path, dtype):
    return np.frombuffer(numcodecs.Blosc().decode(get(path)), dtype=dtype)

lat = dec("latitude/0", "<f4")
lon = dec("longitude/0", "<f4")
t = np.concatenate([dec(f"time/{i}", "<i4") for i in range(3)])[:24]
dates = [date(1981, 1, 1) + timedelta(seconds=int(v)) for v in t]

print(f"lat {len(lat)} {lat[0]:.3f}..{lat[-1]:.3f} step {lat[1]-lat[0]:.4f}")
print(f"lon {len(lon)} {lon[0]:.3f}..{lon[-1]:.3f} step {lon[1]-lon[0]:.4f}")
print(f"time {dates[0]} .. {dates[-1]} ({len(dates)} days)")

SITES = [
    ("Portofino", 44.3167, 9.2167),
    ("Ustica", 38.70, 13.18),
    ("Gozo Blue Hole", 36.053, 14.188),
]

def nearest(arr, v):
    return int(np.abs(arr - v).argmin())

def kd_to_zsd(kd):
    if not np.isfinite(kd) or kd <= 0:
        return None, None
    if kd <= 0.115:
        kd_par = (4.6051 * kd) / (6.07 * kd + 3.2)
    else:
        kd_par = 0.81 * (kd ** 0.8256)
    return float(kd_par), 1.48 / float(kd_par)

CH_Y, CH_X = 512, 1024

def nearest_valid(decoded, iy, ix, radius=8):
    """Nearest cell with a real KD490 (land and cloud masks are -999)."""
    for r in range(radius + 1):
        best = None
        for dy in range(-r, r + 1):
            for dx in range(-r, r + 1):
                if max(abs(dy), abs(dx)) != r:
                    continue
                y, x = iy + dy, ix + dx
                if not (0 <= y < len(lat) and 0 <= x < len(lon)):
                    continue
                v = float(decoded[0, y % CH_Y, x % CH_X])
                if np.isfinite(v) and v > 0:
                    d = dy * dy + dx * dx
                    if best is None or d < best[0]:
                        best = (d, y, x, v)
        if best:
            return best
    return None

for DAY in (dates[-1], dates[-1] - timedelta(days=7), dates[-1] - timedelta(days=14)):
    ti = dates.index(DAY)
    print(f"\n=== {DAY} (t index {ti}) ===")
    cache = {}
    for name, slat, slon in SITES:
        iy, ix = nearest(lat, slat), nearest(lon, slon)
        key = f"KD490/{ti}.{iy // CH_Y}.{ix // CH_X}"
        if key not in cache:
            cache[key] = dec(key, "<f4").reshape(-1, CH_Y, CH_X)
        found = nearest_valid(cache[key], iy, ix)
        if not found:
            print(f"{name:15} no valid cell within 8 px")
            continue
        _, gy, gx, kd = found
        kd_par, zsd = kd_to_zsd(kd)
        off = f"+{gy-iy:+.0f}y {gx-ix:+.0f}x" if (gy, gx) != (iy, ix) else "exact"
        print(
            f"{name:15} grid {lat[gy]:.3f},{lon[gx]:.3f} ({off})  KD490={kd:.4f} m^-1  "
            f"KdPAR={'-' if kd_par is None else f'{kd_par:.4f}'}  "
            f"Zsd={'-' if zsd is None else f'{zsd:.1f} m'}"
        )
