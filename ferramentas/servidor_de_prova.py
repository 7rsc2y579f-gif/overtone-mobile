"""Um servidor de mentira, com sons gerados na hora, só pra provar o app no simulador.

    python3 ferramentas/servidor_de_prova.py REGISTRO"""
import json, math, os, re, struct, subprocess, sys, tempfile, threading, time, wave
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlsplit

aqui = os.path.dirname(os.path.abspath(__file__))
D = json.load(open(os.path.join(aqui, "..", "Overtone", "Recursos", "demo.json"), encoding="utf8"))
for n, f in enumerate(["FLAC 16/44,1", "M4A 256", "ATMOS 16"]): D["d"]["l"][n][12] = f
FORMATO = {r[0]: r[12] for r in D["d"]["l"]}
pasta = tempfile.mkdtemp(); onda = os.path.join(pasta, "x.wav")
with wave.open(onda, "wb") as w:
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(44100)
    w.writeframes(b"".join(struct.pack("<hh", *[int(4000 * math.sin(i * 0.05))] * 2) for i in range(44100 * 45)))
SOM = {}
for k, jeito in {"flac": ["-f", "flac", "-d", "flac"], "alac": ["-f", "m4af", "-d", "alac"], "aac": ["-f", "m4af", "-d", "aac"]}.items():
    subprocess.run(["afconvert", *jeito, onda, os.path.join(pasta, k)], check=True); SOM[k] = open(os.path.join(pasta, k), "rb").read()

# os audiobooks que os aparelhos dividem
L, LA, FORA = {}, {}, {}


def estante(o):
    k, t = o["id"], max(o.get("pos", 0), o.get("mm", 0), o.get("quando", 0))
    if FORA.get(k, 0) >= t: return {"fora": FORA[k]}
    FORA.pop(k, None); d = L.setdefault(k, {"id": k, "gr": {}, "ce": [], "pos": -1, "mm": -1}); lugar, gosto = ("fr", "seg", "ouvidas", "trecho", "vel", "pos"), ("marcas", "narra", "fala", "modelo", "mm")
    for c, v in o.items():
        if c in lugar and o.get("pos", 0) <= d["pos"] and c != "pos" or c in gosto and o.get("mm", 0) <= d["mm"] and c != "mm" or c in ("pos", "mm"): continue
        if c in lugar + gosto or not d.get(c): d[c] = v
    d["pos"], d["mm"] = max(d["pos"], o.get("pos", 0)), max(d["mm"], o.get("mm", 0)); return {"falta": [n for n in ("texto", "capa") if (k, n) not in LA]}


registro = open(sys.argv[1], "w", buffering=1); trava = threading.Condition()
E = {"v": 1, "manda": [], "pc": {"ap": "pc-de-prova", "nome": "PC", "tipo": "pc", "saida": "", "vivo": True, "id": "", "i": 0, "s": 0, "d": 45, "toca": False, "vol": 0.5, "rep": 0, "alt": False, "fv": 1}}


def pc_mexe():
    time.sleep(1)
    with trava: E["manda"].append({"o": "pausa", "v": None}); trava.notify_all()
    time.sleep(4); x = [r[0] for r in D["d"]["l"][:5]]
    with trava: E["pc"].update(id=x[3], i=3, s=20, toca=True, fv=2); E["fila"] = x; E["v"] += 1; trava.notify_all()


class A(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def log_message(self, *a): pass
    def manda(self, b, tipo="application/json", c=200, mais={}):
        if not isinstance(b, bytes): b = json.dumps(b).encode()
        self.send_response(c); self.send_header("Content-Type", tipo); self.send_header("Content-Length", str(len(b)))
        for k, v in mais.items(): self.send_header(k, v)
        self.end_headers(); self.wfile.write(b)
    def som(self, i):
        f = FORMATO[i]; k = "flac" if f.startswith("FLAC") else "alac" if f.startswith("ALAC") else "aac"; b = SOM[k]; tipo = "audio/flac" if k == "flac" else "audio/mp4"
        r = re.match(r"bytes=(\d+)-(\d*)", self.headers.get("Range") or "")
        if not r: return self.manda(b, tipo, mais={"Accept-Ranges": "bytes"})
        a = int(r[1]); z = min(int(r[2]) if r[2] else len(b) - 1, len(b) - 1)
        self.manda(b[a:z + 1], tipo, 206, {"Accept-Ranges": "bytes", "Content-Range": f"bytes {a}-{z}/{len(b)}"})
    def do_GET(self):
        c = self.path.split("?")[0].removeprefix("/api/musica"); registro.write(f"GET {self.path} {self.headers.get('Range', '')}\n")
        if c == "": return self.manda(D["d"])
        if c == "/fichas": return self.manda(D["fi"] or {})
        if c.startswith("/som/"): return self.som(c[5:])
        if c.startswith("/letra/"): return self.manda({"l": [[1, "first line"], [4, "two words", [[4, "two "], [5, "words"]]], [8, "\uc548\ub155"]], "de": "prova"})
        if c == "/junto": return self.manda({"l": E.get("fila", []), **{k: E["pc"][k] for k in ("fv", "i", "s", "toca")}})
        if c == "/livros/estante":
            with trava: return self.manda({"marca": "m%d" % hash(json.dumps([L, FORA], sort_keys=True)), "l": [d for d in L.values() if d.get("texto")], "fora": FORA})
        if c == "/livros/estante/arquivo":
            q = {k: v[0] for k, v in parse_qs(urlsplit(self.path).query).items()}; b = LA.get((q["id"], q["n"]))
            return self.manda(b, "application/octet-stream") if b else self.manda({"erro": "nao tem"}, c=404)
        self.manda({"erro": "nao tem"}, c=404)
    def do_POST(self):
        c = self.path.removeprefix("/api/musica"); cru = self.rfile.read(int(self.headers.get("Content-Length") or 0))
        if c.startswith("/livros/estante/arquivo?"):
            q = {k: v[0] for k, v in parse_qs(urlsplit(c).query).items()}; k, n = q["id"], q["n"]; registro.write(f"POST {c[:120]} {len(cru)}\n")
            if n.isdigit() and cru[:4] != b"fLaC": return self.manda({"erro": "nao e FLAC"}, c=400)
            with trava:
                LA[k, n] = cru
                if n.isdigit(): L[k]["gr"][n] = json.loads(q["g"])
                elif n.endswith(".cena"): L[k]["ce"].append(int(n[:-5]))
                else: L[k][n] = True
            return self.manda({"ok": True})
        o = json.loads(cru or b"{}"); registro.write(f"POST {c} {json.dumps(o)[:220]}\n")
        if self.headers.get("X-Correio") != "1": return self.manda({"erro": "sem cabecalho"}, c=403)
        if c == "/livros/estante":
            with trava: return self.manda(estante(o))
        if c == "/livros/estante/apaga":
            with trava: L.pop(o["id"], None); FORA[o["id"]] = int(time.time())
            return self.manda({"ok": True})
        if c == "/gosto": threading.Thread(target=pc_mexe, daemon=True).start(); return self.manda({"ok": True})
        if c == "/playlist": return self.manda({"id": "ab12", "pos": 1, "m": {"p": [{"id": "ab12", "n": o.get("n", ""), "l": o.get("l", [])}]}})
        if c == "/manda":
            if o["o"] in ("pausa", "fila"):
                with trava: E["pc"]["toca"] = o["o"] == "fila"; E["v"] += 1; trava.notify_all()
            return self.manda({"ok": True})
        if c == "/junto":
            with trava:
                if o.get("espera"): trava.wait_for(lambda: E["manda"] or o.get("vi") != str(E["v"]), 20)
                m = E["manda"] if o.get("espera") else []
                if m: E["manda"] = []
                return self.manda({"v": str(E["v"]), "l": [E["pc"]], "manda": m})
        self.manda({"ok": True})


ThreadingHTTPServer(("127.0.0.1", 8123), A).serve_forever()
