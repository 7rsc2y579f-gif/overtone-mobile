//! O tocador do celular visto daqui: os comandos vão pra ele, e ele conta onde está.
use serde::Serialize; use serde_json::json; use std::sync::{Arc, Mutex, OnceLock, atomic::{AtomicU64, Ordering::SeqCst}, mpsc::Receiver};
#[derive(Clone, Default, Serialize)] pub struct Faixa { pub id: String, pub t: String, pub a: String, pub s: f64, pub f: String }
#[derive(Clone, Default)] pub struct Estado { pub tocando: bool, pub faixa: Option<Faixa>, pub seg: f64, fila: Vec<Faixa>, i: usize }
pub enum Cmd { Toca(Vec<Faixa>, usize, f64, bool), Fila(Vec<Faixa>, usize), Pausa, Continua, Busca(f64), Vel(u32), Larga }
static VEZ: AtomicU64 = AtomicU64::new(0); static E: OnceLock<Arc<Mutex<Estado>>> = OnceLock::new();
fn lista(l: &[Faixa]) -> serde_json::Value { l.iter().map(|f| { let vivo = crate::audiolivro::pauta(&f.id).is_some(); let p = if vivo { None } else { crate::audiolivro::arquivo(&f.id) }; json!({ "id": f.id, "t": f.t, "a": f.a, "s": f.s, "p": p }) }).collect() }
pub fn solta(rx: Receiver<Cmd>) -> Arc<Mutex<Estado>> {
    let e = E.get_or_init(Default::default).clone(); let k = e.clone(); std::thread::spawn(move || while let Ok(c) = rx.recv() { let vez = if matches!(c, Cmd::Vel(_)) { VEZ.load(SeqCst) } else { VEZ.fetch_add(1, SeqCst) + 1 }; let v = match c {
        Cmd::Toca(l, i, s, som) => { { let mut e = k.lock().unwrap(); e.faixa = l.get(i).cloned(); e.seg = s; e.tocando = false; e.fila = l.clone(); e.i = i } json!({ "c": "toca", "l": lista(&l), "i": i, "s": s, "som": som }) }
        Cmd::Fila(l, i) => { { let mut e = k.lock().unwrap(); e.fila = l.clone(); e.i = i } json!({ "c": "fila", "l": lista(&l), "i": i }) }
        Cmd::Pausa => json!({ "c": "pausa" }), Cmd::Continua => json!({ "c": "continua" }), Cmd::Busca(s) => { k.lock().unwrap().seg = s; json!({ "c": "busca", "s": s }) } Cmd::Vel(v) => json!({ "c": "vel", "v": v }),
        Cmd::Larga => { *k.lock().unwrap() = Estado::default(); json!({ "c": "larga" }) } }; let mut v = v; v["vez"] = json!(vez); crate::miolo::diz("lvt", v) }); e
}
/// O tocador conta onde está. Notícia de antes do último comando não vale.
pub fn conta(vez: u64, id: &str, seg: f64, som: bool, fim: bool) { if vez != VEZ.load(SeqCst) { return } let Some(e) = E.get() else { return }; let mudou = { let mut e = e.lock().unwrap(); let troca = e.faixa.as_ref().is_none_or(|f| f.id != id); if troca { let f = e.fila.iter().find(|f| f.id == id).cloned(); if f.is_none() { return } e.faixa = f } let m = troca || e.tocando != som; e.seg = seg; e.tocando = som; m }; if mudou || fim { crate::audiolivro::mudou() } }
