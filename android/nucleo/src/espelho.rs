//! Os audiobooks iguais em todos os aparelhos da pessoa: o lugar onde parou e o que já foi gravado, pelo servidor dela.
use crate::{audiolivro::{chegou, est, id_bom, pasta, Gr, Marca, Meta, Texto}, miolo::{app, diz}};
use serde_json::{json, Value};
use std::{collections::{BTreeMap, BTreeSet, HashMap}, sync::{atomic::{AtomicBool, Ordering::*}, Condvar, LazyLock, Mutex}, time::{Duration, Instant}};
/// O que o servidor tem de um livro.
#[derive(Default, Clone)] struct La { pos: u64, mm: u64, quando: u64, capa: bool, gr: BTreeMap<usize, Gr>, ce: BTreeSet<usize> }
#[derive(Default)] struct Tem { casa: String, marca: String, l: HashMap<String, La>, visto: Option<Instant>, falhas: HashMap<(String, usize), u32>, chama: bool, nega: Option<Instant> }
static T: LazyLock<Mutex<Tem>> = LazyLock::new(Default::default); static ACORDA: Condvar = Condvar::new(); static UM: Mutex<()> = Mutex::new(()); static VIVO: AtomicBool = AtomicBool::new(false);
fn tem() -> std::sync::MutexGuard<'static, Tem> { T.lock().unwrap_or_else(|e| e.into_inner()) }
/// O servidor já tem alguma parte desse livro gravada.
pub fn gravado(id: &str) -> bool { tem().l.get(id).is_some_and(|l| !l.gr.is_empty()) }
/// Alguma coisa mudou aqui: conta logo, sem esperar a próxima volta.
pub fn conta() { if VIVO.load(Relaxed) { tem().chama = true; ACORDA.notify_all() } }
pub fn comeca() { if VIVO.swap(true, SeqCst) { return } std::thread::spawn(|| { crate::mescla::calma(); loop { let muito = std::panic::catch_unwind(volta).unwrap_or(false); let t = tem(); if t.chama || muito { drop(t); tem().chama = false; std::thread::sleep(Duration::from_millis(200)); continue } let mut t = ACORDA.wait_timeout_while(t, Duration::from_secs(20), |t| !t.chama).unwrap_or_else(|e| e.into_inner()).0; t.chama = false } }); }
fn casa() -> Option<String> { let c = app().casa(); let mut t = tem(); if t.casa != c { *t = Tem { casa: c.clone(), ..Default::default() } } if c.is_empty() || t.nega.is_some_and(|n| n.elapsed() < Duration::from_secs(600)) { None } else { Some(c) } }
fn pede(casa: &str, r: &str, corpo: Option<Value>) -> Result<Value, String> { crate::rede::pede(&app().ag, casa, &format!("/api/musica/livros/estante{r}"), corpo.map(|c| c.to_string())).and_then(|t| serde_json::from_str(&t).map_err(|_| "Resposta estranha.".into())) }
fn arquivo(casa: &str, id: &str, n: &str) -> Option<Vec<u8>> { let r = app().ag.get(format!("{casa}/api/musica/livros/estante/arquivo?id={id}&n={n}")).call().ok()?; if r.status().as_u16() != 200 { return None } r.into_body().into_with_config().limit(64 << 20).read_to_vec().ok() }
fn poe(casa: &str, id: &str, n: &str, g: &str, b: &[u8]) -> bool {
    if !casa.starts_with("http://127.0.0.1:") && std::env::var_os("OV_SO_LE").is_some() { return false } let g: String = g.bytes().map(|b| if b.is_ascii_alphanumeric() || b"-_.".contains(&b) { (b as char).to_string() } else { format!("%{b:02X}") }).collect();
    app().ag.post(format!("{casa}/api/musica/livros/estante/arquivo?id={id}&n={n}&g={g}")).header("X-Correio", "1").header("Content-Type", "application/octet-stream").send(b).is_ok_and(|r| r.status().as_u16() == 200)
}
fn escreve(id: &str, n: &str, b: &[u8]) -> bool { let p = pasta(id).join(n); let t = p.with_extension("vem"); std::fs::write(&t, b).is_ok() && std::fs::rename(t, p).is_ok() }
fn la_de(d: &Value) -> La { let g = |k: &str| d[k].as_u64().unwrap_or(0); La { pos: g("pos"), mm: g("mm"), quando: g("quando"), capa: d["capa"] == true, gr: d["gr"].as_object().into_iter().flatten().filter_map(|(k, v)| Some((k.parse().ok()?, serde_json::from_value(v.clone()).ok()?))).collect(), ce: d["ce"].as_array().into_iter().flatten().filter_map(|x| x.as_u64().map(|x| x as usize)).collect() } }
/// O que é da conversa entre os aparelhos: tudo menos o que só vale neste.
pub fn conto(m: &Meta) -> Value { let mut v = serde_json::to_value(m).unwrap_or_default(); if let Some(o) = v.as_object_mut() { o.remove("gr"); o.remove("fonte"); o.insert("pos".into(), json!(m.lu())); } v }
/// Junta o que veio com o que tem aqui: o lugar mais novo ganha, e o gosto mais novo também, cada um por si. Devolve se o lugar mudou.
pub fn junta(m: &mut Meta, d: &Value) -> bool {
    let n = |k: &str| d[k].as_u64().unwrap_or(0); let t = |k: &str| d[k].as_str().map(String::from);
    if n("mm") > m.mm { m.mm = n("mm"); if let Ok(l) = serde_json::from_value::<Vec<Marca>>(d["marcas"].clone()) { m.marcas = l } if let Some(x) = t("narra").filter(|x| !x.is_empty()) { m.narra = x } if let Some(x) = t("fala").filter(|x| !x.is_empty()) { m.fala = x } m.modelo = (n("modelo") as usize).min(2); if let Some(x) = d["mulher"].as_bool() { m.mulher = x } if let Some(x) = d["tom"].as_f64() { m.tom = (x as usize).min(crate::audiolivro::JEITOS.len() - 1) as u8 } }
    if n("pos") <= m.lu() { return false } m.pos = n("pos"); m.quando = m.quando.max(m.pos); m.fr = (n("fr") as usize).min(m.nfr.saturating_sub(1)); m.seg = d["seg"].as_f64().unwrap_or(0.0).max(0.0); m.ouvidas = n("ouvidas") as usize; if let Some(x) = t("trecho") { m.trecho = x } true
}
/// Pergunta o que mudou e acerta a estante daqui. `false` se o servidor não respondeu.
fn olha(casa: &str) -> bool {
    let _u = UM.lock().unwrap_or_else(|e| e.into_inner()); let marca = tem().marca.clone(); let v = match pede(casa, &format!("?marca={marca}"), None) { Ok(v) if v["marca"].is_string() => v, Ok(_) => { tem().nega = Some(Instant::now()); return false } Err(_) => return false }; tem().visto = Some(Instant::now()); if v["igual"] == true { return true }
    let mut muda = false; for (id, q) in v["fora"].as_object().into_iter().flatten() { let sai = { let e = est(); e.meta(id).is_some_and(|m| m.lu().max(m.mm).max(m.quando) <= q.as_u64().unwrap_or(0)) }; if sai { crate::audiolivro::tira(id); muda = true } }
    let fora = pendentes(); let mut inteiro = true; let mut novo = HashMap::new();
    for d in v["l"].as_array().into_iter().flatten() { let Some(id) = d["id"].as_str().filter(|i| id_bom(i)) else { continue }; if fora.iter().any(|f| f == id) { continue } novo.insert(id.to_string(), la_de(d));
        let aqui = est().meta(id).is_some(); if !aqui { if traz_livro(casa, id, d) { muda = true } else { inteiro = false } continue }
        let mut e = est(); let toca = e.id == id && e.quer; let mut foi = false; e.mexe(id, |m| { let (a, b) = (m.mm, m.lu()); if toca { let mut c = m.clone(); junta(&mut c, d); m.mm = c.mm; m.marcas = c.marcas; m.narra = c.narra; m.fala = c.fala; m.modelo = c.modelo; m.tom = c.tom; m.mulher = c.mulher } else { foi = junta(m, d) } muda |= m.mm != a || m.lu() != b }); if foi { e.mudou_longe(id) } }
    { let mut t = tem(); t.l = novo; t.marca = if inteiro { v["marca"].as_str().unwrap_or("").into() } else { String::new() } } if muda { est().l.sort_by_key(|m| std::cmp::Reverse(m.quando)); diz("lv", json!("toca")) } true
}
/// Antes de pôr um livro novo: olha se outro aparelho já pôs o mesmo.
pub fn confere() { if let Some(c) = VIVO.load(Relaxed).then(casa).flatten() { olha(&c); } }
/// Um livro que só existia nos outros aparelhos.
fn traz_livro(casa: &str, id: &str, d: &Value) -> bool {
    let Some(b) = arquivo(casa, id, "texto") else { return false }; let Ok(x) = serde_json::from_slice::<Texto>(&b) else { return true }; if x.fr.is_empty() || x.tr.is_empty() { return true }
    let mut c = d.clone(); if let Some(o) = c.as_object_mut() { for k in ["gr", "ce", "texto"] { o.remove(k); } } let Ok(mut m) = serde_json::from_value::<Meta>(c) else { return true }; m.nfr = x.fr.len(); m.ntr = x.tr.len(); m.vel = if crate::audiolivro::VELS.contains(&m.vel) { m.vel } else { 100 }; m.fr = m.fr.min(m.nfr - 1); m.gr.clear();
    if std::fs::create_dir_all(pasta(id)).is_err() || !escreve(id, "texto.json", &b) { return false } m.capa = arquivo(casa, id, "capa").is_some_and(|b| crate::audiolivro::guarda_capa(id, &b)); crate::audiolivro::guarda(&m); let mut e = est(); if e.meta(id).is_none() { e.l.push(m) } true
}
fn pendentes() -> Vec<String> { serde_json::from_value(crate::miolo::ler("livros_fora.json")).unwrap_or_default() }
/// A pessoa tirou da estante aqui: sai dos outros aparelhos também.
pub fn saiu(id: &str) { let mut l = pendentes(); l.push(id.into()); crate::miolo::grava("livros_fora.json", json!(l).to_string().as_bytes()); tem().l.remove(id); conta() }
/// Uma volta: ouve, conta, sobe e baixa. `true` se ainda tem som pra levar ou trazer.
fn volta() -> bool {
    let Some(casa) = casa() else { return false };
    let l = pendentes(); if !l.is_empty() { let fica: Vec<_> = l.iter().filter(|id| pede(&casa, "/apaga", Some(json!({ "id": id }))).is_err()).cloned().collect(); if fica != l { let agora: Vec<_> = pendentes().into_iter().filter(|x| fica.contains(x) || !l.contains(x)).collect(); crate::miolo::grava("livros_fora.json", json!(agora).to_string().as_bytes()) } }
    if !olha(&casa) { return false } for id in crate::audiolivro::sobras() { crate::audiolivro::apaga(&id) }
    for m in est().l.clone() { let la = tem().l.get(&m.id).cloned(); if la.as_ref().is_some_and(|l| l.pos >= m.lu() && l.mm >= m.mm && l.quando >= m.quando && (l.capa || !m.capa)) { continue }
        let Ok(r) = pede(&casa, "", Some(conto(&m))) else { return false }; if r["fora"].is_u64() { crate::audiolivro::tira(&m.id); diz("lv", json!("toca")); continue }
        for n in r["falta"].as_array().into_iter().flatten().filter_map(|n| n.as_str()) { let p = match n { "texto" => pasta(&m.id).join("texto.json"), "capa" if m.capa => crate::dados().join("capas").join(format!("{}_720.jpg", m.id)), _ => continue }; if let Ok(b) = std::fs::read(p) { if !poe(&casa, &m.id, n, "", &b) { return false } } }
        let mut t = tem(); let l = t.l.entry(m.id.clone()).or_default(); l.pos = l.pos.max(m.lu()); l.mm = l.mm.max(m.mm); l.quando = l.quando.max(m.quando); l.capa |= m.capa }
    // o som vai e vem um de cada vez, com o lugar conferido entre um e outro
    let ini = Instant::now(); loop { let Some((id, n, sobe)) = proximo() else { return false }; if !(if sobe { leva(&casa, &id, n) } else { traz(&casa, &id, n) }) { *tem().falhas.entry((id, n)).or_default() += 1; return false } if ini.elapsed().as_secs() >= 10 || tem().chama { return true } }
}
/// Primeiro sobe o que custou pedido. Depois desce, do ponto onde a pessoa está em diante.
fn proximo() -> Option<(String, usize, bool)> {
    let mut e = est(); let l: Vec<Meta> = e.l.iter().filter(|m| !m.pronto()).cloned().collect(); let t = tem(); let ruim = |id: &str, n: usize| t.falhas.get(&(id.to_string(), n)).is_some_and(|f| *f > 3);
    for m in &l { if let Some(n) = t.l.get(&m.id).and_then(|a| m.gr.keys().find(|n| !a.gr.contains_key(n) && !ruim(&m.id, **n))) { return Some((m.id.clone(), *n, true)) } }
    for m in &l { if pasta(&m.id).join("solto").exists() { continue } let Some(a) = t.l.get(&m.id) else { continue }; if a.gr.keys().all(|n| m.gr.contains_key(n)) { continue } let de = if e.id == m.id { e.tr } else { e.texto(&m.id).map_or(0, |x| x.trecho(m.fr)) }; if let Some(n) = a.gr.keys().find(|n| **n >= de && **n < m.ntr && !m.gr.contains_key(n) && !e.gravando_esse(&m.id, **n) && !ruim(&m.id, **n)) { return Some((m.id.clone(), *n, false)) } } None
}
fn leva(casa: &str, id: &str, n: usize) -> bool {
    let Some(g) = est().meta(id).and_then(|m| m.gr.get(&n).cloned()) else { return true }; let Ok(b) = std::fs::read(pasta(id).join(format!("{n}.flac"))) else { return false }; if !poe(casa, id, &n.to_string(), &json!({ "dur": g.dur, "m": g.m, "ini": g.ini.iter().map(|x| (x * 1000.0).round() / 1000.0).collect::<Vec<_>>() }).to_string(), &b) { return false }
    let cena = !tem().l.get(id).is_some_and(|l| l.ce.contains(&n)) && std::fs::read(pasta(id).join(format!("{n}.cena.json"))).is_ok_and(|b| poe(casa, id, &format!("{n}.cena"), "", &b)); if let Some(l) = tem().l.get_mut(id) { l.gr.insert(n, g); if cena { l.ce.insert(n); } } true
}
fn traz(casa: &str, id: &str, n: usize) -> bool {
    let Some((g, ce)) = tem().l.get(id).and_then(|l| Some((l.gr.get(&n)?.clone(), l.ce.contains(&n)))) else { return false }; if ce { cena(id, n); } let Some(b) = arquivo(casa, id, &n.to_string()).filter(|b| b.starts_with(b"fLaC")) else { return false };
    if est().meta(id).is_none_or(|m| m.gr.contains_key(&n)) { return true } if !escreve(id, &format!("{n}.flac"), &b) { return false } est().mexe(id, |m| { m.gr.insert(n, g); }); chegou(id, n); true
}
/// Antes de gastar um pedido: se outro aparelho já gravou, traz de lá. `None` quando ninguém gravou, `Some(false)` quando gravou e não veio agora.
pub fn busca(id: &str, n: usize) -> Option<bool> {
    if !VIVO.load(Relaxed) { return None } let casa = casa()?; if tem().visto.is_none_or(|v| v.elapsed() > Duration::from_secs(8)) { olha(&casa); } if !tem().l.get(id)?.gr.contains_key(&n) { return None }
    if traz(&casa, id, n) { tem().falhas.remove(&(id.to_string(), n)); return Some(true) } let mut t = tem(); let f = t.falhas.entry((id.to_string(), n)).or_default(); *f += 1; if *f > 2 { None } else { Some(false) }
}
/// O que acontece no trecho, se outro aparelho já perguntou.
pub fn cena(id: &str, n: usize) -> bool { let f = format!("{n}.cena.json"); if pasta(id).join(&f).is_file() { return true } if !tem().l.get(id).is_some_and(|l| l.ce.contains(&n)) { return false } let Some(casa) = casa() else { return false }; arquivo(&casa, id, &format!("{n}.cena")).is_some_and(|b| serde_json::from_slice::<crate::lugar::Folha>(&b).is_ok() && escreve(id, &f, &b)) }
