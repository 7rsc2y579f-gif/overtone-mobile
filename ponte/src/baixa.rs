//! Um arquivo que ainda pode estar chegando: quem lê na frente espera. Pode começar do meio.
use std::sync::{Arc, Condvar, Mutex, atomic::{AtomicBool, Ordering::Relaxed}}; use std::time::{Duration, Instant};
#[derive(Default)] struct Dentro { base: u64, b: Vec<u8>, total: Option<u64>, pronto: bool, erro: Option<String> }
impl Dentro { fn fim(&self) -> u64 { self.base + self.b.len() as u64 } }
#[derive(Default)] pub struct Baixa { d: Mutex<Dentro>, muda: Condvar, larga: AtomicBool }
impl Baixa {
    pub fn cheia(b: Vec<u8>) -> Arc<Self> { let s = Self::default(); { let mut d = s.d.lock().unwrap(); d.total = Some(b.len() as u64); d.b = b; d.pronto = true } Arc::new(s) }
    pub fn do_meio(base: u64) -> Self { let s = Self::default(); s.d.lock().unwrap().base = base; s }
    pub fn comeca(&self, n: u64) { if n > 0 { self.d.lock().unwrap().total = Some(n); self.muda.notify_all() } }
    pub fn chegou(&self, b: &[u8]) { self.d.lock().unwrap().b.extend_from_slice(b); self.muda.notify_all() }
    pub fn acabou(&self) { let mut d = self.d.lock().unwrap(); d.pronto = true; if d.total.is_none() { d.total = Some(d.fim()) } drop(d); self.muda.notify_all() }
    pub fn falha(&self, e: &str) { self.d.lock().unwrap().erro = Some(e.into()); self.muda.notify_all() }
    pub fn larga(&self) { self.larga.store(true, Relaxed); self.muda.notify_all() }
    pub fn largada(&self) -> bool { self.larga.load(Relaxed) }
    pub fn ruim(&self) -> bool { self.largada() || self.d.lock().unwrap().erro.is_some() }
    pub fn pronta(&self) -> bool { self.d.lock().unwrap().pronto }
    pub fn falta(&self) -> bool { let d = self.d.lock().unwrap(); d.total.is_some_and(|t| d.fim() < t) }
    pub fn tudo(&self) -> Vec<u8> { self.d.lock().unwrap().b.clone() }
    /// De onde até onde já chegou.
    pub fn tem(&self) -> (u64, u64) { let d = self.d.lock().unwrap(); (d.base, d.fim()) }
    pub fn tamanho(&self) -> u64 { let d = self.d.lock().unwrap(); d.total.unwrap_or(0).max(d.fim()) }
    pub fn peso(&self) -> usize { self.d.lock().unwrap().b.len() }
    pub fn total(&self, ate: Duration) -> Option<u64> { let t0 = Instant::now(); let mut d = self.d.lock().unwrap(); loop { if d.total.is_some() { return d.total } if d.erro.is_some() || self.largada() || t0.elapsed() > ate { return None } d = self.muda.wait_timeout(d, Duration::from_millis(200)).unwrap().0 } }
    pub fn inteira(&self, ate: Duration) -> Option<Vec<u8>> { let t0 = Instant::now(); let mut d = self.d.lock().unwrap(); loop { if d.pronto { return Some(d.b.clone()) } if d.erro.is_some() || t0.elapsed() > ate { return None } d = self.muda.wait_timeout(d, Duration::from_millis(200)).unwrap().0 } }
    /// Até n bytes a partir de p. Vazio é o fim; None é que não vem mais.
    pub fn parte_de(&self, p: u64, n: usize) -> Option<Vec<u8>> { let mut d = self.d.lock().unwrap(); loop { if p < d.base { return None } let i = (p - d.base) as usize; if i < d.b.len() { let f = (i + n).min(d.b.len()); return Some(d.b[i..f].to_vec()) } if d.pronto { return Some(vec![]) } if d.erro.is_some() || self.largada() { return None } d = self.muda.wait_timeout(d, Duration::from_millis(500)).unwrap().0 } }
}
