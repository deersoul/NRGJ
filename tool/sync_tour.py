"""Refresh the offline catalog from Korea Tourism Organization's Korean TourAPI."""
import argparse
import json
import os
from pathlib import Path
import re
import sys
import time
from collections import defaultdict
from statistics import median
from urllib.parse import urlencode, unquote
from urllib.request import build_opener, HTTPRedirectHandler
from urllib.error import HTTPError, URLError

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "tour.json"
BASE = "https://apis.data.go.kr/B551011/KorService2/"
TYPES = (39, 12, 14, 38)
REGIONS = {"11":"서울","12":"전남","26":"부산","27":"대구","28":"인천",
           "30":"대전","31":"울산","36110":"세종","41":"경기","43":"충북",
           "44":"충남","47":"경북","48":"경남","50":"제주","51":"강원","52":"전북"}


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args, **kw):
        return None


def credential():
    value = os.environ.get("TOUR_API_KEY", "")
    file = ROOT / ".env.local"
    if not value and file.is_file():
        for line in file.read_text(encoding="utf-8-sig").splitlines():
            name, _, v = line.partition("=")
            if name.strip() == "TOUR_API_KEY":
                value = v.strip().strip("\"'")
                break
    if not value:
        raise ValueError("Set TOUR_API_KEY in .env.local first.")
    return unquote(value.strip())


class TourAPI:
    def __init__(self, key):
        self.key = key
        self.calls = 0
        self.client = build_opener(NoRedirect())

    def page(self, endpoint, page, **params):
        if self.calls >= 950:
            raise ValueError("Daily call safety limit reached. Catalog unchanged.")
        query = urlencode(dict(MobileOS="ETC", MobileApp="NRGJ", _type="json",
                               numOfRows=500, pageNo=page, serviceKey=self.key, **params))
        self.calls += 1
        try:
            with self.client.open(BASE + endpoint + "?" + query, timeout=35) as response:
                payload = json.load(response)["response"]
        except HTTPError as e:
            raise ValueError(f"TourAPI HTTP {e.code}. Check service approval and quota.") from None
        except (URLError, OSError, KeyError, ValueError, TypeError):
            raise ValueError("No valid TourAPI JSON. Check connectivity and API approval.") from None
        code = str(payload["header"]["resultCode"])
        if code not in ("0000", "00", "0"):
            raise ValueError(f"TourAPI result code {code[:6] if code.isdigit() else 'error'}")
        return payload["body"]

    def rows(self, endpoint, **params):
        count = 0
        page = 1
        while True:
            for attempt in range(3):
                try:
                    body = self.page(endpoint, page, **params)
                    break
                except ValueError as err:
                    if attempt == 2 or not str(err).startswith(("No valid", "TourAPI HTTP 5")):
                        raise
                    time.sleep(2 ** attempt)
            items = (body.get("items") or {}).get("item", [])
            if isinstance(items, dict):
                items = [items]
            if not items or int(body.get("pageNo", page)) != page:
                raise ValueError("Missing or repeated results. Catalog unchanged.")
            if page == 1 or page % 10 == 0:
                print(endpoint, params.get("contentTypeId",""), page, "of",
                      (int(body['totalCount'])+len(items)-1)//len(items), flush=True)
            yield from items
            count += len(items)
            if count >= int(body["totalCount"]):
                break
            page += 1
            time.sleep(.15)


def field(obj, name):
    value = str(obj.get(name) or "").strip()
    return "" if value.lower() == "null" else " ".join(value.split())


def locality(address):
    fields = address.split()
    region = fields[0]
    if region.startswith("전남광주") and len(fields)>1 and fields[1].endswith("구"):
        return "광주"
    if region[:2] in ("서울", "부산", "대구", "인천", "광주", "대전", "울산", "세종"):
        return region[:2]
    if len(fields) < 2 or not fields[1].endswith(("시", "군")):
        return None
    name = fields[1][:-1]
    # Distinguish Gyeonggi Gwangju and the two Goseong counties.
    if name in ("고성", "광주"):
        return ("경남" if region == "경상남도" else region[:2]) + " " + name
    return name


PHOTO_URL = re.compile(
    r"https?://tong\.visitkorea\.or\.kr/cms/(resource(?:_photo)?/\d+/\d+_image\d+_\d+\.(?:jpg|jpeg|png|bmp))",
    re.I,
)


def photo_info(row):
    # Keep only public KTO paths, never a URL with a query or credentials.
    license_type = field(row, "cpyrhtDivCd")
    if license_type not in ("Type1", "Type3"):
        return None
    photo = PHOTO_URL.fullmatch(field(row, "firstimage"))
    thumb = PHOTO_URL.fullmatch(field(row, "firstimage2"))
    if not (photo or thumb):
        return None
    return [int(license_type[-1]), (photo or thumb)[1], (thumb or photo)[1]]


def convert(row, cafe_codes, city=None):
    name, uid = field(row, "title"), field(row, "contentid")
    addr, detail = field(row, "addr1"), field(row, "addr2")
    if not name or not uid.isdigit() or not addr:
        return None
    city = city or locality(addr)
    if not city:
        return None
    if detail and detail not in addr:
        addr += " " + detail
    try:
        lat, lon = float(row["mapy"]), float(row["mapx"])
        kind = int(row["contenttypeid"])
    except (KeyError, TypeError, ValueError):
        return None
    if not (33 <= lat <= 38.8 and 124 <= lon <= 132):
        return None
    group = field(row,"lclsSystm2")
    if group == "FD04" or field(row,"lclsSystm3") == "SH040300":
        return None  # Pubs and ordinary tax-refund shops are not day-trip stops.
    if kind == 39:
        cafe = (group=="FD05" or any(row.get(f"lclsSystm{i}") in cafe_codes for i in (2, 3)))
        if not group and not cafe:
            cafe = (row.get("cat3") == "A05020900" or
                    re.search("카페|까페|커피|찻집|다방|coffee|café|cafe", name, re.I))
        theme = 2 if cafe else 1
    elif kind == 12:
        nature = (group.startswith("NA") or group=="VE03" or row.get("cat1") == "A01" or
                  re.search("휴양림|수목원|숲길|해수욕장|해변|폭포|둘레길|생태|산책로", name))
        theme = 0 if nature else 4
    elif kind in (14, 38):
        theme = 3 if kind == 14 else 5
    else:
        return None
    place = [uid, city, name, theme, round(lat, 6), round(lon, 6), addr]
    photo = photo_info(row)
    if photo:
        place.append(photo)
    return place


def districts(api):
    result={}
    for item in api.rows("ldongCode2",lDongListYn="Y"):
        code=field(item,"lDongRegnCd")
        district=field(item,"lDongSignguNm")
        if not district:
            continue
        region=REGIONS.get(code,field(item,"lDongRegnNm")[:2])
        if code=="12" and district.endswith("구"):
            region="광주"
        city=locality(region+" "+district)
        if city:
            result[code,field(item,"lDongSignguCd")]=(region,district,city)
    return result


def origins(grouped):
    # Favor the main eup of each county. Pick a real point near the median
    # rather than an average that might land in a bay or on a mountainside.
    result=[]
    for (region,district,city),group in sorted(grouped.items()):
        if district.endswith("군"):
            town=" "+district[:-1]+"읍 "
            group=[p for p in group if town in p[6]] or group
        lat, lon=median(p[4] for p in group),median(p[5] for p in group)
        point=min(group,key=lambda p: abs(p[4]-lat)+abs(p[5]-lon))
        result.append([region,district,city,point[4],point[5]])
    return result


def download(api, areas=None, grouped=None):
    codes = set()
    for item in api.rows("lclsSystmCode2", lclsSystmListYn="Y"):
        for depth in ("lclsSystm2", "lclsSystm3"):
            if re.search("카페|찻집|커피", field(item, depth+"Nm")):
                code = field(item, depth+"Cd") or field(item, depth)
                if code:
                    codes.add(code)
    places = {}
    seen=set()
    for kind in TYPES:
        before = len(places)
        for row in api.rows("areaBasedList2", contentTypeId=kind, arrange="A"):
            key=(field(row,"lDongRegnCd"),field(row,"lDongSignguCd"))
            area=(areas or {}).get(key)
            place = convert(row, codes, area[2] if area else None)
            if place and int(row["contenttypeid"]) == kind:
                identity=(place[2],place[6])
                if identity in seen or place[0] in places:
                    continue
                seen.add(identity)
                places[place[0]] = place
                if area and grouped is not None:
                    grouped[area].append(place)
        print(f"Type {kind}: {len(places)-before} places", flush=True)
        if before == len(places):
            raise ValueError("No new usable places for a required type.")
    if not {1, 2}.issubset({p[3] for p in places.values()}):
        raise ValueError("No usable restaurant or cafe records.")
    return list(places.values())


def save_place_types(places):
    """Only IDs and their API content types are needed by the mobile proxy."""
    by_type = defaultdict(list)
    for row in places:
        by_type[(12,39,39,14,12,38)[row[3]]].append(int(row[0]))
    target = ROOT / "supabase/functions/nrgj-tour/places.json"
    target.parent.mkdir(exist_ok=True, parents=True)
    target.write_text(json.dumps({k:sorted(v) for k,v in by_type.items()},
                                 sort_keys=True, separators=(",", ":"))+"\n", encoding="utf-8")


def save_catalog(api):
    grouped=defaultdict(list)
    areas=districts(api)
    places=download(api, areas, grouped)
    locations=origins(grouped)
    # Remove obvious mainland coordinate errors without dropping distant islands.
    centers=defaultdict(list)
    for _,_,city,lat,lon in locations:
        centers[city].append((lat,lon))
    places=[p for p in places if p[1] in ("인천","신안","여수","울릉") or any(
        ((p[4]-lat)*111)**2 + ((p[5]-lon)*90)**2 <= 90**2
        for lat,lon in centers[p[1]])]
    if len(locations)<200 or len(places)<10000 or not any(len(p)>7 for p in places):
        raise ValueError("Incomplete nationwide results. Catalog unchanged.")
    data = json.dumps({"areas":locations,"places":places}, ensure_ascii=False,
                      separators=(",", ":"), allow_nan=False)
    if api.key in data:
        raise ValueError("Unexpected response. Catalog unchanged.")
    tmp = OUT.with_suffix(".json.tmp")
    tmp.write_text(data, encoding="utf-8")
    tmp.replace(OUT)
    save_place_types(places)
    print(f"Updated {len(places)} places and {len(locations)} departure areas.")
    print(f"Places with TourAPI photos: {sum(len(p) > 7 for p in places)}")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true", help="Check one food page without changing files")
    args = parser.parse_args()
    api = TourAPI(credential())
    if args.check:
        body = api.page("areaBasedList2", 1, contentTypeId=39, arrange="A")
        print("TourAPI food count:", int(body["totalCount"]))
        return
    save_catalog(api)
    print(f"TourAPI calls: {api.calls}")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, KeyError, TypeError, OSError) as exc:
        print(str(exc) if type(exc) is ValueError else "TourAPI import failed.", file=sys.stderr)
        sys.exit(1)
