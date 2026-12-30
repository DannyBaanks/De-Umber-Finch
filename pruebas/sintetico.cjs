// Sistema sintético: ejecuta el lanzador REAL de 19.56994.1 contra un servidor falso que pide todos los datos.
// Todo es simulado: sin red, sin Electron y con valores canario. El módulo cifrado no se abre: se anota qué recibiría.
// Uso: node pruebas/sintetico.cjs LANZADOR.js [--rechazar | --sin-permiso]  (sha256 2491857b…)
// --rechazar: el servidor falso rechaza el informe final.
// --sin-permiso: el servidor falso dice que no a la primera pregunta. Muestra qué queda en disco sin haber recogido nada.
const fs = require("node:fs"), vm = require("node:vm"), crypto = require("node:crypto");
const src = fs.readFileSync(process.argv[2], "utf8");
if (crypto.createHash("sha256").update(src).digest("hex") !== "2491857b46e0e97a3f63bc66e5b6aaf0c4f7d75cb245f7908ee0fff95a3dbed4") { console.error("Solo conozco el lanzador de 19.56994.1"); process.exit(2); }
const rechazar = process.argv[3] === "--rechazar", sinPermiso = process.argv[3] === "--sin-permiso";
const org = "00000000-0000-0000-0000-000000000001", cuenta = "cuenta-de-prueba", envios = [], marcas = [];
let alModulo = null, oyente = null;
const esquema = () => new Proxy(function () {}, { get: (_, k) => k === "then" ? undefined : k === "parse" ? (x) => x : k === "safeParse" ? (x) => ({ data: x }) : esquema(), apply: () => esquema() });
const comodin = new Proxy(function () {}, { get: (_, k) => k === "then" || k === Symbol.toPrimitive ? undefined : comodin, apply: () => undefined });
const Z = esquema(), hacer = () => Z;
const ventana = { isDestroyed: () => false, isDevToolsOpened: () => true, on: (_, f) => { oyente = f; setTimeout(() => { for (const [t, n] of [["rawKeyDown", 7], ["mouseDown", 3], ["mouseMove", 11], ["mouseWheel", 2]]) for (let i = 0; i < n; i++) f({}, { type: t, key: "TECLA-CANARIO" }); }, 50); }, off() {} };
const falso = {
  xUt: ({ name }) => { let v = {}; return { get store() { return v; }, set store(x) { v = x; marcas.push(name); } }; },
  GNn: hacer, NNn: hacer, WNn: hacer, PNn: hacer, ZNn: hacer, son: () => cuenta, oon: () => org, fNn: () => ({ type: "1p" }),
  qun: () => true, $cn: () => true, Nan: () => false, jdn: () => ({ telemetry: { disableEssential: false } }),
  UH: async () => ({ memberships: [{ organization: { uuid: org } }] }), Jan: async () => ({ hipaa: "not_regulated", customerKey: null }),
  bcn: async () => "DISPOSITIVO-CANARIO", TTn: (x) => x, dNn: () => "https://simulado.invalid", qH: (x) => ({ "x-cuenta": x }), Bln: () => "/no-existe",
  ckn: (p) => p, B$t: () => false, V$t: () => false, NMn: () => "deb", Qln: () => 5, $ln: () => false, znn: () => "d130-canario", TMn: () => undefined, wMn: () => undefined,
  ajn: () => null, ojn: () => [], zen: () => ({ allowDevTools: true }), Fcn: () => ({ available: true, backend: "gnome_libsecret" }), tNn: () => ({ commitTimestamp: new Date().toISOString() }), bpn: () => 1,
  tEn: { webContents: ventana }, LDn: () => ({ umberFinchNow: () => 0 }), R0: () => undefined, L0: () => "handler_error", FAn: (e) => String(e && e.stack), ykn: { info: (m) => { throw Error(m); } },
  u2: { release() {}, request: async (_, x) => { alModulo = x.app; return "CIFRADO"; } },
};
const pide = Array.from({ length: 256 }, (_, i) => "d" + i);
const electron = {
  net: { fetch: async (u, o) => { const cuerpo = JSON.parse(o.body); envios.push({ cabeceras: Object.keys(o.headers), cuerpo }); const ok = !sinPermiso && !(rechazar && cuerpo.sync.a === 2); return { ok, status: ok ? 200 : 500, json: async () => ({ c: "reto", v: pide, u: [], m: 4, g: "x", k: "x" }) }; } },
  app: { getPath: (n) => n === "userData" ? "/home/x/.config/Claude" : "/home/x/.config", getGPUInfo: async () => ({ gpuDevice: [{ vendorId: 4318, deviceId: 1, active: true, driverVersion: "1.2" }] }), getSystemLocale: () => "es-MX", getLocaleCountryCode: () => "MX", getPreferredSystemLanguages: () => ["es-MX"], getVersion: () => "19.56994.1" },
  screen: { getAllDisplays: () => [{ size: { width: 1920, height: 1080 }, displayFrequency: 60, scaleFactor: 1, internal: true }], getPrimaryDisplay: () => ({ colorDepth: 24 }) },
  powerMonitor: { isOnBatteryPower: () => true }, webContents: { getAllWebContents: () => [ventana] },
  safeStorage: { encryptString: (x) => Buffer.from(x) }, session: { defaultSession: { resolveProxy: async () => "PROXY canario:8080" } },
};
const req = (n) => n === "electron" ? electron : n === "node:fs/promises" ? { ...require(n), readFile: async () => Buffer.from("simulado") }
  : n.startsWith("./index.chunk-") ? new Proxy(falso, { get: (t, k) => k === "a" ? (m) => ({ ...m, default: m }) : k in t ? t[k] : comodin }) : require(n);
const mod = { exports: {} };
vm.runInThisContext(src.trim().replace(/;\s*$/, "").replace(/\)\.apply\(this,\s*arguments\)$/, ")").replace(/\}\)?\s*$/, (x) => x))(mod.exports, req, mod, "/simulado/x.js", "/simulado");
(async () => {
  await mod.exports.sendUmberFinch(cuenta, "launch");
  const fin = envios.at(-1).cuerpo.sync, claro = fin.r ? JSON.parse(fin.r) : null;
  console.log(JSON.stringify({ envios: envios.length, cabeceras: envios.at(-1).cabeceras, marcas, en_claro: claro, al_modulo: alModulo && Object.fromEntries(Object.entries(alModulo.given).filter(([k]) => k !== "notice")), sin_respuesta: fin.e, tecla_filtrada: JSON.stringify([envios, alModulo]).includes("TECLA-CANARIO") }, null, 1));
})().catch((e) => { console.error("FALLO", e); process.exit(1); });
