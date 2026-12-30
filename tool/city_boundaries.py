"""Generate a local city lookup using the National Spatial Data Portal boundaries.
Source and attribution: https://github.com/KnellBalm/kr-admin-geojson (sig.geojson)
Run from the project root after updating assets/tour.json.
"""
import json
from pathlib import Path
from urllib.request import urlopen

source = Path("build/sig.geojson")
if not source.exists():
    source.parent.mkdir(exist_ok=True)
    url = "https://raw.githubusercontent.com/KnellBalm/kr-admin-geojson/main/sig.geojson"
    source.write_bytes(urlopen(url, timeout=30).read())

areas = json.loads(Path("assets/tour.json").read_text("utf8"))["areas"]
cities = {(r, d.replace(" ", "")): c for r, d, c, *_ in areas}
polygons = []
for feature in json.loads(source.read_bytes())["features"]:
    props = feature["properties"]
    name = props["SIDO_NM"]
    region = name[0] + name[2] if name[:2] in ("충청", "전라", "경상") else name[:2]
    district = props["SIG_KOR_NM"].replace(" ", "")
    # Subsequent district splits in Incheon and Bucheon keep the city unchanged.
    city = cities.get((region, district))
    if not city and region == "인천" and district in ("중구", "동구", "서구"):
        city = "인천"
    if not city and region == "경기" and district == "부천시":
        city = "부천"
    assert city, props
    geo = feature["geometry"]
    assert geo["type"] in ("Polygon", "MultiPolygon")
    for rings in ([geo["coordinates"]] if geo["type"] == "Polygon" else geo["coordinates"]):
        paths = [[round(v * 100000) for point in ring for v in point] for ring in rings]
        x, y = paths[0][::2], paths[0][1::2]
        polygons.append([city, min(x), min(y), max(x), max(y), paths])

assert {p[0] for p in polygons} == set(cities.values())
Path("assets/cities.json").write_text(
    json.dumps(polygons, ensure_ascii=False, separators=(",", ":")), encoding="utf8")
print(len(polygons), "polygons for", len(set(cities.values())), "cities")
