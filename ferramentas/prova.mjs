// node ferramentas/prova.mjs [lista.json]: confere o cérebro fora do iPhone, com uma lista inventada ou com a sua.
import fs from "node:fs"; import vm from "node:vm"; import assert from "node:assert";
const de = process.argv[2] || new URL("../Overtone/Recursos/demo.json", import.meta.url), g = JSON.parse(fs.readFileSync(de, "utf8"));
for (const li of ["pt", "en"]) {
  const c = vm.createContext({}); vm.runInContext(fs.readFileSync(new URL(`../Overtone/Recursos/cerebro-${li}.js`, import.meta.url), "utf8"), c);
  const p = (f, x) => { const t = performance.now(), r = JSON.parse(c.cerebro[f](JSON.stringify(x ?? null))); console.log(li, f, Math.round(performance.now() - t) + " ms"); return r; };
  const a = p("carrega", { d: g.d, fi: g.fi || null }); assert(a.l.length && a.al.length && a.ar.length); console.log(a.l.length, a.al.length, a.ar.length);
  const m = p("mixes"); assert(m.length > 3); console.log(m.map((x) => x.t).join(" | "));
  assert(p("generos").length); p("epocas"); assert(p("parecidas", { de: [a.l[0].id], n: 10, evita: [] }).length); assert.equal(p("espalha", a.l.map((x) => x.id)).length, a.l.length);
  const b = p("busca", a.l[0].t); assert(b.l.includes(a.l[0].id)); p("versoes", a.l.map((x) => x.id)); p("artistas", 9); p("gostos", { q: {}, g: [] });
}
console.log("tudo certo");
