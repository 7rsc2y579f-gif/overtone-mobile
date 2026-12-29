//! O que no PC é do app inteiro e aqui é pequeno: a pasta, o servidor, a chave e o caminho dos avisos.
pub mod miolo { use serde_json::Value; use std::sync::{Mutex, OnceLock, atomic::{AtomicBool, Ordering::Relaxed}};
    #[derive(Default)] pub struct Contas(Mutex<String>); impl Contas { pub fn chave_voz(&self) -> String { self.0.lock().unwrap().clone() } pub fn poe(&self, k: &str) { *self.0.lock().unwrap() = k.trim().into() } }
    pub struct App { pub ag: ureq::Agent, pub contas: Contas, casa: Mutex<String> } impl App { pub fn casa(&self) -> String { self.casa.lock().unwrap().clone() } pub fn poe_casa(&self, c: &str) { *self.casa.lock().unwrap() = c.trim_end_matches('/').into() } }
    static APP: OnceLock<App> = OnceLock::new(); pub fn app() -> &'static App { APP.get_or_init(|| App { ag: super::rede::agente(), contas: Contas::default(), casa: Mutex::default() }) } pub fn tem() -> Option<&'static App> { Some(app()) }
    pub type Diz = Box<dyn Fn(&str, Value) + Send + Sync>; static DIZ: OnceLock<Diz> = OnceLock::new(); pub fn ouve(f: Diz) { let _ = DIZ.set(f); } pub fn diz(k: &str, v: Value) { if let Some(f) = DIZ.get() { f(k, v) } }
    pub static EN: AtomicBool = AtomicBool::new(false); pub fn en() -> bool { EN.load(Relaxed) }
    pub fn grava(n: &str, b: &[u8]) { let p = super::outro::onde(n); let q = p.with_extension("novo"); if std::fs::write(&q, b).is_ok() { let _ = std::fs::rename(q, p); } }
    pub fn ler(n: &str) -> Value { std::fs::read(super::outro::onde(n)).ok().and_then(|b| serde_json::from_slice(&b).ok()).unwrap_or(Value::Null) } }
pub mod outro { pub fn onde(n: &str) -> std::path::PathBuf { crate::dados().join(n) } }
pub mod lingua { pub fn en() -> bool { crate::miolo::en() } }
pub mod amigos { pub fn cala() { crate::miolo::diz("cala", serde_json::Value::Null) } }
pub mod tela { pub fn b64(s: &str) -> Vec<u8> { let (mut o, mut a, mut n) = (vec![], 0u32, 0); for c in s.bytes() { let v = match c { b'A'..=b'Z' => c - 65, b'a'..=b'z' => c - 71, b'0'..=b'9' => c + 4, b'+' => 62, b'/' => 63, _ => continue } as u32; a = a << 6 | v; n += 6; if n >= 8 { n -= 8; o.push((a >> n) as u8) } } o } }
pub mod mescla { #[cfg(unix)] pub fn calma() { unsafe { let _ = libc::setpriority(libc::PRIO_PROCESS as _, libc::syscall(libc::SYS_gettid) as libc::id_t, 8); } } #[cfg(not(unix))] pub fn calma() {} }
pub mod rede { use std::time::Duration;
    pub fn agente() -> ureq::Agent { ureq::Agent::config_builder().http_status_as_error(false).timeout_connect(Some(Duration::from_secs(8))).timeout_recv_response(Some(Duration::from_secs(90))).user_agent("Overtone").build().new_agent() }
    pub fn pede(ag: &ureq::Agent, casa: &str, caminho: &str, corpo: Option<String>) -> Result<String, String> {
        if corpo.is_some() && !casa.starts_with("http://127.0.0.1:") && std::env::var_os("OV_SO_LE").is_some() { return Err("Só leitura.".into()) } let url = format!("{casa}{caminho}"); let sem = |_| "Não consegui falar com o servidor. O Tailscale está aberto?".to_string();
        let r = match corpo { Some(c) => ag.post(&url).header("X-Correio", "1").header("Content-Type", "application/json").send(c), None => ag.get(&url).call() }.map_err(sem)?; let ruim = r.status().as_u16() >= 400; let t = r.into_body().into_with_config().limit(64 << 20).read_to_string().map_err(|_| "A resposta veio cortada.".to_string())?;
        if ruim { Err(serde_json::from_str::<serde_json::Value>(&t).ok().and_then(|v| v["erro"].as_str().map(String::from)).unwrap_or_else(|| "O servidor recusou.".into())) } else { Ok(t) } }
    pub fn bytes(ag: &ureq::Agent, url: &str) -> Option<Vec<u8>> { let r = ag.get(url).call().ok()?; if r.status().as_u16() != 200 { return None } r.into_body().into_with_config().limit(16 << 20).read_to_vec().ok() } }
pub mod decodifica { use symphonia::core::{codecs::{Decoder, DecoderOptions, CODEC_TYPE_NULL}, formats::{FormatOptions, FormatReader}, io::{MediaSource, MediaSourceStream, MediaSourceStreamOptions}, meta::MetadataOptions, probe::Hint}; pub struct Origem { pub taxa: u32 }
    pub fn abre_de(fonte: Box<dyn MediaSource>, buffer_len: usize) -> Result<(Box<dyn FormatReader>, Box<dyn Decoder>, u32, Origem), String> { let ruim = |_| "O arquivo está com defeito.".to_string(); let m = MediaSourceStream::new(fonte, MediaSourceStreamOptions { buffer_len });
        let f = symphonia::default::get_probe().format(&Hint::new(), m, &FormatOptions { enable_gapless: true, ..Default::default() }, &MetadataOptions::default()).map_err(ruim)?.format; let t = f.tracks().iter().find(|t| t.codec_params.codec != CODEC_TYPE_NULL && t.codec_params.sample_rate.is_some()).ok_or("Não achei som nesse arquivo.")?; let (p, id) = (t.codec_params.clone(), t.id);
        let d = symphonia::default::get_codecs().make(&p, &DecoderOptions::default()).map_err(ruim)?; Ok((f, d, id, Origem { taxa: p.sample_rate.unwrap_or(44100) })) } }
