//! O som do amigo entregue ao tocador do aparelho: só este aparelho alcança, e o caminho tem um segredo. Fica na memória, nunca em arquivo.
use crate::{amigos::{rota, sorte}, baixa::Baixa}; use std::{collections::HashMap, io::{Read, Write}, net::{TcpListener, TcpStream}, sync::{Arc, Mutex, OnceLock, atomic::{AtomicU16, AtomicU64, Ordering::SeqCst}}, time::{Duration, Instant}};
const CABE: usize = 200 << 20; const PULO: u64 = 1500 << 10;
struct Som { l: Vec<Arc<Baixa>>, uso: Instant }
static SONS: Mutex<Option<HashMap<String, Som>>> = Mutex::new(None); static CAPAS: Mutex<Vec<(String, Arc<Vec<u8>>)>> = Mutex::new(Vec::new());
static PORTA: AtomicU16 = AtomicU16::new(0); static VEZ: AtomicU64 = AtomicU64::new(0);
pub fn segredo() -> &'static str { static S: OnceLock<String> = OnceLock::new(); S.get_or_init(|| sorte::<16>().iter().map(|x| format!("{x:02x}")).collect()) }
pub fn porta() -> u16 { PORTA.load(SeqCst) }

/// Abre a porta, ou abre de novo se o sistema fechou enquanto o app dormia.
pub fn confere() {
    // uma de cada vez: duas juntas abririam duas portas
    static UM: Mutex<()> = Mutex::new(()); let _u = UM.lock().unwrap_or_else(|e| e.into_inner());
    let p = porta(); if p != 0 && TcpStream::connect_timeout(&([127, 0, 0, 1], p).into(), Duration::from_millis(400)).is_ok() { return }
    let vez = VEZ.fetch_add(1, SeqCst) + 1; let Ok(l) = TcpListener::bind(("127.0.0.1", p)).or_else(|_| TcpListener::bind(("127.0.0.1", 0))) else { return }; PORTA.store(l.local_addr().map_or(0, |a| a.port()), SeqCst);
    std::thread::spawn(move || loop { match l.accept() { Ok((c, _)) => { if VEZ.load(SeqCst) != vez { return } std::thread::spawn(move || { let _ = atende(c); }); } Err(_) => { if VEZ.load(SeqCst) != vez { return } std::thread::sleep(Duration::from_millis(300)); if TcpStream::connect_timeout(&([127, 0, 0, 1], porta()).into(), Duration::from_millis(300)).is_err() { drop(l); confere(); return } } } });
}

/// Puxa do amigo; se a conexão cair no meio, continua de onde parou.
fn puxa(id: &str, base: u64) -> Arc<Baixa> {
    let b = Arc::new(Baixa::do_meio(base)); let (w, id) = (b.clone(), id.to_string());
    std::thread::spawn(move || { let Some(r) = crate::rede() else { return w.falha("Os amigos estão desligados.") };
        if base == 0 && let Some(v) = r.abre(&id) { w.comeca(v.len() as u64); w.chegou(&v); return w.acabou() }
        let Some((dono, m)) = rota(&id) else { return w.falha("Essa música não está mais aqui.") }; let mut e = String::new();
        for n in 0..4 { if n > 0 { std::thread::sleep(Duration::from_millis(500 * n)) } if w.largada() { return } let antes = w.tem().1; match r.puxa(&w, &dono, &m, antes) { Ok(()) => return w.acabou(), Err(x) => { if x.contains("liberada") { return w.falha(&x) } e = x } } }
        w.falha(&e) });
    b
}
/// A música inteira, desde o começo.
pub fn som(id: &str) -> Arc<Baixa> { pega(id, 0) }
fn pega(id: &str, p: u64) -> Arc<Baixa> {
    let mut g = SONS.lock().unwrap(); let m = g.get_or_insert_with(Default::default); let s = m.entry(id.into()).or_insert_with(|| Som { l: vec![], uso: Instant::now() }); s.uso = Instant::now(); s.l.retain(|b| !b.ruim());
    if let Some(b) = s.l.iter().find(|b| { let (a, f) = b.tem(); p >= a && (p <= f + PULO || b.pronta()) }) { return b.clone() }
    let b = puxa(id, p); s.l.push(b.clone()); if s.l.len() > 4 { s.l.remove(1).larga() }
    // o que não toca faz tempo sai da memória
    loop { let peso: usize = m.values().flat_map(|s| &s.l).map(|b| b.peso()).sum(); if m.len() <= 2 || peso < CABE && m.len() <= 8 { break } let Some(k) = m.iter().min_by_key(|x| x.1.uso).map(|x| x.0.clone()) else { break }; if let Some(s) = m.remove(&k) { for b in s.l { b.larga() } } }
    b
}
pub fn esvazia() { if let Some(m) = SONS.lock().unwrap().take() { for b in m.into_values().flat_map(|s| s.l) { b.larga() } } }
pub fn capa(k: &str, l: &str) -> Option<Arc<Vec<u8>>> {
    let n = format!("{k}/{l}"); if let Some(b) = CAPAS.lock().unwrap().iter().find(|x| x.0 == n) { return Some(b.1.clone()) } let r = crate::rede()?; let b = Arc::new(match rota(k) { Some((d, c)) => r.pega_capa(&d, &c, l)?, None => r.foto_de(k)? });
    let mut g = CAPAS.lock().unwrap(); g.push((n, b.clone())); if g.len() > 60 { g.remove(0); } Some(b)
}
fn tipo(b: &[u8]) -> &'static str { if b.starts_with(b"fLaC") { "audio/flac" } else if b.get(4..8) == Some(b"ftyp") { "audio/mp4" } else if b.starts_with(b"RIFF") { "audio/wav" } else if b.starts_with(b"OggS") { "audio/ogg" } else { "audio/mpeg" } }

fn atende(mut c: TcpStream) -> std::io::Result<()> {
    c.set_read_timeout(Some(Duration::from_secs(20)))?; c.set_write_timeout(Some(Duration::from_secs(120)))?; c.set_nodelay(true)?; let mut h = vec![]; let mut b = [0u8; 2048];
    while !h.windows(4).any(|w| w == b"\r\n\r\n") { let n = c.read(&mut b)?; if n == 0 || h.len() > 16384 { return Ok(()) } h.extend_from_slice(&b[..n]) }
    let h = String::from_utf8_lossy(&h).into_owned(); let mut l = h.lines(); let mut p = l.next().unwrap_or("").split(' '); let (so, via) = (p.next().unwrap_or("") == "HEAD", p.next().unwrap_or(""));
    let nada = |c: &mut TcpStream, n: &str| c.write_all(format!("HTTP/1.1 {n}\r\nContent-Length: 0\r\nConnection: close\r\n\r\n").as_bytes());
    let v: Vec<&str> = via.split('?').next().unwrap_or("").trim_start_matches('/').split('/').collect(); if v.first() != Some(&segredo()) { return nada(&mut c, "404 Not Found") }
    match v[1..] {
        ["c", k, l] if crate::limpo(k) => { let Some(b) = capa(k, if l == "720" { "720" } else { "240" }) else { return nada(&mut c, "404 Not Found") }; c.write_all(format!("HTTP/1.1 200 OK\r\nContent-Type: image/jpeg\r\nContent-Length: {}\r\nConnection: close\r\n\r\n", b.len()).as_bytes())?; if !so { c.write_all(&b)? } Ok(()) }
        ["s", id] if crate::limpo(id) => {
            let faixa = l.find_map(|x| { let (k, v) = x.split_once(':')?; k.eq_ignore_ascii_case("range").then(|| v.trim().strip_prefix("bytes=")?.split(',').next()?.split_once('-').map(|(a, b)| (a.trim().parse::<u64>().ok(), b.trim().parse::<u64>().ok())))? });
            let cabeca = som(id); let Some(t) = cabeca.total(Duration::from_secs(40)).filter(|t| *t > 0) else { return nada(&mut c, "502 Bad Gateway") }; let Some(q) = cabeca.parte_de(0, 12) else { return nada(&mut c, "502 Bad Gateway") };
            let (a, z) = match faixa { Some((Some(a), z)) => (a, z.unwrap_or(t - 1).min(t - 1)), Some((None, Some(n))) => (t.saturating_sub(n), t - 1), _ => (0, t - 1) }; if a > z { return c.write_all(format!("HTTP/1.1 416 Range Not Satisfiable\r\nContent-Range: bytes */{t}\r\nContent-Length: 0\r\nConnection: close\r\n\r\n").as_bytes()) }
            let mut o = format!("HTTP/1.1 {}\r\nContent-Type: {}\r\nAccept-Ranges: bytes\r\nContent-Length: {}\r\nConnection: close\r\n", if faixa.is_some() { "206 Partial Content" } else { "200 OK" }, tipo(&q), z - a + 1); if faixa.is_some() { o += &format!("Content-Range: bytes {a}-{z}/{t}\r\n") } c.write_all((o + "\r\n").as_bytes())?; if so { return Ok(()) }
            let mut p = a; let mut b = pega(id, p); let mut erros = 0; while p <= z { match b.parte_de(p, ((z - p + 1) as usize).min(256 << 10)) { Some(x) if !x.is_empty() => { c.write_all(&x)?; p += x.len() as u64 } _ => { erros += 1; if erros > 2 { return Ok(()) } b = pega(id, p) } } } Ok(())
        }
        _ => nada(&mut c, "404 Not Found"),
    }
}
#[cfg(test)] pub fn finge(id: &str, b: Vec<u8>) { SONS.lock().unwrap().get_or_insert_with(Default::default).insert(id.into(), Som { l: vec![Baixa::cheia(b)], uso: Instant::now() }); }
