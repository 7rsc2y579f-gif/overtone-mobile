// Feito por ferramentas/cerebro.py. Não edite aqui.
(() => {
const M = {};
var localStorage = globalThis.localStorage || (globalThis.localStorage = {});
M.fora = (() => {
const FORA = {"J-pop e anime": "J-pop and anime", "Shoegaze e dream pop": "Shoegaze and dream pop", "Emo e pós-hardcore": "Emo and post-hardcore", "Rock alternativo": "Alternative rock", "Rock clássico": "Classic rock", "Metal e nu metal": "Metal and nu metal", "R&B e soul": "R&B and soul", "Rap e trap": "Rap and trap", "Rap geek": "Geek rap", "MPB e samba": "MPB and samba", "Rock e festa do Brasil": "Brazilian rock and party", "Jazz e bossa": "Jazz and bossa", "Chanson francesa": "French chanson", "Anos dourados": "Golden years", "Eletrônica e dance": "Electronic and dance", "Trilhas sonoras": "Soundtracks", "Clássica e calma": "Classical and calm", "Latinas": "Latin", "Outros": "Other"};
const decada = (d) => (d < 2000 ? String(d).slice(2) : d) + "s";
const LINGUA = "en";

return { FORA, decada, LINGUA };
})();
M.nomes = (() => {
// Os nomes: o mesmo artista escrito de jeitos diferentes vira um só, quem participa vai pra página dele, e o título fica sem enfeite.
const sem = (t) => t.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();
/** "Fulano Oficial" e "Fulano Cantor" são nomes de canal, não de artista. */
const semCanal = (n) => n.replace(/\s+(?:oficial|official|cantora?)$/i, "");
/** A chave de um artista: sem acento, sem maiúscula, e "e", "and" e "&" valem o mesmo. */
const chave = (n) => sem(semCanal(n || "")).replace(/\s+(?:e|and|&)\s+/g, " & ").replace(/[’'`´.]/g, "").replace(/\s+/g, " ").trim();
const DURO = /\s*(?:;|\s\/\s|,(?!\s*the\b)|\s[([]?\b(?:feat|ft|featuring|part)\b\.?\s)\s*/i, MOLE = /\s+(?:&|e|and|with|x|vs\.?)\s+/gi, BANDA = /^(?:the|his|her|os|as|seus|sua)\s/i;
const FEAT = /\s*[([]\s*(?:feat|ft|featuring|part|with|com a participa[cç][aã]o de)\b\.?\s+([^)\]]+)[)\]]|\s+(?:feat|ft)\b\.?\s+([^-–|｜()]+)$/i, FEAT2 = /\s(?:feat|ft)\b\.?\s+([^-–|｜()]+)/i;
/* o que vem do nome de um vídeo ou de uma loja e não diz nada da música */
const ENFEITE = /\s*[([]\s*(?:(?:v[ií]deo\s?)?clipe oficial|v[ií]deo oficial|[aá]udio oficial|official (?:music )?(?:video|audio)|official lyric video|lyric video|visualizer|album version|lp version|single version)\s*[)\]]/gi;
const partes = (a) => a.split(DURO).map((x) => { x = x.replace(/^[\s,&]+|[\s,]+$/g, ""); return /[)\]]$/.test(x) && !/[([]/.test(x) ? x.slice(0, -1).trim() : x; }).filter(Boolean);
/** O título sem "(feat. alguém)", sem "(Clipe Oficial)" e sem o artista na frente. O nome inteiro continua guardado. */
function titulo(t, a = "") {
  let r = t.replace(FEAT, "").replace(ENFEITE, "").replace(/\s+-\s+Single$/i, "").replace(/\s+-$/, "").trim(); if (a) for (const q of [a, semCanal(a)]) { const m = r.match(/^(.+?)\s+[-–]\s+(.+)$/); if (m) r = comeca(m[1], q) != null ? m[2] : comeca(m[2], q) != null ? m[1] : r; } r = r.replace(/\s{2,}/g, " ").trim(); return r || t;
}
/** Tira do fim do título o que o nome do álbum já diz: "(Live in Budapest)" num disco ao vivo em Budapeste. */
function semAlbum(t, al) { const cru = (s) => ` ${sem(s || "").replace(/[^\p{L}\p{N}]+/gu, " ").trim()} `, m = al && (t.match(/^(.+?)\s*[([]([^()[\]]+)[)\]]$/) || t.match(/^(.+?)\s+[-–]\s+(.+)$/)); if (!m) return t; const d = cru(al), q = cru(m[2]); return q.length > 5 && d.includes(q) && !d.includes(cru(m[1])) ? m[1] : t; }
/** Se o texto começa pelo artista, devolve o que vem depois dele ("Fulano e Beltrano (DVD)" -> " e Beltrano"). */
function comeca(t, a) { const x = t.replace(/\s*[([].*$/, ""); if (!sem(x).startsWith(sem(a))) return null; const r = x.slice(a.length); return !r || /^\s*(?:,|&|\s(?:e|and|feat|ft|part|x)\b)/i.test(r) ? r : null; }
function convidados(t, a = "") {
  const m = FEAT.exec(t), k = m ? m[1] || m[2] : FEAT2.exec(t)?.[1], v = a && t.match(/^(.+?)\s+[-–]\s+(.+)$/), j = v ? comeca(v[1], a) ?? comeca(v[2], a) ?? "" : "";
  return [k, k ? "" : j.replace(/^\s*(?:,|&|(?:e|and|feat|ft|part|x)\b\.?)\s*/i, "")].filter(Boolean).flatMap(partes).map((x) => x.replace(/^@/, ""));
}
/** Quem o próprio título diz que participa: as chaves, juntas num texto só. */
const noTitulo = (t) => { const m = FEAT.exec(t) || FEAT2.exec(t); return m ? chave(m[1] || m[2]) : ""; };
/* duplas que aparecem no meio das listas de convidados */
const DUPLAS = new Set(["henrique & juliano", "joao neto & frederico", "jorge & mateus", "bruno & marrone", "maiara & maraisa", "ze neto & cristiano", "matheus & kauan", "simone & simaria", "diego & victor hugo", "cesar menotti & fabiano", "victor & leo", "chitaozinho & xororo", "zeze di camargo & luciano", "edson & hudson", "george henrique & rodrigo", "guilherme & benuto", "hugo & guilherme", "israel & rodolffo", "fernando & sorocaba", "munhoz & mariano", "joao bosco & vinicius", "leandro & leonardo", "flavel & neto", "anavitoria", "simon & garfunkel", "hall & oates"]);
const VERSAO = /\b(ao vivo|live|acustic[oa]?|acoustic|remix|mix|remaster(?:ed|izado)?|remasterizada|demo|instrumental|karaoke|sped up|slowed|reverb|version|versao|edit|session|sessions|unplugged|orchestral|orquestral|stripped|mono|stereo|extended|clipe|bonus|dvd|alternate|take|cover|reprise|radio)\b/;
/** O nome sem a versão, pra juntar a ao vivo com a de estúdio: ["creep", "Live"]. */
function base(t, a = "") {
  let n = titulo(t, a), v = []; for (let k = 0; k < 4; k++) { const m = /^(.+?)\s*(?:[([]([^()[\]]*)[)\]]|\s-\s+([^-]+))$/.exec(n); if (!m || !VERSAO.test(sem(m[2] ?? m[3])) || (a && chave(m[1]) == chave(a))) break; v.unshift((m[2] ?? m[3]).trim()); n = m[1].trim(); }
  return [sem(n).replace(/[^\p{L}\p{N}]+/gu, " ").trim() || sem(n), v.join(", ")];
}
/** Recebe [artista, artista do álbum, título] de cada música e devolve quem é quem. `juntos`: o que a pessoa disse que é a mesma pessoa. */
function quemEQuem(l, juntos = {}) {
  const inteiros = new Map(), sozinhos = new Map(), jeitos = new Map(), conta = (n) => { const k = chave(n), m = jeitos.get(k) || jeitos.set(k, new Map()).get(k); m.set(n, (m.get(n) || 0) + 1); };
  for (const [a, aa] of l) { const p = partes(a); p.forEach((x) => inteiros.set(chave(x), (inteiros.get(chave(x)) || 0) + 1)); if (p.length == 1) sozinhos.set(chave(p[0]), (sozinhos.get(chave(p[0])) || 0) + 1); if (aa) inteiros.set(chave(aa), inteiros.get(chave(aa)) || 1); }
  const feitos = new Map(), solto = (n, eu) => { const k = chave(n); return k != eu && inteiros.has(k); };
  /* "A & B" só se separa quando um dos dois também existe sozinho; dupla e banda ficam inteiras */
  const abre = (n, lista) => {
    const k = chave(n); if (feitos.has(k)) return feitos.get(k); feitos.set(k, [n]); if (DUPLAS.has(k)) return [n]; const c = [...n.matchAll(MOLE)]; let r = [n];
    for (const m of c) { const e = n.slice(0, m.index), d = n.slice(m.index + m[0].length); if (BANDA.test(d) || !e || !d) continue; const se = solto(e, k), sd = solto(d, k); if (se || sd) { r = [...abre(e), ...abre(d)]; break; } }
    /* numa lista de convidados o último "&" é só o fim da lista; e em "A & B & C" o primeiro é quem canta */
    const e = c.filter((m) => m[0].trim() == "&" && !BANDA.test(n.slice(m.index + m[0].length))); if (r.length == 1 && e.length && (e.length > 1 || (lista === true && !(sozinhos.get(k) > 0)))) { const m = e[0]; r = [n.slice(0, m.index), ...abre(n.slice(m.index + m[0].length), e.length < 2)]; }
    feitos.set(k, r); return r;
  };
  const cru = l.map(([a, , t]) => { const c = partes(a), p = c.flatMap((x) => abre(x, c.length > 1)), f = convidados(t, a).flatMap((x) => abre(x, true)); return [...p, ...f]; }); cru.forEach((p) => p.forEach(conta));
  const nome = new Map(); for (const [k, m] of jeitos) nome.set(k, [...m].sort((a, b) => (a[0] != semCanal(a[0])) - (b[0] != semCanal(b[0])) || (sem(b[0]) != b[0].toLowerCase()) - (sem(a[0]) != a[0].toLowerCase()) || b[1] - a[1] || (a[0] == a[0].toUpperCase()) - (b[0] == b[0].toUpperCase()))[0][0]); for (const [k, n] of nome) nome.set(k, semCanal(n));
  const colado = new Map([...nome.keys()].filter((k) => k.includes(" ")).map((k) => [k.replace(/ /g, ""), k])), certo = (n) => { let k = chave(n), g = 0; if (!k.includes(" ") && !sozinhos.has(k) && colado.has(k)) k = colado.get(k); while (juntos[k] && juntos[k] != k && g++ < 5) k = juntos[k]; return nome.get(k) || n; };
  return { de: cru.map((p) => [...new Set(p.map(certo))]), certo, abre };
}

return { chave, titulo, semAlbum, convidados, noTitulo, base, quemEQuem };
})();
M.dados = (() => {
// O acervo: músicas, álbuns e artistas, montados a partir da lista do servidor.
const motor = () => Promise.reject(), pede = () => Promise.reject(), fala = (v) => M.fora.FORA[v] ?? v;

const { base, chave, noTitulo, quemEQuem, semAlbum, titulo } = M['nomes'];
/* um mapa que também acha pelo nome antigo ou escrito de outro jeito */
class Mapa extends Map { ap = new Map(); get(k) { return super.get(k) ?? super.get(this.ap.get(k)); } }
const A = { l: [], id: new Map(), al: new Mapa(), ar: new Mapa(), g: new Set(), p: [], r: [], t: [], q: {}, gs: {}, v: "", pronto: false };
const limpa = (t) => t.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();
const ordem = new Intl.Collator("en-US", { numeric: true, sensitivity: "base" });
let bruto = null;
function monta(d, fi) {
  bruto = [d, fi];  const casa = new Map(); for (const x of d.l) { if (!casa.has(x[3])) casa.set(x[3], new Set()); casa.get(x[3]).add(x[8] || x[2]); }
  let juntos = {}; try { juntos = JSON.parse(localStorage.juntos || "{}"); } catch {} const Q = quemEQuem(d.l.map((r) => [r[2], r[8], r[1]]), juntos), semS = (t) => t.replace(/ - (Single|EP)$/i, "");
  A.id = new Map(); A.al = new Mapa(); A.ar = new Mapa(); A.junto = juntos; A.gs = Object.fromEntries(Object.entries(d.gs || {}).map(([k, v]) => [k, fala(v)])); A.v = d.v;
  A.l = d.l.map((r, i) => {
    const f = fi?.f?.[r[0]], z = f && fi.al?.[f[0]], falso = !r[3] || casa.get(r[3]).size > 3 || /^#?\d{1,3}$/.test(r[3]); // (pasta numerada não é álbum)
    const al = (falso ? z?.[0] : r[3]) || "", aa = (falso ? z?.[3] : r[8]) || r[2], at = r[12].startsWith("ATMOS"), bi = +(r[12].match(/^(?:FLAC|ALAC) (\d+)/)?.[1] || 0), tx = +(r[12].split("/")[1] || "0").replace(",", ".");
    const ps = Q.de[i], p = ps[0] || r[2], dona = Q.abre(aa).map(Q.certo)[0] || aa, x = { id: r[0], t: r[1], tl: semAlbum(titulo(r[1], p), al), a: r[2], p, ps, al, n: falso ? 0 : r[4], s: r[5], c: r[7], aa: dona, g: r[9], y: r[10] || +(z?.[2] || "").slice(0, 4) || 0, d: r[11], f: r[12], at, bi, hi: bi > 16 || tx > 48, gan: f?.[1] || 0 };
    const nt = noTitulo(r[1]); if (nt && ps.length > 1) { const f = ps.slice(1).filter((n) => nt.includes(chave(n))); if (f.length) x.ft = f; } x.b = limpa(`${x.t} ${x.a} ${ps.join(" ")} ${al}`); x.k = al ? limpa(dona + "\n" + semS(al)) : ""; A.id.set(x.id, x);
    if (x.k) { const velha = limpa(aa + "\n" + semS(al)); if (velha != x.k) A.al.ap.set(velha, x.k); let o = A.al.get(x.k); if (!o) A.al.set(x.k, (o = { k: x.k, t: semS(al), a: dona, y: x.y, c: x.c, l: [], d: 0 })); o.l.push(x); o.d = Math.max(o.d, x.d); o.c ||= x.c; o.y ||= x.y; }
    ps.forEach((n, k) => { let q = A.ar.get(n); if (!q) A.ar.set(n, (q = { n, l: [], pa: [], c: "" })); (k ? q.pa : q.l).push(x); if (!k) q.c ||= x.c; }); if (r[2] != p) A.ar.ap.set(r[2], p); return x;
  });
  /* quem só aparece como convidado também tem página, mas não entra na lista de artistas */
  for (const q of A.ar.values()) if (!q.l.length) { q.so = true; q.l = q.pa; q.c = q.l.find((x) => x.c)?.c || ""; }
  for (const o of A.al.values()) o.l.sort((a, b) => (a.n || 999) - (b.n || 999) || ordem.compare(a.t, b.t)); minhas(d); A.pronto = true;
}
function minhas(d) { A.g = new Set(d.g || []); const m = d.m || {}; A.p = m.p || []; A.r = m.r || []; A.t = m.t || []; doSite = m.q || {}; soma(); }
/** Diz que dois nomes são da mesma pessoa. Fica neste PC. */
function junta1(de, em) { const j = { ...A.junto, [chave(de)]: chave(em) }; if (de == em) delete j[chave(de)]; localStorage.juntos = JSON.stringify(j); return refaz(); }
function separa(n) { const k = chave(n); localStorage.juntos = JSON.stringify(Object.fromEntries(Object.entries(A.junto).filter(([a, b]) => a != k && b != k))); return refaz(); }
const juntados = (n) => Object.values(A.junto || {}).includes(chave(n));
const refaz = () => bruto && monta(...bruto);
/** As versões da mesma música numa linha só: {l: o que aparece, v: id -> as outras}. */
function versoes(l) {
  const g = new Map(), v = new Map(), n = (x) => (x._b ??= base(x.t, x.p)); for (const x of l) { const k = x.p + "\n" + n(x)[0]; (g.get(k) || g.set(k, []).get(k)).push(x); }
  const r = []; for (const q of g.values()) { if (q.length < 2) { r.push(q[0]); continue; } const m = q.slice().sort((a, b) => !!n(a)[1] - !!n(b)[1] || (A.q[b.id] || 0) - (A.q[a.id] || 0))[0]; r.push(m); v.set(m.id, q.filter((x) => x != m)); } return { l: r, v, nome: (x) => n(x)[1] || x.al || "" };
}
/* o mesmo álbum em outra edição: "Nome (Deluxe)", "Nome (Ao Vivo)", "Nome - Remixes" */
const EDICAO = /\b(deluxe|expanded|anniversary|edition|edicao|special|complete|bonus|remaster(?:ed|izado)?|remix(?:es|ed)?|live|ao vivo|acoustic|acustico|unplugged|sessions?|version|versao|instrumentals?|demos?|explicit|clean|mono|stereo|reissue|extended|sped up|slowed)\b/;
function baseDisco(t) { let r = t.trim(); for (let k = 0; k < 4; k++) { const m = /^(.+?)\s*(?:[([]([^()[\]]*)[)\]]|\s[-–:]\s+([^-–]+))$/.exec(r); if (!m || !EDICAO.test(limpa(m[2] ?? m[3]))) break; r = m[1].trim(); } return limpa(r.replace(/\s+(?:deluxe|remixes|ao vivo|live)$/i, "")).replace(/[^\p{L}\p{N}]+/gu, " ").trim() || limpa(t); }
/** As músicas deste álbum que a pessoa também tem ao vivo, em remix ou acústica, em outro lugar. */
function versoesDe(o) { const n = (x) => (x._b ??= base(x.t, x.p)), q = new Map(o.l.map((x) => [n(x)[0], n(x)[1]])); return (A.ar.get(o.a)?.l || []).filter((x) => x.k != o.k && q.has(n(x)[0]) && (n(x)[1] || q.get(n(x)[0]))).slice(0, 12); }
/* o que veio do Last.fm entra junto com o que foi ouvido aqui: vale o maior dos dois */
let doSite = {}, deLa = {}; const soma = () => { A.q = { ...doSite }; for (const [i, q] of Object.entries(deLa)) if (A.id.has(i)) A.q[i] = Math.max(A.q[i] || 0, q); };
const poeGosto = (m) => { deLa = m || {}; soma(); };
/** Só o que já está guardado no PC, sem falar com o servidor (a busca rápida usa). */
async function soLocal() { let g = null; try { g = JSON.parse((await motor("lista_local")) || "null"); } catch {} if (g?.d) monta(g.d, g.fi); else await abre(() => {}); }
async function abre(mudou) {
  let g = null; try { g = JSON.parse((await motor("lista_local")) || "null"); } catch {} if (g?.d) { monta(g.d, g.fi); mudou(); }
  for (;;) { let d; try { d = await pede("" + (g?.d ? "?v=" + encodeURIComponent(g.d.v) : "")); } catch (e) { if (!g?.d) throw e; return false; }
    if (d.lendo) { mudou(d); await new Promise((r) => setTimeout(r, 2000)); continue; }
    if (d.igual) { const nd = { ...g.d, ...(d.g ? { g: d.g } : {}), ...(d.m ? { m: d.m } : {}) }; d = nd; } else if (!d.l) throw "The server sent something I couldn't read.";
    let fi = g?.fi; try { fi = await pede("/fichas"); } catch {} monta(d, fi); motor("lista_guarda", { t: JSON.stringify({ d, fi }) }); mudou(); return true; }
}
async function gosta(x) { const s = !A.g.has(x.id); s ? A.g.add(x.id) : A.g.delete(x.id); try { await pede("/gosto", { id: x.id, sim: s }); } catch (e) { s ? A.g.delete(x.id) : A.g.add(x.id); throw e; } return s; }
async function lista(c) { const r = await pede("/playlist", c); if (r.p) A.p = r.p; else { const d = await pede(""); if (d.m) A.p = d.m.p || []; } return r; }
/* a distância entre duas palavras: letra trocada, a mais, a menos ou fora de ordem conta 1 */
function longe(a, b, max) {
  if (Math.abs(a.length - b.length) > max) return 9; let p = [], v = [...Array(b.length + 1).keys()];
  for (let i = 1; i <= a.length; i++) { const n = [i]; let m = i; for (let j = 1; j <= b.length; j++) { n[j] = Math.min(v[j] + 1, n[j - 1] + 1, v[j - 1] + (a[i - 1] != b[j - 1])); if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]) n[j] = Math.min(n[j], p[j - 2] + 1); m = Math.min(m, n[j]); } if (m > max) return 9; p = v; v = n; } return v[b.length];
}
let voc = null, vocDe = null; function vocabulario() { if (vocDe == A.l) return voc; vocDe = A.l; voc = new Map(); for (const x of A.l) for (const w of new Set(x.b.split(/[^\p{L}\p{N}]+/u))) if (w.length > 2) voc.set(w, (voc.get(w) || 0) + 1); return voc; }
/** A palavra da pasta mais perto da que a pessoa escreveu. */
function conserta(w) { const max = w.length > 7 ? 2 : w.length > 3 ? 1 : 0; if (!max) return w; let r = w, n = 99; for (const [v, q] of vocabulario()) { let d = longe(w, v, max); if (d > max && v.length > w.length) d = longe(w, v.slice(0, w.length), max) + 0.4; if (d > max + 0.4) continue; d += (v[0] != w[0]) * 0.5 - Math.min(0.3, q / 200); if (d < n) { n = d; r = v; } } return r; }
function busca(q) {
  const p = limpa(q).split(/\s+/).filter(Boolean); if (!p.length) return null; const r = procura(p); if (r.l.length || r.ar.length || r.al.length) return r;
  const c = p.map((w) => { for (const v of vocabulario().keys()) if (v.includes(w)) return w; return conserta(w); }); if (c.join() == p.join()) return r; const z = procura(c); if (z.l.length || z.ar.length || z.al.length) z.quis = c.join(" "); return z;
}
function procura(p) {
  const n = p.join(" "), bom = (t) => { t = limpa(t); return t == n ? 3 : t.startsWith(n) ? 2 : t.includes(n) ? 1 : 0; }, tem = (t) => p.every((w) => t.includes(w));
  return { l: A.l.filter((x) => tem(x.b)).map((x) => [bom(x.tl) * 4 + bom(x.p) * 3 + Math.min(2, (A.q[x.id] || 0) / 5), x]).sort((a, b) => b[0] - a[0]).map((x) => x[1]), ar: [...A.ar.values()].filter((a) => tem(limpa(a.n))).sort((a, b) => !!a.so - !!b.so || bom(b.n) - bom(a.n) || b.l.length - a.l.length), al: [...A.al.values()].filter((a) => tem(limpa(a.t + " " + a.a))).sort((a, b) => bom(b.t) - bom(a.t) || b.l.length - a.l.length) };
}
// O sorteio é o mesmo o dia inteiro, e muda no dia seguinte.
function doDia(l, n, sal = 0) { let s = Math.floor(Date.now() / 864e5) * 2654435761 + sal; const r = () => ((s = (s * 1664525 + 1013904223) >>> 0) / 4294967296), c = l.slice(), f = []; s >>>= 0; while (c.length && f.length < n) f.push(c.splice(Math.floor(r() * c.length), 1)[0]); return f; }

return { A, limpa, ordem, monta, junta1, separa, juntados, versoes, baseDisco, versoesDe, poeGosto, soLocal, abre, gosta, lista, busca, doDia };
})();
M.mixes = (() => {
// Os mixes: juntam as músicas pelo som (batida, energia, timbre), pelo estilo e pelo que você ouve.
const { A, doDia, ordem } = M['dados'];
const { LINGUA, decada } = M['fora'];
const CORES = { kpop: ["#ff5fa2", "#6a3df0"], jpop: ["#ff7a59", "#c2185b"], indie: ["#f0a63c", "#7a3b1e"], dream: ["#8f7bff", "#26406f"], emo: ["#e24a4a", "#2a1420"], alt: ["#3f8f6b", "#10312c"], rock: ["#d9822b", "#5a1717"], metal: ["#7d8794", "#16181d"], pop: ["#38b6ff", "#7a3cff"], rnb: ["#b0487a", "#34113f"], rap: ["#f2c230", "#8a3512"], geek: ["#33d1a0", "#0c4a6e"], mpb: ["#4fae4a", "#0d5a4c"], brasil: ["#ffcb2e", "#128a43"], jazz: ["#c49a57", "#3a2417"], chanson: ["#5a7bd8", "#a3324a"], dourados: ["#e6b566", "#8c3f2b"], eletro: ["#00d0d8", "#3a1fb5"], trilha: ["#6f8fa8", "#1b2838"], calma: ["#8fbfae", "#28506a"], latina: ["#ff8a3c", "#b5213f"], outros: ["#8a8f98", "#30343b"] };
const Z = { t: {}, v: new Map(), p: new Map(), n: 0 };
const primeiro = (a) => a.split(/\s*(?:;|,(?!\s*the\b)|\bfeat\.?|\bft\.?|\s\/\s)\s*/i)[0];
const mede = (l) => { const m = l.reduce((a, b) => a + b, 0) / l.length; return [m, Math.sqrt(l.reduce((a, b) => a + (b - m) ** 2, 0) / l.length) || 1]; };
function aprende(t) {
  Z.t = t; Z.v.clear(); Z.p.clear(); cacheD = ""; const l = Object.entries(t).filter(([id, x]) => A.id.has(id) && x?.m); Z.n = l.length; if (l.length < 2) return;
  const cru = l.map(([, x]) => { const o = (Math.log2(x.b / 70) % 1) * 2 * Math.PI; return [Math.cos(o), Math.sin(o), x.f, Math.log(x.l + 1), x.g, x.o, ...x.m.slice(1)]; }), pes = cru[0].map((_, i) => (i < 2 ? 0.9 : i < 6 ? 1.3 : i < 18 ? 1 : 0.5)), z = cru[0].map((_, i) => mede(cru.map((r) => r[i])));
  l.forEach(([id], k) => Z.v.set(id, cru[k].map((x, i) => ((x - z[i][0]) / z[i][1]) * pes[i])));
  const pct = (k) => { const s = l.map(([id, x]) => [x[k], id]).sort((a, b) => a[0] - b[0]); return new Map(s.map(([, id], i) => [id, i / (s.length - 1)])); }, [o, f, br, g] = ["o", "f", "l", "g"].map(pct); for (const [id] of l) Z.p.set(id, { e: 0.45 * o.get(id) + 0.3 * br.get(id) + 0.25 * f.get(id), f: f.get(id), l: br.get(id), g: g.get(id) });
}
const EN = { kpop: 0.75, jpop: 0.65, indie: 0.45, dream: 0.3, emo: 0.7, alt: 0.55, rock: 0.75, metal: 0.92, pop: 0.62, rnb: 0.38, rap: 0.68, geek: 0.66, mpb: 0.32, brasil: 0.7, jazz: 0.25, chanson: 0.3, dourados: 0.5, eletro: 0.85, trilha: 0.3, calma: 0.12, latina: 0.72, outros: 0.5 };
const bpm = (x) => Math.round(Z.t[x.id]?.b || 0), energia = (x) => Z.p.get(x.id)?.e ?? EN[x.g] ?? 0.5, sabe = (x) => Z.v.has(x.id);
function parece(a, b) {
  const p = Z.v.get(a.id), q = Z.v.get(b.id), era = a.y && b.y ? Math.max(0, 1 - Math.abs(a.y - b.y) / 14) : 0.3, ig = a.g && a.g == b.g ? 1 : 0, ar = a.p == b.p ? 1 : 0; if (!p || !q) return 0.55 * ig + 0.25 * era + 0.2 * ar;
  let d = 0; for (let i = 0; i < p.length; i++) d += (p[i] - q[i]) ** 2; return 0.58 * Math.exp(-d / p.length / 0.9) + 0.24 * ig + 0.1 * era + 0.08 * ar;
}
function parecidas(sem, n = 24, evita = new Set(), solto = 0.07) {
  sem = sem.filter(Boolean).slice(0, 10); if (!sem.length) return []; const f = new Set(sem.map((x) => x.id)), por = new Map(), r = [], nm = (x) => (x.tl || x.t).toLowerCase().replace(/\s*[([].*$/, "") + "\n" + (x.p || "").toLowerCase(), ja = new Set([...sem, ...[...evita].map((i) => A.id.get(i)).filter(Boolean)].map(nm)); // (outra cópia da mesma música não é novidade)
  const l = A.l.filter((x) => !f.has(x.id) && !evita.has(x.id) && !ja.has(nm(x))).map((x) => { let m = 0, s = 0; for (const y of sem) { const p = parece(x, y); s += p; if (p > m) m = p; } return [0.6 * m + (0.4 * s) / sem.length + Math.random() * solto + Math.min(6, A.q[x.id] || 0) * 0.006 + (A.g.has(x.id) ? 0.02 : 0), x]; }).sort((a, b) => b[0] - a[0]);
  for (const [, x] of l) { const a = x.p, k = por.get(a) || 0; if (k >= Math.max(2, n / 8)) continue; por.set(a, k + 1); r.push(x); if (r.length >= n) break; } return r;
}
// Põe em ordem pra uma puxar a outra: batida e som parecidos lado a lado, sem repetir artista em seguida.
function emenda(l, ini) { const r = l.slice(), f = [ini ? r.splice(Math.max(0, r.indexOf(ini)), 1)[0] : r.shift()].filter(Boolean); while (r.length) { const u = f.at(-1), bu = Z.t[u.id]?.b; let m = -9, q = 0; r.forEach((x, i) => { const bx = Z.t[x.id]?.b, d = bu && bx ? Math.abs(((Math.log2(bx / bu) + 10.5) % 1) - 0.5) : 0.2, s = parece(u, x) - d * 0.9 - Math.abs(energia(u) - energia(x)) * 0.5 - (u.p == x.p ? 0.6 : 0); if (s > m) { m = s; q = i; } }); f.push(r.splice(q, 1)[0]); } return f; }
const mistura = (l) => { l = l.slice(); for (let i = l.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [l[i], l[j]] = [l[j], l[i]]; } return l; };
// Espalha: cada artista fica distribuído pela fila inteira em vez de cair em bolos.
function espalha(l) { const g = new Map(); for (const x of mistura(l)) { const k = x.p; (g.get(k) || g.set(k, []).get(k)).push(x); } const r = []; for (const v of g.values()) { const p = 1 / v.length, o = Math.random() * p; v.forEach((x, i) => r.push([o + i * p + (Math.random() - 0.5) * p * 0.35, x])); } return r.sort((a, b) => a[0] - b[0]).map((x) => x[1]); }
// Inteligente: espalha e, a cada três, encaixa uma parecida que não estava na lista.
function esperta(l) { const b = espalha(l), usa = new Set(l.map((x) => x.id)), r = [], sug = []; b.forEach((x, i) => { r.push(x); if (i % 3 == 2 && sug.length < 60) { const [y] = parecidas(b.slice(i - 2, i + 1), 1, usa, 0.12); if (y) { usa.add(y.id); r.push(y); sug.push(y.id); } } }); return { l: r, sug }; }

// ---- climas
const G = (o) => (x) => o[x.g] ?? 0, perto = (v, c, l) => Math.max(0, 1 - Math.abs(v - c) / l), rit = (x, a, b) => { let t = Z.t[x.id]?.b || 0; if (!t) return 0.5; const k = (a + b) / 2; while (t < k / 1.42) t *= 2; while (t > k * 1.42) t /= 2; return perto(t, k, b - a); }, P = (x, k) => Z.p.get(x.id)?.[k] ?? 0.5;
const CLIMAS = {
  treino: { t: "Workout", s: "A strong beat to keep going", c: ["#ff4d2e", "#5a0f2e"], g: G({ kpop: 0.8, eletro: 1, rock: 0.8, metal: 1, rap: 0.9, geek: 0.8, pop: 0.6, brasil: 0.5, latina: 0.6, emo: 0.6 }), f: (x) => 0.5 * energia(x) + 0.25 * P(x, "f") + 0.25 * rit(x, 125, 175) },
  festa: { t: "Party", s: "Everyone knows these", c: ["#ffb300", "#d81b73"], g: G({ pop: 1, kpop: 0.9, latina: 1, brasil: 1, eletro: 0.9, rap: 0.7, dourados: 0.6 }), f: (x) => 0.45 * P(x, "f") + 0.25 * energia(x) + 0.2 * rit(x, 96, 132) + 0.1 * Math.min(1, (A.q[x.id] || 0) / 6) },
  foco: { t: "Focus", s: "Stays in the background", c: ["#2bb3a3", "#0e2f45"], g: G({ trilha: 1, jazz: 0.9, calma: 1, dream: 0.8, chanson: 0.4, indie: 0.4 }), f: (x) => 0.6 * perto(energia(x), 0.2, 0.5) + 0.4 * (1 - P(x, "l")) },
  calma: { t: "Calm", s: "Slow and soft", c: ["#9db7d9", "#3b4a78"], g: G({ calma: 1, mpb: 0.8, jazz: 0.7, chanson: 0.7, rnb: 0.6, dream: 0.7, trilha: 0.6, indie: 0.5 }), f: (x) => 0.75 * (1 - energia(x)) + 0.25 * (1 - P(x, "f")) },
  noite: { t: "Late night", s: "Lights off, headphones on", c: ["#7b5cff", "#120d2e"], g: G({ rnb: 1, dream: 1, indie: 0.8, alt: 0.6, eletro: 0.4, rap: 0.3 }), f: (x) => 0.5 * perto(energia(x), 0.35, 0.4) + 0.25 * P(x, "g") + 0.25 * (1 - P(x, "l")) },
  estrada: { t: "Road trip", s: "Windows down", c: ["#ff8a4c", "#27406e"], g: G({ rock: 1, alt: 0.9, indie: 0.9, pop: 0.6, dourados: 0.9, brasil: 0.5, mpb: 0.4, emo: 0.6 }), f: (x) => 0.65 * perto(energia(x), 0.6, 0.4) + 0.35 * rit(x, 105, 140) },
};
const nota = (c, x) => (Z.v.has(x.id) ? 0.5 * c.f(x) + 0.5 * c.g(x) : 0.75 * c.g(x) + 0.05);
const comLimite = (l, n, m) => { const p = new Map(), r = []; for (const x of l) { const a = x.p, k = p.get(a) || 0; if (k >= m) continue; p.set(a, k + 1); r.push(x); if (r.length >= n) break; } return r; };
const doClima = (k, n = 40) => { const c = CLIMAS[k], sal = [...k].reduce((a, b) => a * 31 + b.charCodeAt(0), 7), l = A.l.map((x) => [nota(c, x) + Math.min(5, A.q[x.id] || 0) * 0.012, x]).filter((x) => x[0] > 0.2).sort((a, b) => b[0] - a[0]).slice(0, 220).map((x) => x[1]); return emenda(comLimite(doDia(l, 160, sal), n, 4)); };
function monta({ clima = "", g = "", dec = "", ritmo = "", qual = "", min = 60, de = null }, sorte = 0) {
  let l = A.l.filter((x) => (!g || x.g == g) && (!dec || Math.floor(x.y / 10) * 10 == dec) && (qual != "at" || x.at) && (qual != "less" || x.bi)); const c = CLIMAS[clima]; if (ritmo) { const e = (x) => (Z.t[x.id] ? 0.5 * energia(x) + 0.5 * Math.min(1, Math.max(0, (bpm(x) - 70) / 100)) : energia(x)); l = l.filter((x) => (ritmo == "lento" ? e(x) < 0.4 : ritmo == "rapido" ? e(x) > 0.58 : e(x) >= 0.35 && e(x) <= 0.65)); }
  l = l.map((x) => [(c ? nota(c, x) : 0.4) + (de ? 1.6 * parece(de, x) : 0) + Math.random() * 0.25 + Math.min(5, A.q[x.id] || 0) * 0.01, x]).sort((a, b) => b[0] - a[0]).map((x) => x[1]); const r = []; let s = 0; for (const x of comLimite(l, 400, Math.max(3, min / 12))) { if (x == de) continue; r.push(x); s += x.s; if (s > min * 60) break; } return emenda(de ? [de, ...r] : r, de);
}

// ---- os mixes do dia
let cacheD = "", cache = [];
const nomes = (l) => { const c = new Map(); for (const x of l) { const a = x.p; c.set(a, (c.get(a) || 0) + 1); } return [...c].sort((a, b) => b[1] - a[1]).slice(0, 3).map((x) => x[0]).join(", "); }, cara = (l) => { const v = l.filter((x) => x.c); return (v.find((x) => A.g.has(x.id)) || v.slice().sort((a, b) => (A.q[b.id] || 0) - (A.q[a.id] || 0))[0])?.c || ""; };
function mixes() {
  const h = new Date().toDateString() + "|7|" + Math.round(Z.n / 300); if (h == cacheD && cache.length) return cache; if (h != cacheD && A.l.length) try { const g = JSON.parse(localStorage["mixesDia" + LINGUA] || "0"); if (g?.h == h) { const r = g.r.map((m) => ({ ...m, l: m.l.map((i) => A.id.get(i)).filter(Boolean) })); if (r.every((m) => m.l.length >= 8)) { cacheD = h; return (cache = r); } } } catch {} cacheD = h; const q = (x) => (A.q[x.id] || 0) + (A.g.has(x.id) ? 4 : 0), r = [], po = (k, t, l, c, s, tipo) => l.length >= 8 && r.push({ k, t, l, cor: c, s: s || nomes(l), c: cara(l), tipo });
  const ouv = A.l.filter(q).sort((a, b) => q(b) - q(a)); if (ouv.length > 8) { const top = ouv.slice(0, 40), viz = parecidas(doDia(top, 6, 9), 14, new Set(top.map((x) => x.id)), 0); po("seu", "Your mix", doDia([...doDia(top, 28, 1), ...viz], 42, 2), ["#ff4f6d", "#4b1fa8"]); }
  const sempre = A.l.filter((x) => A.q[x.id] > 1).sort((a, b) => A.q[b.id] - A.q[a.id]).slice(0, 50); po("ess", "Your essentials", sempre, ["#ffb347", "#8a2f2a"], "Your most played ever");
  const gen = new Map(); for (const x of A.l) if (x.g && x.g != "outros") (gen.get(x.g) || gen.set(x.g, { l: [], q: 0 }).get(x.g)).l.push(x); for (const g of gen.values()) g.q = g.l.reduce((a, x) => a + q(x), 0) + g.l.length / 40;
  for (const [k, g] of [...gen].filter((x) => x[1].l.length >= 12).sort((a, b) => b[1].q - a[1].q).slice(0, 6)) po("g-" + k, A.gs[k] || k, emenda(comLimite(doDia(g.l, 200, k.length * 77 + k.charCodeAt(0)), 40, 5)), CORES[k] || CORES.outros);
  const nunca = A.l.filter((x) => !A.q[x.id] && x.c); po("nunca", "Rediscover", doDia(nunca, 40, 5), ["#2ec4b6", "#123a5a"], "In your library and never played");
  const dec = new Map(); for (const x of A.l) if (x.y > 1920) { const d = Math.floor(x.y / 10) * 10; (dec.get(d) || dec.set(d, []).get(d)).push(x); } for (const [d, l] of doDia([...dec].filter((x) => x[1].length > 15 && x[0] < 2020), 2, 6)) po("d-" + d, decada(d), doDia(l, 40, d), ["#e6b566", "#7a2f4b"]);
  for (const [k, c] of Object.entries(CLIMAS)) po("c-" + k, c.t, doClima(k), c.c, c.s, "clima"); cache = r; if (r.length) try { localStorage["mixesDia" + LINGUA] = JSON.stringify({ h, r: r.map((m) => ({ ...m, l: m.l.map((x) => x.id) })) }); } catch {} return r;
}
/* a capa de cada gênero é a do álbum dele que mais tocou, sem repetir capa entre eles */
const doAlbum = (l, ja) => { const m = new Map(); for (const x of l) if (x.c) { const k = x.k || x.id, o = m.get(k) || m.set(k, { c: x.c, q: 0, n: 0 }).get(k); o.q += (A.q[x.id] || 0) + (A.g.has(x.id) ? 1 : 0); o.n++; } const v = [...m.values()].sort((a, b) => b.q - a.q || b.n - a.n), r = v.find((o) => !ja.has(o.c)) || v[0]; if (r) ja.add(r.c); return r?.c || ""; };
const generos = () => { const g = new Map(), ja = new Set(); for (const x of A.l) if (x.g) (g.get(x.g) || g.set(x.g, []).get(x.g)).push(x); return [...g].sort((a, b) => (a[0] == "outros") - (b[0] == "outros") || b[1].length - a[1].length).map(([k, l]) => ({ k, t: A.gs[k] || k, l, c: doAlbum(l, ja), cor: CORES[k] || CORES.outros })); };
const epocas = () => { const g = new Map(); for (const x of A.l) if (x.y > 1920) { const d = Math.floor(x.y / 10) * 10; (g.get(d) || g.set(d, []).get(d)).push(x); } return [...g].filter((x) => x[1].length > 3).sort((a, b) => b[0] - a[0]).map(([k, l], i) => ({ k, t: decada(k), l, c: cara(doDia(l, 30, 3)), cor: [["#ff6f91", "#3d2c8d"], ["#38b6ff", "#23307a"], ["#33d1a0", "#0c4a6e"], ["#ffb300", "#8a3512"], ["#e24a4a", "#3a1730"], ["#e6b566", "#5a3020"], ["#8fbfae", "#28506a"]][i % 7] })); };
const artistas = (n = 14) => { const m = new Map(); for (const x of A.l) { const q = (A.q[x.id] || 0) + (A.g.has(x.id) ? 3 : 0); if (q) m.set(x.p, (m.get(x.p) || 0) + q); } return [...m].sort((a, b) => b[1] - a[1]).slice(0, n).map((x) => A.ar.get(x[0])).filter(Boolean); };
const zera = () => { cache = []; cacheD = ""; };


return { ordem, cara, nomes, CORES, Z, primeiro, aprende, bpm, parece, parecidas, emenda, mistura, espalha, esperta, CLIMAS, monta, mixes, generos, epocas, artistas, zera, energia, sabe };
})();
const LINGUA_EN = true;
M.frase = (() => {
// "3 do Queen, 5 indies e algumas das que mais ouço": lê a frase, separa os pedidos e junta uma lista. Sem rede e sem adivinhar: o que não entendeu, diz.
const { A } = M.dados, { energia } = M.mixes;
const n_ = (s) => String(s || "").normalize("NFKD").replace(/\p{M}/gu, "").toLowerCase().replace(/[^\p{L}\p{N}\s+&]/gu, " ").replace(/\s+/g, " ").trim();
const GEN = { indie: "indie", indies: "indie", kpop: "kpop", "k pop": "kpop", anime: "jpop", animes: "jpop", jpop: "jpop", "j pop": "jpop", "rap geek": "geek", geek: "geek", rap: "rap", trap: "rap", "hip hop": "rap", mpb: "mpb", samba: "mpb", jazz: "jazz", bossa: "jazz", "bossa nova": "jazz", rock: "rock", rocks: "rock", metal: "metal", emo: "emo", shoegaze: "dream", "dream pop": "dream", pop: "pop", eletronica: "eletro", eletronicas: "eletro", electronic: "eletro", dance: "eletro", classica: "calma", classicas: "calma", classical: "calma", rnb: "rnb", "r&b": "rnb", soul: "rnb", trilha: "trilha", trilhas: "trilha", soundtrack: "trilha", soundtracks: "trilha", latina: "latina", latinas: "latina", latin: "latina", alternativo: "alt", alternative: "alt" };
const GS = Object.keys(GEN).sort((a, b) => b.length - a.length);
const NUM = { uma: 1, um: 1, one: 1, duas: 2, dois: 2, two: 2, tres: 3, three: 3, quatro: 4, four: 4, cinco: 5, five: 5, seis: 6, six: 6, sete: 7, seven: 7, oito: 8, eight: 8, nove: 9, nine: 9, dez: 10, ten: 10, quinze: 15, fifteen: 15, vinte: 20, twenty: 20 };
const MAIS = /(que )?(eu )?mais (escuto|ouco|toco|ouvi|escutei|ouvidas?|escutadas?|tocadas?)( por mim)?|(that )?(i|ive) (listen to|play|played) (the )?most|most (played|listened)|mais ouvidas/g;
const RUIDO = /(^| )(e|and|mais|more|plus|algumas?|alguns|umas|uns|some|a few|few|musicas?|cancoes|sons|songs?|tracks?|tunes?|minhas?|meus?|my|suas?|das?|dos?|de|do|by|from|of|the|as|os|a|o|que|com|with|me|toca|tocar|play|coloca|poe|quero|want|so|only|just|coisas?|stuff|for|pra|to)(?= |$)/g;
let ART = null, ver = null;
function artistas() {
  if (ver === A.l && ART) return ART; ver = A.l; ART = new Map(); const po = (k, x) => { k = n_(k); if (k.length > 1) (ART.get(k) || ART.set(k, new Set()).get(k)).add(x); };
  for (const x of A.l) { for (const n of new Set([...(x.ps || []), x.p])) { po(n, x); const s = n_(n).replace(/\b(rapper|oficial|official)\b/g, "").trim(); if (s != n_(n)) po(s, x); } } return ART;
}
// quantas letras é preciso mexer pra uma palavra virar a outra
function longe(a, b) { let p = [...Array(b.length + 1).keys()]; for (let i = 1; i <= a.length; i++) { const q = [i]; for (let j = 1; j <= b.length; j++) q[j] = Math.min(p[j] + 1, q[j - 1] + 1, p[j - 1] + (a[i - 1] != b[j - 1])); p = q; } return p[b.length]; }
function artista(t) {
  const R = artistas(); if (R.has(t)) return t; const T = ` ${t} `; let m = "", q = 0;
  for (const [k] of R) if (k.length > 3 && T.includes(` ${k} `) && k.length > m.length) m = k; if (m) return m;
  if (t.length > 2) for (const [k, s] of R) if (` ${k} `.includes(T) && s.size > q) { m = k; q = s.size; } if (m) return m;
  if (t.length < 4) return ""; let d = Math.max(1, Math.floor(t.length * 0.22)) + 1;
  for (const [k, s] of R) { if (Math.abs(k.length - t.length) >= d) continue; const e = longe(t, k); if (e < d || (e == d && m && s.size > q)) { d = e; m = k; q = s.size; } } return m;
}
function pedaco(t) {
  const o = { txt: t.trim(), n: 0, art: "", gen: "", ano: null, dur: 0, mais: false, fav: false, nunca: false, clima: "", at: false, resto: "" }; let s = ` ${n_(t)} `, m;
  const tira = (r, f) => { const k = s.match(r); if (k) { f(k); s = s.replace(k[0], " "); } };
  tira(/\b(?:ate|under|up to|menos de|less than) (\d+) ?(?:min|minutos?|minutes?)\b/, (k) => (o.dur = k[1] * 60));
  tira(/\b(?:dos |de |from |the )*(?:anos|years) (19|20)?(\d0)\b/, (k) => { const a = +k[2], y = k[1] ? +(k[1] + k[2]) : a > 20 ? 1900 + a : 2000 + a; o.ano = [y, y + 9]; });
  tira(/\b(19|20)?(\d0)s\b/, (k) => { const a = +k[2], y = k[1] ? +(k[1] + k[2]) : a > 20 ? 1900 + a : 2000 + a; o.ano = [y, y + 9]; });
  tira(/\b(?:de|from) ((?:19|20)\d\d)\b/, (k) => (o.ano = [+k[1], +k[1]]));
  if (MAIS.test(s)) { o.mais = true; s = s.replace(MAIS, " "); } MAIS.lastIndex = 0;
  tira(/\b(favoritas?|curtidas?|favou?rites?|liked)\b/, () => (o.fav = true));
  tira(/\b(?:que |that )?(?:eu |i |ive )?(?:nunca|never) (?:ouvi|escutei|toquei|tocadas?|ouvidas?|tocaram|heard|played|listened to)\b/, () => (o.nunca = true));
  tira(/\b(?:em |in )?(?:dolby )?atmos\b/, () => (o.at = true));
  tira(/\b(animad|agitad|dancante|upbeat|energetic)\w*/, () => (o.clima = "alto")); tira(/\b(calm|tranquil|quiet|chill|lent|slow)\w*/, () => (o.clima = "baixo"));
  if (artistas().has(s.trim())) { o.art = s.trim(); return o; } // (um artista chamado "Os 3" ou "1975" vem antes do número)
  m = s.match(new RegExp(`(?:^| )(\\d{1,3}|${Object.keys(NUM).join("|")})(?= )`)); if (m) { o.n = Math.min(200, +m[1] || NUM[m[1]] || 0); s = s.replace(m[0], " "); }
  const R = artistas(), cru = s.replace(/\s+/g, " ").trim(), sem = cru.replace(/^((musicas?|songs?|sons|tracks?) )?((d[aeo]s?|by|from|of) )?/, ""); if (R.has(sem)) { o.art = sem; return o; }
  s = s.replace(/\s+/g, " "); for (let v = ""; v != s; ) { v = s; s = s.replace(RUIDO, " ").replace(/\s+/g, " "); } s = s.trim();
  for (const k of GS) if (s == k || ((" " + s + " ").includes(` ${k} `) && !R.has(s))) { o.gen = GEN[k]; s = (" " + s + " ").replace(` ${k} `, " ").trim(); break; }
  if (s) { o.art = artista(s); if (!o.art) o.resto = s; } return o;
}
const diz = (o) => !!(o.art || o.gen || o.fav || o.mais || o.nunca || o.ano || o.clima || o.at);
function le(t) {
  const p = String(t).split(/\s*(?:\+|,|;|\be mais\b(?= )|\band more\b(?= )|\be (?=algum|\d|uma?s? |dois |duas |tr[eê]s |quatro |cinco |seis |sete |oito |nove |dez )|\band (?=some|a few|\d|one |two |three |four |five |six |ten |my )|\be as )\s*/i).filter((x) => x && x.trim()), r = [];
  for (const x of p) {
    const a = x.split(/ (?:e|and) (.+)/i).filter((y) => y && y.trim()); if (a.length == 2 && !artistas().has(pedaco(x).art && n_(x).replace(/^\d+ (d[aeo]s? )?/, ""))) { const d = a.map(pedaco); if (d.every((y) => diz(y) && !y.resto)) { r.push(...d); continue; } }
    r.push(pedaco(x));
  }
  return r;
}
/** É um pedido, ou só a busca de um nome? */
function pede(t) { const r = le(t); if (!r.length) return false; const u = n_(t); if (artistas().has(u)) return false; const bons = r.filter((o) => diz(o) && !o.resto); return (r.length > 1 && bons.length > 1) || bons.some((o) => o.n || o.mais || o.fav || o.nunca || o.ano || o.dur || o.clima || (o.gen && !o.art && n_(o.txt) != u) || (o.gen && u in GEN)); }
const raiz = (x) => n_(String(x.t || x.tl).replace(/[([].*?[)\]]| - .*/g, "")) + "|" + n_(x.p);
function escolhe(ps, total = 25, sal = 0) {
  const livres = ps.filter((p) => !p.n).length, fixo = ps.reduce((a, p) => a + p.n, 0), cada = livres ? Math.max(3, Math.floor((total - fixo) / livres)) : 0, usados = new Set(), out = new Map(), rec = new Set(A.r.slice(0, 15));
  const ordem = ps.map((_, i) => i).sort((a, b) => !ps[a].art - !ps[b].art || !ps[a].gen - !ps[b].gen || a - b), R = artistas();
  for (const i of ordem) {
    const p = ps[i], c = []; if (!diz(p)) { out.set(i, []); continue; } const de = p.art ? R.get(p.art) || new Set() : null;
    for (const x of de || A.l) {
      if ((p.gen && x.g != p.gen) || (p.ano && !(x.y >= p.ano[0] && x.y <= p.ano[1])) || (p.dur && x.s > p.dur) || (p.at && !x.at)) continue; const v = A.q[x.id] || 0, f = A.g.has(x.id), e = energia(x);
      if ((p.nunca && v) || (p.fav && !f) || (p.mais && !v && !p.art) || (p.clima == "alto" && e < 0.55) || (p.clima == "baixo" && e > 0.42)) continue;
      let h = sal * 7919 + 17; for (const k of x.id) h = (h * 31 + k.charCodeAt(0)) >>> 0; c.push([v * (p.mais ? 3 : 0.6) + (f ? 2 : 0) - (rec.has(x.id) && !p.mais ? 1.5 : 0) + (h % 1000) / 1000 * (p.mais ? 1 : 1 + sal * 1.5), x]);
    }
    c.sort((a, b) => b[0] - a[0]); const r = [], pa = {}; for (const [, x] of c) { const k = raiz(x), a = n_(x.p); if (usados.has(k) || (!p.art && (pa[a] || 0) >= 2)) continue; usados.add(k); pa[a] = (pa[a] || 0) + 1; r.push(x); if (r.length == (p.n || cada)) break; } out.set(i, r);
  }
  // mistura os pedidos por igual, sem o mesmo artista em seguida quando dá
  const z = [...out].flatMap(([i, r]) => r.map((x, k) => [(k + 0.5) / r.length, i, x])).sort((a, b) => a[0] - b[0] || a[1] - b[1]).map((y) => y[2]), l = []; while (z.length) { const u = l.at(-1)?.p, k = Math.max(0, z.findIndex((x) => x.p != u)); l.push(...z.splice(k, 1)); }
  return { l, ps: ps.map((p, i) => ({ ...p, tem: (out.get(i) || []).length })) };
}
const NOME = (k) => A.gs[k] || k;
/** O nome curto de um pedido, pro botãozinho dele. */
function rotulo(p) { const en = LINGUA_EN; let a = p.art ? [...artistas().get(p.art)].flatMap((x) => x.ps).find((n) => n_(n) == p.art) || p.art : p.gen ? NOME(p.gen) : p.nunca ? (en ? "never played" : "nunca ouvidas") : p.fav ? (en ? "favorites" : "favoritas") : p.mais ? (en ? "most played" : "mais ouvidas") : p.at ? "Dolby Atmos" : p.ano ? "" : p.clima ? "" : p.resto || p.txt; if (p.ano) a = (a + " " + (p.ano[0] == p.ano[1] ? p.ano[0] : (en ? `${p.ano[0]}s` : `anos ${p.ano[0]}`))).trim(); if (p.clima) a = (a + " " + (p.clima == "alto" ? (en ? "upbeat" : "animadas") : en ? "calm" : "calmas")).trim(); return p.tem ? `${p.tem} ${a}` : a; }

return { le, pede, escolhe, rotulo };
})();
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
})();
