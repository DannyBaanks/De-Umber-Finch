// Ejecuta el lanzador real de Umber Finch con TODO simulado: sin red, sin Electron y sin descifrar nada.
// El interruptor remoto se finge ENCENDIDO. Imprime cuántas veces intentó contactar al servidor.
// Los nombres minificados corresponden solo a Claude Desktop 19.56994.1.
const fs = require("node:fs"), vm = require("node:vm");
const src = fs.readFileSync(process.argv[2], "utf8");
const envios = [], consultas = [];
const comodin = new Proxy(function () {}, { get: (_, k) => k === "then" ? undefined : k === "safeParse" ? (x) => ({ data: x }) : comodin, apply: () => comodin });
const org = "00000000-0000-0000-0000-000000000001", cuenta = "cuenta-de-prueba";
const falso = {
  xUt: () => ({ store: {} }), son: () => cuenta, oon: () => org, fNn: () => ({ type: "1p" }),
  qun: (id) => (consultas.push(id), id === "4002574122"), $cn: () => true, Nan: () => false,
  jdn: () => ({ telemetry: { disableEssential: false } }), UH: async () => ({ memberships: [{ organization: { uuid: org } }] }),
  Jan: async () => ({ hipaa: "not_regulated", customerKey: null }), bcn: async () => undefined, dNn: () => "https://simulado.invalid",
  qH: () => ({}), u2: { release() {} }, ykn: { info: (m) => { throw Error(m); } }, FAn: (e) => String(e && e.stack),
};
const electron = { net: { fetch: async (u, o) => (envios.push([u, o.body]), { status: 500 }) }, app: {}, screen: {}, session: {} };
const req = (n) => n === "electron" ? electron
  : n.startsWith("./index.chunk-") ? new Proxy(falso, { get: (t, k) => k === "a" ? (m) => ({ ...m, default: m }) : k in t ? t[k] : comodin })
  : require(n);
let texto = src.trim();
if (texto.startsWith("(function (exports")) texto = texto.replace(/;\s*$/, "").replace(/\)\.apply\(this,\s*arguments\)$/, ")");
const mod = { exports: {} };
let f = vm.runInThisContext(texto.startsWith("(function (exports") ? texto : `(function (exports, require, module, __filename, __dirname) {${src}\n})`);
f(mod.exports, req, mod, "/simulado/x.js", "/simulado");
(async () => {
  for (const motivo of ["launch", "sign_in"]) await mod.exports.sendUmberFinch(cuenta, motivo);
  await mod.exports.sendUmberFinch(cuenta, "grant", [{ org, id: "x" }]);
  console.log(JSON.stringify({ envios: envios.length, rutas: [...new Set(envios.map((e) => new URL(e[0]).pathname.split("/").pop()))], consultas: [...new Set(consultas)] }));
})().catch((e) => { console.error("FALLO", e); process.exit(1); });
