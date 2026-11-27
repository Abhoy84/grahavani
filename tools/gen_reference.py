"""Generate test/fixtures/reference.json - independent reference values.

Positions come from Swiss Ephemeris (pyswisseph, built-in Moshier ephemeris,
Lahiri sidereal mode, nutation off = mean equinox of date). Swiss Ephemeris is
used ONLY as a test oracle on the developer machine; it is not part of the app.

The Vimshottari dasha and navamsa values are computed here by a separate
implementation (explicit rules, not the Dart formulas) so the Dart code is not
checked against itself.

Usage: python tools/gen_reference.py test/fixtures/reference.json
"""
import json
import random
import sys
from datetime import datetime, timedelta, timezone
from zoneinfo import ZoneInfo

import swisseph as swe

OUT = sys.argv[1]
swe.set_sid_mode(swe.SIDM_LAHIRI)
FLAGS = swe.FLG_MOSEPH | swe.FLG_SIDEREAL | swe.FLG_SPEED

BODIES = [("sun", swe.SUN), ("moon", swe.MOON), ("mars", swe.MARS), ("mercury", swe.MERCURY),
          ("jupiter", swe.JUPITER), ("venus", swe.VENUS), ("saturn", swe.SATURN),
          ("rahu", swe.MEAN_NODE)]


def jd_of(dt_utc):
    return swe.julday(dt_utc.year, dt_utc.month, dt_utc.day,
                      dt_utc.hour + dt_utc.minute / 60 + dt_utc.second / 3600
                      + dt_utc.microsecond / 3.6e9)


def sidereal_all(jd):
    out = {}
    for name, b in BODIES:
        (lon, _, _, speed, _, _), _ = swe.calc_ut(jd, b, FLAGS)
        out[name] = {"lon": lon, "speed": speed}
    out["ketu"] = {"lon": (out["rahu"]["lon"] + 180) % 360, "speed": out["rahu"]["speed"]}
    return out


def asc_sidereal(jd, lat, lon):
    _, ascmc = swe.houses_ex(jd, lat, lon, b"W", swe.FLG_SIDEREAL)
    return ascmc[0]


# ---- independent navamsa (explicit classical rule) ----
def navamsa_sign(lon):
    sign, deg = int(lon // 30), lon % 30
    part = int(deg // (30 / 9))
    kind = sign % 3  # 0 movable, 1 fixed, 2 dual
    start = {0: sign, 1: (sign + 8) % 12, 2: (sign + 4) % 12}[kind]
    return (start + part) % 12


# ---- independent Vimshottari ----
ORDER = ["ketu", "venus", "sun", "moon", "mars", "rahu", "jupiter", "saturn", "mercury"]
YEARS = {"ketu": 7, "venus": 20, "sun": 6, "moon": 10, "mars": 7, "rahu": 18, "jupiter": 16,
         "saturn": 19, "mercury": 17}
DAY = timedelta(days=1)


def vimshottari(birth_utc, moon_lon):
    nak = moon_lon / (360 / 27)
    idx = int(nak)
    frac = nak - idx
    lord = ORDER[idx % 9]
    start = birth_utc - timedelta(days=frac * YEARS[lord] * 365.25)
    maha = []
    i = ORDER.index(lord)
    for k in range(9):
        l = ORDER[(i + k) % 9]
        end = start + timedelta(days=YEARS[l] * 365.25)
        maha.append((l, start, end))
        start = end
    # antardashas of the 2nd mahadasha
    ml, ms, me = maha[1]
    span = (me - ms).total_seconds()
    anta, cur = [], ms
    j = ORDER.index(ml)
    for k in range(9):
        l = ORDER[(j + k) % 9]
        e = cur + timedelta(seconds=span * YEARS[l] / 120)
        anta.append((l, cur, e))
        cur = e
    iso = lambda d: d.strftime("%Y-%m-%dT%H:%M:%S.%f")
    return {
        "balanceLord": lord,
        "balanceYears": (1 - frac) * YEARS[lord],
        "maha": [{"lord": l, "start": iso(s), "end": iso(e)} for l, s, e in maha],
        "antarOfSecond": [{"lord": l, "start": iso(s), "end": iso(e)} for l, s, e in anta],
    }


def sun_events(naive_local, tzname, lat, lon):
    """Sunrise / sunset (JD UT) for the civil local day, from Swiss Ephemeris."""
    midnight = naive_local.replace(hour=0, minute=0, second=0).replace(tzinfo=ZoneInfo(tzname))
    jd0 = jd_of(midnight.astimezone(timezone.utc))
    out = {}
    for key, flag in (("sunrise", swe.CALC_RISE), ("sunset", swe.CALC_SET)):
        res, t = swe.rise_trans(jd0, swe.SUN, flag, (lon, lat, 0), 1013.25, 15.0, swe.FLG_MOSEPH)
        out[key] = t[0] if res == 0 else None
    return out


def panchang(sun_lon, moon_lon, jd_birth, ev, local_date):
    diff = (moon_lon - sun_lon) % 360
    # Vedic weekday: day starts at sunrise; before sunrise it is still the previous day.
    d = local_date
    if ev["sunrise"] is not None and jd_birth < ev["sunrise"]:
        d = d - timedelta(days=1)
    return {
        "tithi": int(diff // 12) + 1,           # 1..30
        "karanaIndex": int(diff // 6),          # 0..59
        "yoga": int(((sun_lon + moon_lon) % 360) // (360 / 27)),
        "vara": (d.weekday() + 1) % 7,          # 0 = Sunday
    }


random.seed(20261124)

# ---- 1. random planet positions ----
positions = []
for _ in range(300):
    dt = datetime(1860, 1, 1, tzinfo=timezone.utc) + timedelta(
        seconds=random.uniform(0, 280 * 365.25 * 86400))
    jd = jd_of(dt)
    positions.append({"utc": dt.strftime("%Y-%m-%dT%H:%M:%S"), "jd": jd,
                      "ayanamsa": swe.get_ayanamsa_ut(jd), "bodies": sidereal_all(jd)})

# ---- 2. random ascendants ----
ascendants = []
for _ in range(200):
    dt = datetime(1860, 1, 1, tzinfo=timezone.utc) + timedelta(
        seconds=random.uniform(0, 280 * 365.25 * 86400))
    jd = jd_of(dt)
    lat, lon = random.uniform(-60, 60), random.uniform(-180, 180)
    ascendants.append({"jd": jd, "lat": lat, "lon": lon, "asc": asc_sidereal(jd, lat, lon)})

# ---- 3. realistic charts ----
CASES = [
    ("Kolkata 1990", "1990-05-12 14:30", "Asia/Kolkata", 22.5726, 88.3639),
    ("Mumbai 1975", "1975-11-03 06:15", "Asia/Kolkata", 19.0760, 72.8777),
    ("Delhi 1947 midnight", "1947-08-15 00:00", "Asia/Kolkata", 28.6139, 77.2090),
    ("Kolkata 1943 war time", "1943-06-01 10:00", "Asia/Kolkata", 22.5726, 88.3639),
    ("London 1966", "1966-07-30 15:00", "Europe/London", 51.5074, -0.1278),
    ("New York 2000 DST", "2000-07-01 12:00", "America/New_York", 40.7128, -74.0060),
    ("Sydney 1985", "1985-01-15 03:45", "Australia/Sydney", -33.8688, 151.2093),
    ("Rio 1960", "1960-12-25 22:10", "America/Sao_Paulo", -22.9068, -43.1729),
    ("Reykjavik 2012 high lat", "2012-06-21 02:00", "Atlantic/Reykjavik", 64.1466, -21.9426),
    ("Kathmandu 1999", "1999-03-20 18:20", "Asia/Kathmandu", 27.7172, 85.3240),
    ("Chennai 2023", "2023-10-08 23:55", "Asia/Kolkata", 13.0827, 80.2707),
    ("Singapore 1905 LMT", "1905-04-10 05:40", "Asia/Singapore", 1.3521, 103.8198),
]
charts = []
for name, local, tzname, lat, lon in CASES:
    naive = datetime.strptime(local, "%Y-%m-%d %H:%M")
    utc = naive.replace(tzinfo=ZoneInfo(tzname)).astimezone(timezone.utc)
    jd = jd_of(utc)
    bodies = sidereal_all(jd)
    asc = asc_sidereal(jd, lat, lon)
    moon = bodies["moon"]["lon"]
    charts.append({
        "name": name, "local": local, "tz": tzname, "lat": lat, "lon": lon,
        "utc": utc.strftime("%Y-%m-%dT%H:%M:%S"), "jd": jd,
        "ayanamsa": swe.get_ayanamsa_ut(jd),
        "asc": asc, "ascSign": int(asc // 30), "ascNavamsa": navamsa_sign(asc),
        "bodies": {k: {**v, "sign": int(v["lon"] // 30), "nakshatra": int(v["lon"] // (360 / 27)),
                       "pada": int((v["lon"] % (360 / 27)) // (360 / 108)) + 1,
                       "navamsa": navamsa_sign(v["lon"])} for k, v in bodies.items()},
        "dasha": vimshottari(utc.replace(tzinfo=None), moon),
        "sun": sun_events(naive, tzname, lat, lon),
        "panchang": panchang(bodies["sun"]["lon"], moon, jd, sun_events(naive, tzname, lat, lon),
                             naive.date()),
    })

# ---- 4. Sade Sati cycles (Saturn's sign changes) for every Moon sign ----
# A cycle = Saturn in the 12th, 1st and 2nd signs from the Moon sign. Visits
# separated by less than 730 days are one cycle (Saturn's retrograde dips).
# start / peakStart / settingStart are FIRST entries; end is the LAST exit.
# Cycles cut off by the window are left out, as in the app.
def saturn_sign(jd):
    return int(swe.calc_ut(jd, swe.SATURN, FLAGS)[0][0] // 30)


def sade_sati_cycles():
    jd0 = swe.julday(1900, 1, 1, 0.0)
    jd1 = swe.julday(2060, 1, 1, 0.0)
    days = int(jd1 - jd0)
    signs = [saturn_sign(jd0 + d) for d in range(days + 1)]
    # exact sign-change times, found once and reused for every Moon sign
    changes = []  # (jd, signBefore, signAfter)
    for d in range(days):
        if signs[d] != signs[d + 1]:
            lo, hi, before = jd0 + d, jd0 + d + 1, signs[d]
            for _ in range(40):
                mid = (lo + hi) / 2
                if saturn_sign(mid) == before:
                    lo = mid
                else:
                    hi = mid
            changes.append((hi, before, signs[d + 1]))
    result = {}
    for moon in range(12):
        # runs of constant relative sign
        runs, start, rel = [], jd0, (signs[0] - moon) % 12
        for t, _, after in changes:
            runs.append((start, t, rel))
            start, rel = t, (after - moon) % 12
        runs.append((start, jd1, rel))
        cycles, cur = [], None
        def finish():
            nonlocal cur
            if cur and cur["peak"] and cur["setting"] and cur["start"] > jd0 and cur["end"] < jd1:
                cycles.append(dict(start=cur["start"], peakStart=cur["peak"],
                                   settingStart=cur["setting"], end=cur["end"]))
            cur = None
        for a, b, r in runs:
            if r not in (11, 0, 1):
                continue
            if cur and a - cur["end"] > 730:
                finish()
            if cur is None:
                cur = dict(start=a, end=b, peak=None, setting=None)
            cur["end"] = b
            if r == 0 and cur["peak"] is None:
                cur["peak"] = a
            if r == 1 and cur["setting"] is None:
                cur["setting"] = a
        finish()
        result[str(moon)] = cycles
    return result


sade_sati = sade_sati_cycles()


# ---- 5. Transits: sign changes (ingresses) and new/full moons ----
# Independent search: 1/8-day steps for the Moon, half-day for the others,
# then bisection. Window 2026-2027 (Moon: Nov-Dec 2026 only).
def transit_reference():
    bodies = {"sun": swe.SUN, "moon": swe.MOON, "mercury": swe.MERCURY, "venus": swe.VENUS,
              "mars": swe.MARS, "jupiter": swe.JUPITER, "saturn": swe.SATURN, "rahu": swe.MEAN_NODE}

    def lon(body, jd):
        return swe.calc_ut(jd, body, FLAGS)[0][0]

    def changes(f, jd0, jd1, step):
        out, jd, prev = [], jd0, f(jd0)
        while jd < jd1:
            nxt = min(jd + step, jd1)
            cur = f(nxt)
            if cur != prev:
                lo, hi = jd, nxt
                for _ in range(45):
                    mid = (lo + hi) / 2
                    if f(mid) == prev:
                        lo = mid
                    else:
                        hi = mid
                out.append((hi, prev, cur))
                prev = cur
            jd = nxt
        return out

    ingresses = {}
    for name, b in bodies.items():
        if name == "moon":
            jd0, jd1, step = swe.julday(2026, 11, 1, 0.0), swe.julday(2027, 1, 1, 0.0), 0.125
        else:
            jd0, jd1, step = swe.julday(2026, 1, 1, 0.0), swe.julday(2028, 1, 1, 0.0), 0.5
        ingresses[name] = [[t, a, c] for t, a, c in
                           changes(lambda jd, b=b: int(lon(b, jd) // 30), jd0, jd1, step)]

    def half(jd):
        return 0 if (lon(swe.MOON, jd) - lon(swe.SUN, jd)) % 360 < 180 else 1
    lun = [[t, "full" if c == 1 else "new"] for t, _, c in
           changes(half, swe.julday(2026, 1, 1, 0.0), swe.julday(2028, 1, 1, 0.0), 0.25)]
    return {"ingresses": ingresses, "lunations": lun}


transits_ref = transit_reference()

json.dump({"positions": positions, "ascendants": ascendants, "charts": charts,
           "sadeSati": sade_sati, "transits": transits_ref},
          open(OUT, "w"), indent=0)
print(f"wrote {OUT}: {len(positions)} positions, {len(ascendants)} ascendants, "
      f"{len(charts)} charts, {sum(len(v) for v in sade_sati.values())} sade sati cycles")
