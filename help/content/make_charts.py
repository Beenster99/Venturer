"""Cuts the loading-screen chart from Natural Earth land (public domain).
Usage: python3 make_charts.py ne_10m_land.geojson"""
import json, sys
from shapely.geometry import shape, box
from shapely.ops import unary_union
W, S, E, N = 7.0, 32.0, 19.0, 38.75
src = json.load(open(sys.argv[1]))
view = box(W - 1, S - 1, E + 1, N + 1)
land = unary_union([shape(f["geometry"]).buffer(0).intersection(view) for f in src["features"]]).simplify(0.012)
rings = [[[round(x, 3), round(y, 3)] for x, y in p.exterior.coords[:-1]] for p in getattr(land, "geoms", [land]) if p.area > 0.0012]
out = {"sicily_channel": {
    "bounds": [W, S, E, N], "grid": 1.0, "land": rings,
    "places": [[14.51, 35.90, "Malta"], [13.19, 32.90, "Tripoli"], [13.36, 38.12, "Palermo"], [15.29, 37.07, "Syracuse"], [12.60, 35.50, "Lampedusa"], [11.95, 36.79, "Pantelleria"], [10.76, 34.74, "Sfax"]],
    "seas": [[16.1, 35.6, "Mediterranean Sea"], [12.35, 34.45, "Gulf of Gabes"]],
    "soundings": [[13.2, 36.3, 240], [12.7, 36.9, 95], [13.7, 35.4, 310], [14.2, 34.6, 185], [15.4, 35.2, 1650], [16.4, 36.4, 2020], [17.4, 34.7, 1900], [15.6, 34.0, 820], [13.6, 33.9, 160], [12.4, 33.9, 60], [11.6, 34.6, 28], [16.9, 33.4, 700], [14.8, 33.2, 210], [18.1, 35.9, 2100], [13.1, 34.9, 120], [15.9, 36.9, 1400]],
    "route": [[14.52, 35.92], [14.62, 35.55], [14.2, 35.1], [13.75, 34.75]]}}
json.dump(out, open(__file__.replace("make_charts.py", "charts.json"), "w"), separators=(",", ":"))
print(len(rings), sum(map(len, rings)))
