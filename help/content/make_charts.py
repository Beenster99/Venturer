"""Cuts the coastlines in charts.json from Natural Earth land (public domain). Places, seas and routes there are kept.
Usage: python3 make_charts.py ne_10m_land.geojson"""
import json, sys
import shapely
from shapely.geometry import shape

# Chart: ((west, south, east, north), smoothing, smallest island in square degrees, decimals)
CHARTS = {
    "europe": ((-26, 28, 46, 74), 0.025, 0.004, 2),
    "sicily_channel": ((7, 32, 19, 38.75), 0.012, 0.0006, 3),
    "norwegian_sea": ((2, 60.5, 20, 67.5), 0.012, 0.001, 3),
    "aegean": ((20, 33.5, 30, 39), 0.008, 0.0005, 3),
    "clyde": ((-6.2, 55, -4.2, 56.2), 0.002, 0.00003, 4),
}


def polygons(g):
    if g.geom_type == "Polygon":
        return [] if g.is_empty else [g]
    return [q for p in getattr(g, "geoms", []) for q in polygons(p)]


west, south, east, north = CHARTS["europe"][0]
land = []
for feature in json.load(open(sys.argv[1]))["features"]:
    for p in polygons(shape(feature["geometry"])):
        w, s, e, n = p.bounds
        if w < east and e > west and s < north and n > south:
            land += polygons(shapely.clip_by_rect(p, west, south, east, north))

path = __file__.replace("make_charts.py", "charts.json")
charts = json.load(open(path))
for name, (bounds, smooth, least, places) in CHARTS.items():
    rings = []
    for p in land:
        for r in polygons(shapely.clip_by_rect(p, *bounds).simplify(smooth).buffer(0)):
            if r.area >= least:
                rings.append([[round(x, places), round(y, places)] for x, y in r.exterior.coords[:-1]])
    charts[name]["bounds"] = list(bounds)
    charts[name]["land"] = sorted(rings, key=len, reverse=True)
    print(name, len(rings), sum(map(len, rings)))
json.dump(charts, open(path, "w"), separators=(",", ":"), ensure_ascii=False)
