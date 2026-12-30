//! A ponte entre o app do celular e os amigos: a mesma conversa que o app do PC fala.
mod amigos; mod baixa; mod servido;
pub mod atualiza;
use amigos::{aqui, capa_de, musicas, rota, traduz, Casa, Dada, Meu, Mus, Rede}; use baixa::Baixa; use serde_json::{json, Value};
use std::{collections::HashMap, ffi::{c_char, CStr, CString}, path::PathBuf, sync::{Arc, Mutex, OnceLock, atomic::{AtomicU64, Ordering::SeqCst}}, time::Duration};
/// Um código que veio de fora só passa se for hexadecimal e curto.
pub fn limpo(x: &str) -> bool { !x.is_empty() && x.len() <= 12 && x.bytes().all(|b| b.is_ascii_hexdigit()) }
type Diz = extern "C" fn(*const c_char); type Pede = extern "C" fn(u64, i32, *const c_char, *const c_char);
static REDE: Mutex<Option<Arc<Rede>>> = Mutex::new(None); static VOLTA: OnceLock<(Diz, Pede)> = OnceLock::new();
/// Com quem este aparelho ouve junto, como convidado.
pub static JUNTO: Mutex<Option<String>> = Mutex::new(None);
pub(crate) fn rede() -> Option<Arc<Rede>> { REDE.lock().unwrap().clone() }

/// A biblioteca daqui, e o que já veio dos amigos.
#[derive(Default)] struct Tem { l: Arc<Vec<Mus>>, id: HashMap<String, usize>, nome: HashMap<String, Vec<usize>>, fora: HashMap<String, Mus> }
static TEM: Mutex<Option<Tem>> = Mutex::new(None);
fn tem<T>(f: impl FnOnce(&mut Tem) -> T) -> T { f(TEM.lock().unwrap().get_or_insert_with(Default::default)) }
fn nu(a: &str, t: &str) -> String { let f = |x: &str| x.chars().filter(|c| c.is_alphanumeric()).flat_map(char::to_lowercase).collect::<String>(); format!("{}|{}", f(a), f(t)) }
/// Uma música que chegou de um amigo: se ela também está aqui, vale a daqui.
fn acha(m: &Mus, eu: &str) -> Value {
    let i = tem(|x| { let d = if m.dono == eu { m.id.as_str() } else if m.de.0 == eu { m.de.1.as_str() } else { "" }; if let Some(&i) = x.id.get(d) { return Some(x.l[i].id.clone()) } if m.a.is_empty() { return None }
        let c = x.nome.get(&nu(&m.a, &m.t))?; let mut c: Vec<usize> = c.iter().copied().filter(|&i| (x.l[i].s - m.s).abs() < 1.0).collect(); c.sort_by_key(|&i| x.l[i].al != m.al); c.first().map(|&i| x.l[i].id.clone()) });
    match i { Some(id) => json!({"id": id, "meu": true, "t": m.t, "a": m.a}), None => { let k = traduz(m); tem(|x| x.fora.insert(k.id.clone(), m.clone())); json!({"id": k.id, "meu": false, "t": k.t, "a": k.a, "al": k.al, "c": k.c, "s": k.s, "g": k.g, "f": k.f, "gn": k.gn, "y": k.y, "d": k.d, "dono": m.dono}) } }
}
fn acha_l(l: &[Mus], eu: &str) -> Vec<Value> { l.iter().map(|m| acha(m, eu)).collect() }
/// O caminho de volta: do código que a tela usa pra música de verdade, com o dono.
fn de_volta(ids: &Value, eu: &str) -> Vec<Mus> { ids.as_array().into_iter().flatten().filter_map(|v| { let k = v.as_str()?; tem(|x| if let Some(&i) = x.id.get(k) { Some(Mus { dono: eu.into(), ..x.l[i].clone() }) } else { x.fora.get(k).cloned() }) }).collect() }
/// A fila daqui, do jeito que quem ouve junto espera: tudo sai deste aparelho.
fn da_fila(ids: &Value) -> Vec<Mus> { ids.as_array().into_iter().flatten().filter_map(|v| { let k = v.as_str()?; tem(|x| if let Some(&i) = x.id.get(k) { Some(x.l[i].clone()) } else { x.fora.get(k).map(|m| Mus { id: k.into(), dono: String::new(), c: if m.c.is_empty() { String::new() } else { aqui(&m.dono, &m.c) }, de: (m.dono.clone(), m.id.clone()), ..m.clone() }) }) }).collect() }

/* ---------- quem ouve junto segue a fila do outro ---------- */
#[derive(Default)] struct Segue { fila: Vec<Mus>, fv: u64, k: u64 }
static SEGUE: Mutex<Segue> = Mutex::new(Segue { fila: vec![], fv: 0, k: 0 });
fn segue(v: &Value, eu: &str, comeca: bool) -> Option<Value> {
    let mut g = SEGUE.lock().unwrap(); if comeca { *g = Segue::default() } let (fv, k) = (v["fv"].as_u64().unwrap_or(0), v["k"].as_u64().unwrap_or(0)); let nova = v["fila"].is_array() && fv >= g.fv; if k < g.k && !nova { return None }
    let mut o = json!({}); if nova { g.fila = musicas(&v["fila"]); g.fv = fv; o["l"] = json!(acha_l(&g.fila, eu)) }
    if k >= g.k { g.k = k; let id = v["id"].as_str().unwrap_or(""); let i = v["i"].as_u64().unwrap_or(0) as usize; let e = |j: usize| g.fila.get(j).is_some_and(|m| m.id == id || aqui(&m.dono, &m.id) == id); let i = if e(i) { i } else { (0..g.fila.len()).filter(|&j| e(j)).min_by_key(|j| j.abs_diff(i)).unwrap_or(i) }; o["i"] = json!(i); o["s"] = json!(v["s"].as_f64().filter(|x| x.is_finite()).unwrap_or(0.0)); o["toca"] = json!(v["toca"] == json!(true)) }
    Some(o)
}

/* ---------- o que os amigos pedem daqui ---------- */
struct Daqui { pasta: PathBuf, eu: OnceLock<String> }
static PEDIDOS: Mutex<Option<HashMap<u64, Arc<Baixa>>>> = Mutex::new(None); static CONTA: AtomicU64 = AtomicU64::new(1); static SAINDO: Mutex<Vec<(String, Arc<Baixa>)>> = Mutex::new(Vec::new());
fn pede(tipo: i32, id: &str, l: &str) -> Option<Arc<Baixa>> { let (_, f) = VOLTA.get()?; let n = CONTA.fetch_add(1, SeqCst); let b = Arc::new(Baixa::default()); PEDIDOS.lock().unwrap().get_or_insert_with(Default::default).insert(n, b.clone()); let (i, l) = (CString::new(id).ok()?, CString::new(l).ok()?); f(n, tipo, i.as_ptr(), l.as_ptr()); Some(b) }
fn diz(k: &str, v: Value) { if let (Some((f, _)), Ok(c)) = (VOLTA.get(), CString::new(json!({"k": k, "v": v}).to_string())) { f(c.as_ptr()) } }
/// O que a pessoa mais ouve, contado pela tela.
static GOSTO: Mutex<Value> = Mutex::new(Value::Null);
impl Casa for Daqui {
    fn gosto(&self) -> Value { GOSTO.lock().unwrap().clone() }
    fn estante(&self) -> Arc<Vec<Mus>> { tem(|x| x.l.clone()) }
    fn som(&self, m: &Mus) -> Option<Arc<Baixa>> {
        if tem(|x| !x.id.contains_key(&m.id)) { rota(&m.id)?; return Some(servido::som(&m.id)) }
        let mut g = SAINDO.lock().unwrap(); g.retain(|x| !x.1.ruim()); if let Some(i) = g.iter().position(|x| x.0 == m.id) { let x = g.remove(i); let b = x.1.clone(); g.push(x); return Some(b) } let b = pede(0, &m.id, "")?; g.push((m.id.clone(), b.clone())); if g.len() > 3 { g.remove(0); } Some(b)
    }
    fn capa(&self, c: &str, l: &str) -> Option<Vec<u8>> { if rota(c).is_some() { return servido::capa(c, l).map(|b| b.to_vec()) } pede(1, c, l)?.inteira(Duration::from_secs(14)).filter(|b| !b.is_empty()) }
    fn guarda(&self, m: &Meu) { diz("guarda", json!(m)) }
    fn diz(&self, k: &str, v: Value) {
        let eu = self.eu.get().cloned().or_else(|| rede().map(|r| r.eu().to_string())).unwrap_or_default();
        match k {
            "jam" => { if JUNTO.lock().unwrap().as_deref() == v["de"].as_str() && let Some(o) = segue(&v, &eu, false) { diz("jam", o) } }
            "jam_fim" => { let meu = { let mut j = JUNTO.lock().unwrap(); if j.as_deref() == v.as_str() { *j = None; true } else { false } }; if meu { diz(k, v) } }
            "jam_poe" => { let l = musicas(&v["l"]); diz(k, json!({"id": v["id"], "ja": v["ja"], "l": acha_l(&l, &eu)})) }
            _ => diz(k, v),
        }
    }
    fn faz(&self, o: &str, v: &Value) { diz("faz", json!({"c": o, "v": v})) }
    fn pasta(&self) -> PathBuf { self.pasta.clone() }
}

/* ---------- os pedidos da tela ---------- */
fn dada(d: &Dada, eu: &str, r: &Rede, ganhei: bool) -> Value { let l = if ganhei { acha_l(&d.l, eu) } else { d.l.iter().map(|m| acha(&Mus { dono: eu.into(), ..m.clone() }, eu)).collect() }; json!({"id": d.id, "n": d.n, "msg": d.msg, "quem": d.quem, "pode": d.pode, "nova": d.nova, "pede": d.pede, "chegou": d.chegou, "em": d.em, "l": l, "tem": if ganhei { d.l.iter().filter(|m| r.no_disco(&d.id, m)).count() } else { 0 }}) }
/// A última coisa que um amigo ouviu, do jeito que a tela entende.
fn ult(a: &amigos::Amigo, eu: &str) -> Value { let v = &a.ult; let t = |k: &str| v[k].as_str().unwrap_or("").to_string(); if t("t").is_empty() { return Value::Null } acha(&Mus { id: t("id"), dono: a.id.clone(), t: t("t"), a: t("a"), c: t("c"), s: v["d"].as_f64().unwrap_or(0.0), ..Default::default() }, eu) }
/// O que ele mais ouve: discos, músicas e artistas.
fn gosta(v: &Value, dono: &str, eu: &str) -> Value { if !v.is_object() { return Value::Null } let l = |k: &str| acha_l(&amigos::musicas_de(&json!({"l": v[k]})).into_iter().take(40).map(|m| Mus { dono: dono.into(), ..m }).collect::<Vec<_>>(), eu); json!({"al": l("al"), "mu": l("mu"), "ar": v["ar"]}) }
fn estado(r: &Rede) -> Value {
    let m = r.m.lock().unwrap().clone(); let eu = r.eu(); let com = r.jam.lock().unwrap().com.clone();
    let am: Vec<Value> = m.amigos.iter().map(|a| { let mut g = a.agora.clone(); if g.is_object() { let c = capa_de(&a.id, g["c"].as_str().unwrap_or("")); g["c"] = json!(c); if g["toca"] == json!(true) && let (Some(s), Some(e)) = (g["s"].as_f64(), a.em) { g["s"] = json!(s + e.elapsed().as_secs_f64()) } } json!({"id": a.id, "nome": if a.ap.is_empty() { a.nome.clone() } else { format!("{} · {}", a.nome, a.ap) }, "falta": a.falta, "visto": a.visto, "vivo": r.vivo(&a.id), "agora": g, "junto": a.pode.is_none_or(|p| p.0), "estante": a.pode.is_none_or(|p| p.1), "nega": a.nega, "cara": a.cara, "ult": ult(a, eu), "ult_em": a.ult_em, "gosta": gosta(&a.gosta, &a.id, eu)}) }).collect();
    let li: Vec<Value> = m.listas.iter().map(|l| { let q = acha_l(&l.l.iter().map(|i| i.m.clone()).collect::<Vec<_>>(), eu); let gente: Vec<Value> = l.dentro().iter().map(|g| json!({"id": g.id, "nome": g.nome})).collect();
        json!({"id": l.id, "n": l.n, "com": l.com, "foto": l.foto, "gente": gente, "vi": l.vi, "deixa": l.deixa.get(eu).is_some_and(|d| d.0), "temas": l.temas, "tema": l.tema_de_agora().map(|t| t.u.clone()),
            "dito": l.dito.iter().map(|d| json!({"u": d.u, "i": d.i, "quem": d.quem, "t": d.t, "em": d.em})).collect::<Vec<_>>(),
            "l": l.l.iter().zip(q).map(|(i, q)| { let v = l.votos(i); json!({"u": i.u, "quem": if i.qi.is_empty() { &i.quem } else { &i.qi }, "nome": i.quem, "em": i.em, "tm": i.tm, "votos": [v.0, v.1], "votei": l.voto.get(&i.u).and_then(|x| x.get(eu)).is_some_and(|x| x.0), "ouviu": l.ouviu.get(&i.u).map(|x| x.keys().cloned().collect::<Vec<_>>()).unwrap_or_default(), "m": q}) }).collect::<Vec<_>>()}) }).collect();
    let conversa: Vec<Value> = m.conversa.iter().map(|x| json!({"u": x.u, "com": x.com, "meu": x.meu, "t": x.t, "re": x.re, "em": x.em, "lida": x.lida, "foi": x.foi, "m": x.m.as_ref().map(|m| acha(&Mus { dono: if m.dono.is_empty() { if x.meu { eu.into() } else { x.com.clone() } } else { m.dono.clone() }, ..m.clone() }, eu))})).collect();
    json!({"conversa": conversa, "feed": m.feed, "fvi": m.fvi, "cara": m.cara, "eu": eu, "nome": m.nome, "mostra": m.mostra, "empresta": m.empresta, "estante": m.estante, "esconde": m.esconde, "junto": *JUNTO.lock().unwrap(), "com": com, "espera": m.espera.iter().map(|x| x.0.clone()).collect::<Vec<_>>(), "porta": servido::porta(), "segredo": servido::segredo(), "amigos": am, "listas": li, "dei": m.dei.iter().map(|d| dada(d, eu, r, false)).collect::<Vec<_>>(), "ganhei": m.ganhei.iter().map(|d| dada(d, eu, r, true)).collect::<Vec<_>>()})
}
fn larga(r: &Arc<Rede>) { if let Some(h) = JUNTO.lock().unwrap().take() { r.manda(&h, json!({"o": "jam_sai"})); r.jam.lock().unwrap().dei.retain(|x| x.0 != h) } }
fn faz(v: &Value) -> Result<Value, String> {
    let t = |k: &str| v[k].as_str().unwrap_or(""); let sim = |k: &str| v[k] == json!(true);
    if t("o") == "minha" { let l = musicas_todas(&v["l"]); tem(|x| { x.id = l.iter().enumerate().map(|(i, m)| (m.id.clone(), i)).collect(); x.nome.clear(); for (i, m) in l.iter().enumerate() { x.nome.entry(nu(&m.a, &m.t)).or_default().push(i) } x.l = Arc::new(l) }); return Ok(json!({})) }
    // a versão nova do app: o que veio do servidor já está no disco, o que vem de um amigo é buscado aqui
    let sai = |b: &[u8]| -> Result<Value, String> { let (v, z) = atualiza::abre(b)?; std::fs::write(t("pra"), z).map_err(|_| "Não coube no aparelho.")?; Ok(json!({"v": v})) };
    if t("o") == "app_confere" { return sai(&std::fs::read(t("de")).map_err(|_| "Não consegui ler o pacote.")?) }
    let r = rede().ok_or("Os amigos estão desligados.")?; let eu = r.eu().to_string();
    match t("o") {
        "estado" => return Ok(estado(&r)),
        "nome" => { r.muda(|m| m.nome = t("v").chars().take(24).collect()); }
        "mostra" => { r.muda(|m| m.mostra = sim("v")); if !sim("v") { r.mostra(Value::Null) } }
        "empresta" => { r.muda(|m| m.empresta = sim("v")); r.conta_pode(); if !sim("v") { let c = std::mem::take(&mut r.jam.lock().unwrap().com); for x in c { r.manda(&x, json!({"o": "jam_fim"})) } } }
        "estante_liga" => { r.muda(|m| m.estante = sim("v")); r.conta_pode() }
        "esconde" => { r.muda(|m| if sim("v") { m.esconde.insert(t("id").into()); } else { m.esconde.remove(t("id")); }); }
        "convite" => return Ok(json!({"v": r.convite()})),
        "aceita" => return r.aceita(t("v")).map(|n| json!({"v": n})),
        "larga_espera" => r.larga_espera(t("id")),
        "traz" => return Ok(json!({"n": r.traz(&v["l"])})),
        "tira" => { if JUNTO.lock().unwrap().as_deref() == Some(t("id")) { larga(&r) } r.tira(t("id")) }
        "toca" => { r.toca(v["e"].clone(), v["fila"].is_array().then(|| da_fila(&v["fila"]))) }
        "entra" => { larga(&r); let e = r.entra(t("id"))?; *JUNTO.lock().unwrap() = Some(t("id").into()); return Ok(segue(&e, &eu, true).unwrap_or_default()) }
        "manda" => if let Some(h) = JUNTO.lock().unwrap().clone() { r.manda(&h, json!({"o": "jam_faz", "c": t("c"), "v": v["v"]})) },
        "poe_jam" => { let Some(h) = JUNTO.lock().unwrap().clone() else { return Ok(json!({"n": 0})) }; let l: Vec<Mus> = de_volta(&v["l"], &eu).into_iter().filter(|m| m.dono == eu || m.dono == h).take(100).collect(); { let mut j = r.jam.lock().unwrap(); for m in l.iter().filter(|m| m.dono == eu) { if !j.dei.iter().any(|x| x.0 == h && x.1.id == m.id) { j.dei.push((h.clone(), m.clone())) } } } let n = l.len(); if n > 0 { r.manda(&h, json!({"o": "jam_poe", "l": l, "ja": v["ja"]})) } return Ok(json!({"n": n})) }
        "sai" => larga(&r),
        "acaba" => { let c = std::mem::take(&mut r.jam.lock().unwrap().com); for x in c { r.manda(&x, json!({"o": "jam_fim"})) } }
        "nova_lista" => { let id = r.nova_lista(t("n"), t("com")); let l = de_volta(&v["l"], &eu); if !l.is_empty() { r.poe(&id, l) } return Ok(json!({"v": id})) }
        "poe" => return Ok(json!({"n": r.poe_no(t("id"), de_volta(&v["l"], &eu), "")})),
        "tira_de" => { r.tira_de(t("id"), t("u")); }
        "apaga_lista" => { r.muda(|m| m.listas.retain(|l| l.id != t("id"))); }
        "da" => { let l: Vec<Mus> = de_volta(&v["l"], &eu).into_iter().filter(|m| m.dono == eu).collect(); if l.is_empty() { return Err("Aqui só entram músicas suas.".into()) } r.da(t("id"), t("n"), t("msg"), l, sim("pode"), sim("pode")) }
        "recolhe" => r.recolhe(t("id")), "dispensa" => r.dispensa(t("id")), "responde" => r.responde(t("id"), sim("v")),
        "guarda_dada" => return r.guarda_dada(t("id")).map(|n| json!({"v": n})),
        "estante_de" => { let l = r.estante_de(t("id"))?; return Ok(json!({"l": acha_l(&l, &eu)})) }
        "pega" => { let l = de_volta(&v["l"], &eu).into_iter().filter(|m| m.dono == t("id")).collect(); r.pega(t("id"), l)? }
        "viu" => { r.muda(|m| for d in &mut m.ganhei { if d.id == t("id") { d.nova = false } }); }
        "acorda" => { servido::confere(); r.acorda() }
        // muito tempo fechado: a ligação antiga morreu com o app parado; nasce outra, com a mesma identidade
        "renasce" => { servido::confere(); let pasta = r.foto_em("x").parent().and_then(|p| p.parent()).map(|p| p.to_path_buf()).unwrap_or_default(); let m = r.larga(); let n = Rede::nova(m, Box::new(Daqui { pasta, eu: OnceLock::new() }), false); let e = n.as_ref().err().cloned(); *REDE.lock().unwrap() = n.ok(); if let Some(e) = e { return Err(e) } }
        "gosto" => { let g = json!({"al": v["al"], "mu": v["mu"], "ar": v["ar"], "mais": v["mais"]}); *GOSTO.lock().unwrap() = g; }
        "convite_de" => return Ok(json!({"v": r.convite_de(t("id"))})),
        "poe_no" => return Ok(json!({"n": r.poe_no(t("id"), de_volta(&v["l"], &eu), t("tm"))})),
        "comenta" => r.comenta(t("id"), t("u"), t("t")), "descomenta" => r.descomenta(t("id"), t("u")), "ouvi" => r.ouvi(t("id"), t("u")),
        "tema" => r.tema(t("id"), t("n")), "renomeia" => r.renomeia(t("id"), t("n")), "deixa" => r.deixa(t("id"), sim("v")),
        "foto" => { let b = if t("de").is_empty() { vec![] } else { std::fs::read(t("de")).map_err(|_| "Não consegui abrir essa foto.")? }; r.foto(t("id"), &b) }
        "cara" => { let b = if t("de").is_empty() { vec![] } else { std::fs::read(t("de")).map_err(|_| "Não consegui abrir essa foto.")? }; r.cara(&b) }
        "chama_pra" => r.chama_pra(t("id"), t("quem")), "sai_de" => r.sai_de(t("id")), "chama" => return Ok(json!({"n": r.chama(t("id"))})),
        "lista_viu" => r.viu(t("id")), "feed_viu" => { r.muda(|m| m.fvi = v["v"].as_i64().unwrap_or(m.fvi)); }
        "fala" => { let m = v["m"].as_str().and_then(|k| de_volta(&json!([k]), &eu).into_iter().next()); r.fala(t("id"), t("t"), m, t("re")) }
        "leu" => { r.leu(t("id")); }
        "app_pega" => { let u = std::cell::Cell::new(101); let b = r.pacote_de(t("id"), &|q| if u.replace(q) != q { diz("app_vem", json!({"q": q})) })?; return sai(&b) }
        "vazio" => servido::esvazia(),
        _ => return Err("Pedido estranho.".into()),
    }
    Ok(json!({}))
}
fn musicas_todas(v: &Value) -> Vec<Mus> { amigos::musicas_de(&json!({ "l": v })) }

/* ---------- a porta em C ---------- */
unsafe fn texto(p: *const c_char) -> String { if p.is_null() { return String::new() } unsafe { CStr::from_ptr(p) }.to_string_lossy().into_owned() }
fn seguro<T>(padrao: T, f: impl FnOnce() -> T) -> T { std::panic::catch_unwind(std::panic::AssertUnwindSafe(f)).unwrap_or(padrao) }
#[unsafe(no_mangle)] pub unsafe extern "C" fn ov_liga(meu: *const c_char, pasta: *const c_char, d: Diz, p: Pede) -> i32 {
    let (meu, pasta) = unsafe { (texto(meu), texto(pasta)) }; seguro(0, || { let _ = VOLTA.set((d, p)); if rede().is_some() { return 1 } servido::confere(); let _ = std::fs::create_dir_all(&pasta); let m: Meu = serde_json::from_str(&meu).unwrap_or_default();
        match Rede::nova(m, Box::new(Daqui { pasta: pasta.into(), eu: OnceLock::new() }), false) { Ok(r) => { *REDE.lock().unwrap() = Some(r); 1 } Err(e) => { diz("erro", json!(e)); 0 } } })
}
#[unsafe(no_mangle)] pub unsafe extern "C" fn ov_faz(j: *const c_char) -> *mut c_char {
    let j = unsafe { texto(j) }; let o = seguro(json!({"erro": "Algo deu errado."}), || match serde_json::from_str::<Value>(&j) { Ok(v) => faz(&v).unwrap_or_else(|e| json!({"erro": e})), Err(_) => json!({"erro": "Pedido estranho."}) }); CString::new(o.to_string()).unwrap_or_default().into_raw()
}
#[unsafe(no_mangle)] pub unsafe extern "C" fn ov_solta(p: *mut c_char) { if !p.is_null() { drop(unsafe { CString::from_raw(p) }) } }
#[unsafe(no_mangle)] pub unsafe extern "C" fn ov_dados(n: u64, b: *const u8, tam: usize, total: u64) -> i32 {
    let Some(x) = PEDIDOS.lock().unwrap().as_ref().and_then(|m| m.get(&n).cloned()) else { return 0 }; if x.ruim() { return 0 } x.comeca(total); if !b.is_null() && tam > 0 { x.chegou(unsafe { std::slice::from_raw_parts(b, tam) }) } 1
}
#[unsafe(no_mangle)] pub extern "C" fn ov_fim(n: u64, ok: i32) { if let Some(x) = PEDIDOS.lock().unwrap().as_mut().and_then(|m| m.remove(&n)) { if ok == 1 { x.acabou() } else { x.falha("Não consegui ler essa música.") } } }

#[cfg(test)] mod testes { use super::*; use std::io::{Read, Write};
    fn pega(p: &str, r: &str) -> (String, Vec<u8>) { let mut c = std::net::TcpStream::connect(("127.0.0.1", servido::porta())).unwrap(); c.write_all(format!("GET {p} HTTP/1.1\r\nHost: x\r\n{r}\r\n").as_bytes()).unwrap(); let mut b = vec![]; c.read_to_end(&mut b).unwrap(); let i = b.windows(4).position(|w| w == b"\r\n\r\n").unwrap(); (String::from_utf8_lossy(&b[..i]).into(), b[i + 4..].to_vec()) }
    #[test] fn local() {
        servido::confere(); let mut b: Vec<u8> = b"fLaC".to_vec(); b.extend((0..900_000usize).map(|i| (i * 7 + i / 251) as u8)); servido::finge("abcdef012345", b.clone()); let u = format!("/{}/s/abcdef012345", servido::segredo());
        let (h, d) = pega(&u, "Range: bytes=0-1\r\n"); assert!(h.starts_with("HTTP/1.1 206") && h.contains("audio/flac") && h.contains(&format!("bytes 0-1/{}", b.len())), "{h}"); assert_eq!(d, b[..2]);
        let (_, d) = pega(&u, "range: bytes=400000-\r\n"); assert_eq!(d, b[400_000..]); let (h, d) = pega(&u, ""); assert!(h.starts_with("HTTP/1.1 200")); assert_eq!(d, b); let (_, d) = pega(&u, "Range: bytes=-10\r\n"); assert_eq!(d, b[b.len() - 10..]);
        assert!(pega(&u, "Range: bytes=99999999-\r\n").0.contains("416")); assert!(pega("/outro/s/abcdef012345", "").0.contains("404")); assert!(pega(&format!("/{}/s/../../x", servido::segredo()), "").0.contains("404")); servido::confere(); assert_eq!(pega(&u, "").1.len(), b.len());
    }
    #[test] fn a_daqui_ganha() {
        faz(&json!({"o": "minha", "l": [{"id": "aa11", "t": "Uma Só", "a": "Alguém", "al": "Um", "s": 200.0}, {"id": "aa12", "t": "Uma só", "a": "Alguém", "al": "Outro", "s": 200.4}]})).unwrap();
        let m = |id: &str, al: &str, s: f64| Mus { id: id.into(), dono: "fulano".into(), t: "uma so".replace("so", "só"), a: "alguém".into(), al: al.into(), s, ..Default::default() };
        assert_eq!(acha(&m("bb01", "Outro", 200.0), "eu")["id"], "aa12"); let f = acha(&m("bb01", "Um", 260.0), "eu"); assert_eq!((f["meu"].clone(), f["id"].clone()), (json!(false), json!(aqui("fulano", "bb01")))); assert_eq!(acha(&Mus { dono: "eu".into(), id: "aa11".into(), ..Default::default() }, "eu")["id"], "aa11");
        let v = de_volta(&json!([f["id"], "aa11", "ffff"]), "eu"); assert_eq!(v.iter().map(|m| (m.dono.as_str(), m.id.as_str())).collect::<Vec<_>>(), [("fulano", "bb01"), ("eu", "aa11")]); let q = da_fila(&json!([f["id"]])); assert_eq!(q[0].de, ("fulano".into(), "bb01".into()));
        // seguir: fila nova, ordem trocada, recado velho
        let fila = json!([{"id": "cc01", "dono": "fulano", "t": "A", "a": "X", "s": 9.0}, {"id": "cc02", "dono": "fulano", "t": "B", "a": "X", "s": 9.0}]); let o = segue(&json!({"fv": 3, "k": 7, "fila": fila, "id": "cc02", "i": 0, "s": 4.0, "toca": true}), "eu", true).unwrap(); assert_eq!((o["i"].clone(), o["l"].as_array().unwrap().len()), (json!(1), 2)); assert!(segue(&json!({"fv": 3, "k": 6, "id": "cc01", "i": 0}), "eu", false).is_none()); assert_eq!(segue(&json!({"fv": 3, "k": 8, "id": "cc01", "i": 0, "toca": false}), "eu", false).unwrap()["i"], 0);
    }
    #[test] fn renasce_e_conversa() {
        extern "C" fn d(_: *const c_char) {} extern "C" fn p(n: u64, _: i32, _: *const c_char, _: *const c_char) { ov_fim(n, 0) }
        let dir = std::env::temp_dir().join(format!("ponte_{}", std::process::id())); let (m, q) = (CString::new("{}").unwrap(), CString::new(dir.to_string_lossy().to_string()).unwrap()); assert_eq!(unsafe { ov_liga(m.as_ptr(), q.as_ptr(), d, p) }, 1);
        let f = |v: Value| faz(&v).unwrap(); let eu = f(json!({"o": "estado"}))["eu"].clone(); let amigo = iroh::SecretKey::from_bytes(&[9u8; 32]).public().to_z32(); rede().unwrap().muda(|m| m.amigos.push(amigos::Amigo { id: amigo.clone(), nome: "Nina".into(), ult: json!({"id": "ab12", "t": "Uma", "a": "Alguém", "c": "cc", "d": 100.0}), ..Default::default() }));
        f(json!({"o": "fala", "id": amigo, "t": "oi", "re": ""})); let g = f(json!({"o": "nova_lista", "n": "Viagem", "com": amigo}))["v"].clone(); f(json!({"o": "tema", "id": g, "n": "Chuva"})); f(json!({"o": "deixa", "id": g, "v": true}));
        // a identidade, a conversa e o grupo passam pela ligação nova
        f(json!({"o": "renasce"})); let e = f(json!({"o": "estado"})); assert_eq!(e["eu"], eu); assert_eq!(e["conversa"][0]["t"], "oi"); assert_eq!(e["amigos"][0]["ult"]["t"], "Uma"); let l = &e["listas"][0]; assert_eq!((l["n"].clone(), l["gente"].as_array().unwrap().len(), l["deixa"].clone(), l["temas"][0]["n"].clone()), (json!("Viagem"), 2, json!(true), json!("Chuva")), "{l}"); assert_eq!(l["tema"], l["temas"][0]["u"]);
        let _ = std::fs::remove_dir_all(dir);
    }
}
