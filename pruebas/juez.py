"""Juez independiente del código Zig: valida un app.asar y extrae archivos. No importa nada del proyecto."""
import hashlib, json, os, struct, sys

def abrir(ruta):
    d = open(ruta, "rb").read()
    _, largo, _, n = struct.unpack("<4I", d[:16])
    return d, json.loads(d[16:16 + n]), 8 + largo

def recorrer(nodo, pre=""):
    for k, v in nodo["files"].items():
        if "files" in v: yield from recorrer(v, pre + k + "/")
        elif "offset" in v: yield pre + k, v

def trozo(d, base, v):
    i = base + int(v["offset"])
    return d[i:i + v["size"]]

def integridad(ruta):
    d, h, base = abrir(ruta); total = 0
    for p, v in recorrer(h):
        i = v.get("integrity")
        if not i: continue
        c = trozo(d, base, v); b = i["blockSize"]
        assert hashlib.sha256(c).hexdigest() == i["hash"], p
        assert [hashlib.sha256(c[o:o + b]).hexdigest() for o in range(0, len(c), b)] == i["blocks"] or not c, p
        total += 1
    print(f"integridad correcta en {total} archivos")

def cambiados(a, b):
    da, ha, base = abrir(a); db, hb, base2 = abrir(b)
    assert len(da) == len(db) and base == base2
    fuera = [p for p, v in recorrer(ha) if trozo(da, base, v) != trozo(db, base, v)]
    print("\n".join(sorted(fuera)))

def extraer(ruta, texto, destino):
    d, h, base = abrir(ruta)
    for p, v in recorrer(h):
        c = trozo(d, base, v)
        if p.endswith(".js") and texto.encode() in c:
            open(destino, "wb").write(c); return
    sys.exit("no encontrado")

def sintetico(ruta, archivos):
    """Paquete mínimo: archivos = JSON {nombre: texto}."""
    cuerpo = b""; files = {}
    for k, t in json.loads(archivos).items():
        c = t.encode(); s = hashlib.sha256(c).hexdigest()
        files[k] = {"size": len(c), "offset": str(len(cuerpo)), "integrity": {"algorithm": "SHA256", "hash": s, "blockSize": 4194304, "blocks": [s]}}
        cuerpo += c
    j = json.dumps({"files": files}, separators=(",", ":")).encode(); pad = -len(j) % 4
    open(ruta, "wb").write(struct.pack("<4I", 4, len(j) + pad + 8, len(j) + pad + 4, len(j)) + j + b"\0" * pad + cuerpo)

globals()[sys.argv[1]](*sys.argv[2:])
