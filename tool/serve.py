"""Run the local Flutter web build with a same-origin, key-free TourAPI interface."""
import json
import re
import time
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from threading import Lock
from sync_tour import ROOT, TourAPI, credential

WEB = ROOT / "build/web"
PORT = 8732
ENDPOINTS = {"images": "detailImage2", "common": "detailCommon2", "intro": "detailIntro2"}
TYPES = (12, 39, 39, 14, 12, 38)
cache = {}
locks = [Lock() for _ in range(32)]


def query(uid, part):
    key = (uid, part)
    with locks[hash(key) % len(locks)]:
        previous = cache.get(key)
        if previous and time.monotonic() - previous[0] < 86400:
            return previous[1]
        params = {"contentId": uid}
        if part == "images":
            params["imageYN"] = "Y"
        elif part == "intro":
            params["contentTypeId"] = types[uid]
        body = api.page(ENDPOINTS[part], 1, **params)
        result = json.dumps(body, ensure_ascii=False).encode()
        if api.key.encode() in result:
            raise ValueError("Unexpected response")
        cache[key] = (time.monotonic(), result)
        return result


class Handler(SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_GET(self):
        if not self.path.startswith("/api/"):
            return super().do_GET()
        host = self.headers.get("Host")
        if (host not in (f"127.0.0.1:{PORT}", f"localhost:{PORT}")
                or self.headers.get("Sec-Fetch-Site", "same-origin") != "same-origin"
                or self.headers.get("X-NRGJ") != "1"):
            return self.send_error(403)
        match = re.fullmatch(r"/api/places/(\d+)/(images|common|intro)", self.path)
        if not match or match[1] not in types:
            return self.send_error(404)
        try:
            data = query(*match.groups())
        except (ValueError, OSError, KeyError, TypeError):
            return self.send_error(503, "TourAPI unavailable")
        self.send_response(200)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Cache-Control", "private, max-age=3600")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


if __name__ == "__main__":
    api = TourAPI(credential())
    catalog = json.loads((WEB / "assets/assets/tour.json").read_bytes())
    types = {row[0]: TYPES[row[3]] for row in catalog["places"]}
    server = ThreadingHTTPServer(("127.0.0.1", PORT), partial(Handler, directory=str(WEB)))
    print(f"Serving http://127.0.0.1:{PORT}/", flush=True)
    server.serve_forever()
