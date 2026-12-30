// A porta entre o Swift e os módulos: entra e sai texto (JSON).
const { A } = M.dados, X = M.mixes, vai = (f) => (t) => JSON.stringify(f(JSON.parse(t || "null"))) ?? "null";
const ids = (l) => l.map((x) => x.id), acha = (l) => l.map((i) => A.id.get(i)).filter(Boolean), grupo = (m) => ({ k: String(m.k), t: m.t, s: m.s || "", cor: m.cor, c: m.c || "", l: ids(m.l), tipo: m.tipo || "" });
// o que a pessoa disse que gosta (1), adora (2) ou não quer (-1), por estilo e por artista
let GO = { g: {}, a: {} }, chaveM = "", mistos = [];
const quer = (x) => { const n = (x.ps?.length ? x.ps : [x.p]).map((p) => GO.a[p] || 0); if (n.some((v) => v < 0)) return -1; const a = Math.max(0, ...n), g = GO.g[x.g] || 0; return g < 0 && !a ? -1 : a * 4 + Math.max(0, g) * 1.5; };
const deNovo = () => { for (const k of Object.keys(localStorage)) if (k.startsWith("mixesDia")) delete localStorage[k]; X.zera(); };
const doGosto = () => {
  if (![...Object.values(GO.g), ...Object.values(GO.a)].some(Boolean)) return X.mixes();
  const h = new Date().toDateString() + JSON.stringify(GO) + X.Z.n; if (h == chaveM && mistos.length) return mistos;
  const l = A.l, q = A.q;
  try {
    A.l = l.filter((x) => quer(x) >= 0); deNovo(); const um = X.mixes();
    A.q = { ...q }; for (const x of A.l) { const v = quer(x); if (v > 0) A.q[x.id] = (q[x.id] || 0) + v; }
    deNovo(); const dois = X.mixes(), pesa = (m) => m.k == "seu" || String(m.k).startsWith("g-"), nao = new Set(l.filter((x) => quer(x) < 0).map((x) => x.id));
    const r = [...dois.filter((m) => m.k == "seu"), ...um.filter((m) => m.k == "ess"), ...dois.filter((m) => m.k != "seu" && pesa(m)), ...um.filter((m) => m.k != "ess" && !pesa(m))];
    mistos = r.map((m) => ({ ...m, l: m.l.filter((x) => !nao.has(x.id)) })).filter((m) => m.l.length >= 8); chaveM = h;
  } finally { A.l = l; A.q = q; deNovo(); }
  return mistos;
};
globalThis.cerebro = {
  gosto: vai((o) => { GO = { g: o?.g || {}, a: o?.a || {} }; return true; }),
  aprende: vai((t) => { X.aprende(t || {}); chaveM = ""; return X.Z.n; }),
  carrega: vai(({ d, fi }) => {
    M.dados.monta(d, fi); X.zera(); chaveM = "";
    return { l: A.l.map((x) => ({ id: x.id, t: x.tl, ti: x.t, a: x.a, p: x.p, ps: x.ps, al: x.al || "", n: x.n || 0, s: x.s || 0, c: x.c || "", g: x.g || "", y: x.y || 0, d: x.d || 0, f: x.f || "", at: !!x.at, bi: x.bi || 0, gan: x.gan || 0, k: x.k || "" })),
      al: [...A.al.values()].map((o) => ({ k: o.k, t: o.t, a: o.a, y: o.y || 0, c: o.c || "", d: o.d || 0, l: ids(o.l) })),
      ar: [...A.ar.values()].map((q) => ({ n: q.n, c: q.c || "", l: ids(q.l), pa: ids(q.pa), so: !!q.so })), g: [...A.g], p: A.p.map((x) => ({ id: String(x.id), n: x.n, l: x.l || [] })), r: A.r, q: A.q, gs: A.gs };
  }),
  gostos: vai((q) => { A.q = q.q; A.g = new Set(q.g); return true; }),
  mixes: vai(() => doGosto().map(grupo)),
  generos: vai(() => X.generos().map(grupo)),
  epocas: vai(() => X.epocas().map(grupo)),
  artistas: vai((n) => X.artistas(n).map((a) => a.n)),
  parecidas: vai(({ de, n, evita }) => ids(X.parecidas(acha(de), n, new Set(evita), 0.12))),
  espalha: vai((l) => ids(X.espalha(acha(l)))),
  versoes: vai((l) => ids(M.dados.versoes(acha(l)).l)),
  // (a frase vira pedidos; "sal" muda a escolha quando a pessoa pede outra)
  frase: vai(({ t, sal, tira }) => { if (!M.frase.pede(t)) return null; const r = M.frase.escolhe(M.frase.le(t).filter((p) => !(tira || []).includes(p.txt)), 25, sal || 0); return { l: ids(r.l), p: r.ps.map((p) => ({ txt: p.txt, n: M.frase.rotulo(p), tem: p.tem, nao: p.resto || "" })) }; }),
  busca: vai((q) => { const r = M.dados.busca(q); return r && { l: ids(r.l).slice(0, 80), ar: r.ar.slice(0, 12).map((a) => a.n), al: r.al.slice(0, 20).map((a) => a.k) }; }),
};
