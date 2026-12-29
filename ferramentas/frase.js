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
export function le(t) {
  const p = String(t).split(/\s*(?:\+|,|;|\be mais\b(?= )|\band more\b(?= )|\be (?=algum|\d|uma?s? |dois |duas |tr[eê]s |quatro |cinco |seis |sete |oito |nove |dez )|\band (?=some|a few|\d|one |two |three |four |five |six |ten |my )|\be as )\s*/i).filter((x) => x && x.trim()), r = [];
  for (const x of p) {
    const a = x.split(/ (?:e|and) (.+)/i).filter((y) => y && y.trim()); if (a.length == 2 && !artistas().has(pedaco(x).art && n_(x).replace(/^\d+ (d[aeo]s? )?/, ""))) { const d = a.map(pedaco); if (d.every((y) => diz(y) && !y.resto)) { r.push(...d); continue; } }
    r.push(pedaco(x));
  }
  return r;
}
/** É um pedido, ou só a busca de um nome? */
export function pede(t) { const r = le(t); if (!r.length) return false; const u = n_(t); if (artistas().has(u)) return false; const bons = r.filter((o) => diz(o) && !o.resto); return (r.length > 1 && bons.length > 1) || bons.some((o) => o.n || o.mais || o.fav || o.nunca || o.ano || o.dur || o.clima || (o.gen && !o.art && n_(o.txt) != u) || (o.gen && u in GEN)); }
const raiz = (x) => n_(String(x.t || x.tl).replace(/[([].*?[)\]]| - .*/g, "")) + "|" + n_(x.p);
export function escolhe(ps, total = 25, sal = 0) {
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
export function rotulo(p) { const en = LINGUA_EN; let a = p.art ? [...artistas().get(p.art)].flatMap((x) => x.ps).find((n) => n_(n) == p.art) || p.art : p.gen ? NOME(p.gen) : p.nunca ? (en ? "never played" : "nunca ouvidas") : p.fav ? (en ? "favorites" : "favoritas") : p.mais ? (en ? "most played" : "mais ouvidas") : p.at ? "Dolby Atmos" : p.ano ? "" : p.clima ? "" : p.resto || p.txt; if (p.ano) a = (a + " " + (p.ano[0] == p.ano[1] ? p.ano[0] : (en ? `${p.ano[0]}s` : `anos ${p.ano[0]}`))).trim(); if (p.clima) a = (a + " " + (p.clima == "alto" ? (en ? "upbeat" : "animadas") : en ? "calm" : "calmas")).trim(); return p.tem ? `${p.tem} ${a}` : a; }
