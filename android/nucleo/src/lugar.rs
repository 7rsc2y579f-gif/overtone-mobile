//! Os elementos da cena: o eco do lugar, o som de fundo e os sons curtos do livro. Tudo é feito por conta, sem gravação nenhuma.
//! Cada camada segue separada até a placa: ligar, desligar e mudar o volume vale na hora.
use crate::{conta::{Banda, Filtro, Fourier}};
use serde::{Deserialize, Serialize};
use std::{collections::{BTreeMap, HashMap, VecDeque}, f64::consts::PI, sync::{atomic::{AtomicU32, Ordering::*}, Arc, LazyLock, Mutex}};

/// Nome guardado, nome na tela.
pub const LUGARES: [(&str, &str); 11] = [("rua", "Rua"), ("campo", "Campo aberto"), ("floresta", "Floresta"), ("quarto", "Quarto"), ("sala", "Sala"), ("corredor", "Corredor"), ("escada", "Escada"), ("salao", "Salão"), ("igreja", "Igreja"), ("porao", "Porão"), ("nenhum", "Sem lugar")];
pub const FUNDOS: [(&str, &str); 4] = [("chuva", "Chuva"), ("vento", "Vento"), ("noite", "Grilos"), ("trem", "Trem")];
pub const SONS: [(&str, &str); 5] = [("batidas", "Batidas na porta"), ("porta", "Porta fechando"), ("passos", "Passos"), ("trovao", "Trovão"), ("sino", "Sino")];
pub fn nome(l: &[(&'static str, &'static str)], k: &str) -> &'static str { l.iter().find(|x| x.0 == k).map_or("", |x| x.1) }

/// O que acontece num trecho, contado pelas frases dele.
#[derive(Clone, Default, Debug, PartialEq, Serialize, Deserialize)] #[serde(default)] pub struct Folha { pub cenas: Vec<Cena>, pub sons: Vec<Som> }
#[derive(Clone, Default, Debug, PartialEq, Serialize, Deserialize)] #[serde(default)] pub struct Cena { pub i: usize, pub lugar: String, pub fundo: String, pub dentro: bool }
/// `p`: em que ponto da frase, de 0 a 1.
#[derive(Clone, Default, Debug, PartialEq, Serialize, Deserialize)] #[serde(default)] pub struct Som { pub i: usize, pub p: f32, pub som: String, pub n: u32 }
impl Folha {
    /// Só fica o que existe aqui, e grilo só de noite no mato: nunca dentro de casa nem na rua.
    pub fn limpa(mut self) -> Self { let tem = |l: &[(&str, &str)], k: &str| l.iter().any(|x| x.0 == k); for c in &mut self.cenas { if !tem(&LUGARES, &c.lugar) { c.lugar = "nenhum".into() } if !tem(&FUNDOS, &c.fundo) || c.fundo == "noite" && (c.dentro || !matches!(c.lugar.as_str(), "campo" | "floresta")) { c.fundo.clear() } } self.cenas.dedup_by(|b, a| a.lugar == b.lugar && a.fundo == b.fundo && a.dentro == b.dentro); self.sons.retain(|s| tem(&SONS, &s.som)); self }
    pub fn cena(&self, i: usize) -> Option<&Cena> { self.cenas.iter().rev().find(|c| c.i <= i) } }

/* ---------- o que a pessoa liga e desliga ---------- */
#[derive(Clone, Serialize, Deserialize)] #[serde(default)] pub struct Gosto { pub liga: bool, pub v: BTreeMap<String, (bool, f32)> }
impl Default for Gosto { fn default() -> Self { Self { liga: true, v: BTreeMap::new() } } }
impl Gosto { pub fn de(&self, k: &str) -> (bool, f32) { self.v.get(k).copied().unwrap_or((true, 50.0)) } fn ganho(&self, k: &str) -> f32 { let (on, v) = self.de(k); if !self.liga || !on { return 0.0 } let v = v.clamp(0.0, 100.0) / 50.0; if k == "eco" { v.powf(0.9).min(1.5) } else { v.powf(1.6) } } }
static G: LazyLock<Mutex<Gosto>> = LazyLock::new(|| { let g: Gosto = serde_json::from_value(crate::miolo::ler("elementos.json")).unwrap_or_default(); aplica(&g); Mutex::new(g) });
/// Eco, sons curtos e cada fundo, já em ganho: quem toca lê daqui sem esperar ninguém.
static V: [AtomicU32; 2 + FUNDOS.len()] = [const { AtomicU32::new(0) }; 2 + FUNDOS.len()];
fn aplica(g: &Gosto) { let p = |i: usize, k: &str| V[i].store(g.ganho(k).to_bits(), Relaxed); p(0, "eco"); p(1, "sons"); for (i, f) in FUNDOS.iter().enumerate() { p(i + 2, f.0) } }
pub fn gosto() -> Gosto { G.lock().unwrap().clone() }
pub fn muda(guarda: bool, f: impl FnOnce(&mut Gosto)) { let mut g = G.lock().unwrap(); f(&mut g); aplica(&g); if guarda { if let Ok(b) = serde_json::to_vec(&*g) { crate::miolo::grava("elementos.json", &b) } } }

/// Um pedaço do livro com as camadas separadas, sempre dois canais em cada.
pub struct Camadas { voz: Vec<f32>, eco: Vec<f32>, fundo: Vec<f32>, sons: Vec<f32>, qual: usize }
impl Camadas {
    pub fn quadros(&self) -> usize { self.voz.len() / 2 }
    pub fn ganho(&mut self, g: f32) { for l in [&mut self.voz, &mut self.eco, &mut self.fundo, &mut self.sons] { l.iter_mut().for_each(|x| *x *= g) } }
    /// Junta tudo com o volume de agora. `m` lembra o de antes: nada muda de repente.
    pub fn mistura(&self, a: usize, n: usize, m: &mut [f32; 3], fora: &mut Vec<[f32; 2]>) {
        let le = |i: usize| f32::from_bits(V[i].load(Relaxed)); let q = [le(0), le(1), le(2 + self.qual)];
        for i in a..a + n { for k in 0..3 { m[k] += (q[k] - m[k]) * 0.0008; if q[k] == 0.0 && m[k] < 1e-4 { m[k] = 0.0 } } fora.push(std::array::from_fn(|c| { let j = i * 2 + c; let mais = self.eco[j] * m[0] + self.sons[j] * m[1] + self.fundo[j] * m[2]; if mais == 0.0 { self.voz[j] } else { segura(self.voz[j] + mais) } })) }
    }
}
/// Perto do limite, dobra em vez de estourar.
fn segura(x: f32) -> f32 { let a = x.abs(); if a <= 0.8 { x } else { x.signum() * (0.8 + 0.19 * ((a - 0.8) / 0.19).tanh()) } }

/* ---------- os ingredientes ---------- */
struct Dado(u64); impl Dado {
    fn u(&mut self) -> f64 { self.0 ^= self.0 << 13; self.0 ^= self.0 >> 7; self.0 ^= self.0 << 17; (self.0 >> 11) as f64 / (1u64 << 53) as f64 }
    fn g(&mut self) -> f64 { (-2.0 * self.u().max(1e-12).ln()).sqrt() * (2.0 * PI * self.u()).cos() } fn e(&mut self) -> f64 { -self.u().max(1e-12).ln() } fn entre(&mut self, a: f64, b: f64) -> f64 { a + (b - a) * self.u() } }
type Dois = Vec<[f32; 2]>;
fn chiado(d: &mut Dado, n: usize) -> Dois { (0..n).map(|_| [d.g() as f32, d.g() as f32]).collect() }
fn passa(x: &mut Dois, taxa: f64, l: &[(&str, f64)]) { for (t, f) in l { let mut b = Filtro::novo(&Banda { t: (*t).into(), f: *f, g: 0.0, q: 0.7071 }, taxa); for v in x.iter_mut() { for c in 0..2 { v[c] = b.anda(c, v[c] as f64) as f32 } } } }
fn forca(x: &Dois) -> f32 { (x.iter().map(|v| v[0] * v[0] + v[1] * v[1]).sum::<f32>() / (x.len() * 2).max(1) as f32).sqrt().max(1e-9) }
fn nivela(x: &mut Dois, alvo: f32) { let g = alvo / forca(x); for v in x { v[0] *= g; v[1] *= g } }
fn poe(o: &mut Dois, a: usize, v: f32, pan: f64) { let n = o.len(); let q = &mut o[a % n]; q[0] += v * (1.0 - pan).max(0.0).sqrt() as f32; q[1] += v * (1.0 + pan).max(0.0).sqrt() as f32 }
/// Sobe e desce devagar, e volta ao começo sem emenda: só ondas que cabem inteiras.
fn vaivem(d: &mut Dado, de: u32, ate: u32) -> impl Fn(f64) -> f64 + use<> { let l: Vec<(f64, f64)> = (0..5).map(|_| (d.entre(de as f64, ate as f64).round(), d.u() * 2.0 * PI)).collect(); move |x| (l.iter().map(|(k, f)| (2.0 * PI * k * x + f).sin()).sum::<f64>() / 5.0 + 0.5).clamp(0.0, 1.0) }
/// O fim se mistura com o começo, pra repetir sem dar pra ouvir.
fn emenda(mut x: Dois, m: usize) -> Dois { let n = x.len() - m; for i in 0..m { let (s, c) = (i as f32 / m as f32 * std::f32::consts::FRAC_PI_2).sin_cos(); for k in 0..2 { x[i][k] = x[i][k] * s + x[n + i][k] * c } } x.truncate(n); x }

/// O som de fundo, uns vinte segundos que se repetem.
fn fundo(q: &str, dentro: bool, taxa: u32) -> Dois {
    let t = taxa as f64; let m = taxa as usize; let n = m * 21; let mut d = Dado(0x9E37_79B9 ^ q.bytes().fold(7u64, |a, b| a * 131 + b as u64)); let x = |i: usize| (i % (n - m)) as f64 / (n - m) as f64; let hi = (t * 0.45).min(9000.0);
    let (mut r, db) = match q {
        "chuva" => { let mut r = chiado(&mut d, n); passa(&mut r, t, &[("hp", 500.0), ("lp", hi)]); nivela(&mut r, 1.0); let mut g: Dois = vec![[0.0; 2]; n]; let dur = m / 160; for _ in 0..n / m * 220 { let (a, c, f) = ((d.u() * n as f64) as usize, (d.u() * 2.0) as usize, d.e() * 0.5); for k in 0..dur { if a + k >= n { break } g[a + k][c] += (d.g() * f * (-(k as f64) / (t * 0.00094)).exp()) as f32 } } nivela(&mut g, 0.9); for (a, b) in r.iter_mut().zip(&g) { a[0] += b[0]; a[1] += b[1] } (r, -39.0) }
        "vento" => { let mut o: Dois = vec![[0.0; 2]; n]; for (a, b, g) in [(120.0, 380.0, 1.0), (380.0, 800.0, 0.7), (800.0, 1700.0, 0.28)] { let mut r = chiado(&mut d, n); passa(&mut r, t, &[("hp", a), ("lp", b), ("lp", b)]); nivela(&mut r, 1.0); let (e, f) = (vaivem(&mut d, 1, 5), vaivem(&mut d, 1, 5)); for i in 0..n { let u = x(i); o[i][0] += r[i][0] * (g * (0.12 + e(u) * e(u))) as f32; o[i][1] += r[i][1] * (g * (0.12 + e(u) * f(u))) as f32 } } (o, -36.0) }
        "noite" => { let mut r = chiado(&mut d, n); passa(&mut r, t, &[("hp", 200.0), ("lp", 1200.0)]); nivela(&mut r, 0.35); for (f, p, g, passo, pul) in [(4150.0, -0.6, 1.0, 0.92, 3), (4480.0, 0.7, 0.55, 1.31, 4), (3700.0, 0.1, 0.3, 0.57, 2)] { let mut a = d.u() * passo; while a < 21.0 { if d.u() > 0.12 { for k in 0..pul { let i0 = ((a + k as f64 * 0.034) * t) as usize; let dur = (0.022 * t) as usize; for j in 0..dur { if i0 + j >= n { break } let u = j as f64 / dur as f64; poe(&mut r, i0 + j, ((2.0 * PI * f * j as f64 / t).sin() * (PI * u).sin().powi(2) * g * 2.4) as f32, p) } } } a += passo * d.entre(0.94, 1.08) } } (r, -45.0) }
        _ => { let mut r = chiado(&mut d, n); passa(&mut r, t, &[("hp", 35.0), ("lp", 170.0)]); nivela(&mut r, 1.0); let mut c = chiado(&mut d, n); passa(&mut c, t, &[("hp", 300.0), ("lp", 1500.0)]); nivela(&mut c, 1.0); let mut a = 0.0; while a < 20.8 { for (e, g) in [(0.0, 1.0), (0.17, 0.75)] { let i0 = ((a + e) * t) as usize; for k in 0..(0.16 * t) as usize { if i0 + k >= n { break } let v = (-(k as f64) / t / 0.028).exp() * g * 1.7; let s = (2.0 * PI * 88.0 * k as f64 / t).sin() * 1.4; r[i0 + k][0] += c[i0 + k][0] * v as f32 + (s * v) as f32; r[i0 + k][1] += c[i0 + k][0] * v as f32 * 0.8 + (s * v) as f32 } } a += 1.25 } (r, -35.0) }
    };
    if dentro { nivela(&mut r, 1.0); passa(&mut r, t, &[("lp", 900.0), ("lp", 1400.0)]) } let mut r = emenda(r, m); /* nenhum pingo ou estalo salta do resto */ let teto = forca(&r) * 6.5; for v in r.iter_mut().flatten() { *v = teto * (*v / teto).tanh() } nivela(&mut r, 10f32.powf(db / 20.0)); r
}
/// Um som curto, com as vezes que se repete.
fn som(q: &str, n: u32, taxa: u32) -> Dois {
    let t = taxa as f64; let mut d = Dado(0xD1B5_4A32 ^ q.bytes().fold(3u64, |a, b| a * 131 + b as u64) ^ n as u64); let n = n.clamp(1, 8) as usize;
    let (dur, passo) = match q { "batidas" => (0.5, 0.42), "passos" => (0.3, 0.56), "trovao" => (5.0, 0.0), "sino" => (4.5, 2.2), _ => (0.7, 0.0) }; let n = if passo == 0.0 { 1 } else { n };
    let mut o: Dois = vec![[0.0; 2]; ((dur + passo * (n - 1) as f64 + 0.1) * t) as usize]; let mut r = chiado(&mut d, (dur * t) as usize); let r2 = { let mut x = r.clone(); passa(&mut x, t, &[("lp", 420.0)]); x };
    match q { "passos" => passa(&mut r, t, &[("hp", 700.0), ("lp", 3200.0)]), "trovao" => { passa(&mut r, t, &[("lp", 300.0), ("lp", 420.0)]); nivela(&mut r, 1.0) } _ => passa(&mut r, t, &[("hp", 1500.0)]) }
    let voltas: Vec<(f64, f64, f64)> = if q == "trovao" { (0..7).map(|i| (d.entre(0.0, 2.4) * (i > 0) as u8 as f64, d.entre(0.25, 0.9), d.entre(0.4, 1.0))).collect() } else { vec![] };
    for k in 0..n { let (i0, f) = ((k as f64 * passo * (1.0 + if q == "batidas" || q == "passos" { d.entre(-0.05, 0.05) } else { 0.0 }) * t) as usize, 1.0 + if passo > 0.0 { d.entre(-0.14, 0.14) } else { 0.0 }); let lado = if q == "passos" { if k % 2 == 0 { -0.18 } else { 0.18 } } else { 0.0 };
        for i in 0..(dur * t) as usize { if i0 + i >= o.len() { break } let u = i as f64 / t; let w = 2.0 * PI * u; let (a, b) = (r[i][0] as f64, r2[i][0] as f64);
            let v = match q {
                "batidas" => 0.42 * f * ((2.0 * PI * (62.0 * u + 9.0 * (-u * 30.0).exp())).sin() * (-u * 11.0).exp() + 0.25 * b * (-u * 26.0).exp()),
                "porta" => 0.4 * ((2.0 * PI * (66.0 * u + 5.0 * (1.0 - (-u * 26.0).exp()))).sin() * (-u * 10.0).exp() + 0.8 * b * (-u * 14.0).exp() + 0.1 * a * ((-u * 160.0).exp() + if u > 0.11 { 0.8 * (-(u - 0.11) * 190.0).exp() } else { 0.0 })),
                "passos" => 0.17 * f * (0.7 * (w * 92.0).sin() * (-u * 38.0).exp() + 0.9 * b * (-u * 30.0).exp() + 0.34 * a * ((-u * 95.0).exp() + if u > 0.09 { 0.6 * (-(u - 0.09) * 120.0).exp() } else { 0.0 })),
                "trovao" => { let e: f64 = voltas.iter().filter(|x| u >= x.0).map(|x| x.2 * (1.0 - (-(u - x.0) * 28.0).exp()) * (-(u - x.0) / x.1).exp()).sum(); 0.13 * a * e }
                _ => 0.075 * [(0.5, 0.5, 4.0), (1.0, 1.0, 2.6), (1.19, 0.75, 2.0), (1.5, 0.5, 1.5), (2.0, 0.7, 1.2), (2.52, 0.35, 0.7), (3.01, 0.25, 0.45), (4.2, 0.18, 0.25)].iter().map(|(m, g, r)| (w * 294.0 * m).sin() * g * (-u / (r * 0.55)).exp()).sum::<f64>() * (1.0 - (-u * 900.0).exp()) * ((dur - u) * 4.0).min(1.0) };
            poe(&mut o, i0 + i, v as f32, lado) }
    }
    o
}
/// O quanto do som de fora chega em cada lugar fechado.
fn entra(l: &str) -> f32 { match l { "corredor" | "salao" | "igreja" => 0.25, "escada" | "porao" => 0.1, _ => 0.6 } }
/// Como o lugar responde: os primeiros ecos (segundo, dB, lado), a cauda (duração, brilho, espera, entrada, dB), e o que ele tira da voz direta.
fn resposta(l: &str, taxa: u32) -> (Dois, Option<f64>, f32) {
    type E = &'static [(f64, f64, f64)]; let (e, (rt, br, pre, cresce, db), lp, g): (E, (f64, f64, f64, f64, f64), Option<f64>, f32) = match l {
        "rua" => (&[(0.031, -21.0, -0.7), (0.058, -23.0, 0.8)], (0.45, 0.5, 0.05, 0.004, -23.0), None, 1.0),
        "floresta" => (&[(0.022, -23.0, -0.6), (0.047, -24.0, 0.7), (0.081, -27.0, -0.2)], (0.7, 0.3, 0.03, 0.01, -25.0), None, 1.0), "campo" => (&[(0.012, -26.0, 0.3)], (0.3, 0.3, 0.02, 0.004, -32.0), None, 1.0), "quarto" => (&[(0.005, -17.0, 0.5), (0.009, -19.0, -0.6)], (0.24, 0.35, 0.008, 0.003, -20.0), None, 1.0),
        "sala" => (&[(0.006, -15.0, -0.5), (0.011, -17.0, 0.6), (0.019, -20.0, -0.3)], (0.42, 0.6, 0.012, 0.004, -16.0), None, 1.0),
        "corredor" => (&[(0.007, -11.0, -0.9), (0.009, -11.0, 0.9), (0.016, -14.0, -0.9), (0.02, -14.0, 0.9), (0.043, -15.0, 0.0)], (1.15, 0.75, 0.018, 0.004, -10.5), None, 0.95),
        "escada" => (&[(0.009, -11.0, 0.8), (0.017, -13.0, -0.8), (0.029, -14.0, 0.4), (0.052, -15.0, -0.4)], (2.0, 0.5, 0.024, 0.004, -7.5), Some(6500.0), 0.86), "salao" => (&[(0.019, -15.0, 0.7), (0.031, -16.0, -0.8), (0.047, -18.0, 0.2)], (1.9, 0.65, 0.03, 0.012, -10.0), None, 0.92),
        "igreja" => (&[(0.024, -16.0, -0.8), (0.037, -17.0, 0.8), (0.061, -18.0, 0.0)], (4.2, 0.6, 0.045, 0.03, -6.5), None, 0.85), "porao" => (&[(0.004, -8.0, -0.6), (0.006, -9.0, 0.6), (0.01, -10.0, -0.3), (0.015, -13.0, 0.3)], (0.55, 0.18, 0.006, 0.004, -10.0), Some(2600.0), 0.9),
        _ => return (vec![], None, 1.0) };
    let t = taxa as f64; let n = (t * rt * 1.3) as usize; let p = (t * pre) as usize; let mut d = Dado(0xA24B_AED4 ^ l.bytes().fold(5u64, |a, b| a * 131 + b as u64)); let mut c: Dois = vec![[0.0; 2]; n];
    for (a, b, k) in [(120.0, 500.0, 1.12), (500.0, 2000.0, 1.0), (2000.0, 6000.0, 0.72), (6000.0, 11000.0, 0.45)] { let g = if b <= 2000.0 { 1.0 } else if b <= 6000.0 { br } else { br * br }; let mut r = chiado(&mut d, n); passa(&mut r, t, &[("hp", a), ("lp", b)]); for (i, v) in r.iter().enumerate() { let e = ((-6.91 * i as f64 / t / (rt * k)).exp() * g) as f32; c[i][0] += v[0] * e; c[i][1] += v[1] * e } }
    for (i, v) in c.iter_mut().enumerate() { let e = (1.0 - (-(i as f64) / t / cresce).exp()) as f32; v[0] *= e; v[1] *= e } let en = (c.iter().map(|v| v[0] * v[0] + v[1] * v[1]).sum::<f32>() / 2.0).sqrt(); let k = 10f32.powf(db as f32 / 20.0) / en.max(1e-9);
    let mut o: Dois = vec![[0.0; 2]; (n + p).max((0.24 * t) as usize)]; for (i, v) in c.iter().enumerate() { o[p + i] = [v[0] * k, v[1] * k] } for (s, db, pan) in e { poe(&mut o, (s * t) as usize, 10f32.powf(*db as f32 / 20.0), *pan) } (o, lp, g)
}

/* ---------- a conta do eco, em pedaços ---------- */
const N: usize = 4096; static FO: LazyLock<Fourier> = LazyLock::new(|| Fourier::novo(N * 2));
type Par = (Vec<f32>, Vec<f32>);
/// A resposta vai com a esquerda no real e a direita no imaginário: uma conta só dá os dois ouvidos.
struct Dobra { h: Vec<Par>, x: VecDeque<Option<Par>>, sobra: Dois }
impl Dobra {
    fn nova(r: &Dois) -> Self { let h: Vec<Par> = r.chunks(N).map(|p| { let mut a: Par = (vec![0.0; N * 2], vec![0.0; N * 2]); for (i, v) in p.iter().enumerate() { let k = FO.volta[i]; a.0[k] = v[0]; a.1[k] = v[1] } FO.gira(&mut a.0, &mut a.1); a }).collect(); Self { x: VecDeque::with_capacity(h.len()), h, sobra: vec![[0.0; 2]; N] } }
    fn passo(&mut self, x: &[f32], fora: &mut Dois) {
        if self.h.is_empty() { return } let a = x.iter().any(|v| *v != 0.0).then(|| { let mut a: Par = (vec![0.0; N * 2], vec![0.0; N * 2]); for (i, v) in x.iter().enumerate() { a.0[FO.volta[i]] = *v } FO.gira(&mut a.0, &mut a.1); a }); self.x.push_front(a); self.x.truncate(self.h.len());
        if self.x.iter().all(Option::is_none) { for (o, s) in fora.iter_mut().zip(&mut self.sobra) { let v = std::mem::take(s); o[0] += v[0]; o[1] += v[1] } return }
        let (mut re, mut im) = (vec![0f32; N * 2], vec![0f32; N * 2]); for (x, h) in self.x.iter().zip(&self.h) { let Some(x) = x else { continue }; for i in 0..N * 2 { re[i] += x.0[i] * h.0[i] - x.1[i] * h.1[i]; im[i] += x.0[i] * h.1[i] + x.1[i] * h.0[i] } }
        let (mut a, mut b) = (vec![0f32; N * 2], vec![0f32; N * 2]); for i in 0..N * 2 { a[FO.volta[i]] = re[i]; b[FO.volta[i]] = -im[i] } FO.gira(&mut a, &mut b); let k = 1.0 / (N * 2) as f32;
        for i in 0..N { fora[i][0] += a[i] * k + self.sobra[i][0]; fora[i][1] += -b[i] * k + self.sobra[i][1]; self.sobra[i] = [a[N + i] * k, -b[N + i] * k] }
    }
}

/* ---------- a voz entra, as camadas saem ---------- */
/// Onde o fundo parou, pra seguir do mesmo ponto no trecho seguinte.
static FASE: Mutex<(usize, Option<(usize, bool)>)> = Mutex::new((0, None));
struct Cama { q: usize, dentro: bool, som: Arc<Dois> }
fn cama(q: usize, dentro: bool, taxa: u32) -> Arc<Dois> { static C: Mutex<Vec<((usize, bool, u32), Arc<Dois>)>> = Mutex::new(vec![]); if let Some(x) = C.lock().unwrap().iter().find(|x| x.0 == (q, dentro, taxa)) { return x.1.clone() } let a = Arc::new(fundo(FUNDOS[q].0, dentro, taxa)); let mut c = C.lock().unwrap(); if c.len() > 2 { c.remove(0); } c.push(((q, dentro, taxa), a.clone())); a }
struct Ecoa { d: Dobra, ds: Dobra, lp: Option<Filtro>, g: f32 }
pub struct Palco { taxa: u32, pos: usize, folha: Option<Arc<Folha>>, cenas: Vec<(usize, String, Option<(usize, bool)>)>, toques: VecDeque<(usize, String, u32)>, vivos: Vec<(usize, Dois)>, ecos: HashMap<String, Ecoa>, lugar: String, novo: Option<(String, f32)>, cama: Option<Cama>, cg: f32, fase: usize }
impl Palco {
    pub fn novo(taxa: u32, pos: usize) -> Self { Self { taxa, pos, folha: None, cenas: vec![], toques: VecDeque::new(), vivos: vec![], ecos: HashMap::new(), lugar: "nenhum".into(), novo: None, cama: None, cg: 0.0, fase: FASE.lock().unwrap().0 } }
    /// `ini`: onde cada frase do trecho começa, em segundos do que toca. `dur`: quanto ele dura.
    pub fn folha(&mut self, f: &Arc<Folha>, ini: &[f64], dur: f64) {
        if self.folha.as_ref().is_some_and(|x| Arc::ptr_eq(x, f)) { return } let pri = self.folha.is_none(); self.folha = Some(f.clone()); let q = |s: f64| (s * self.taxa as f64) as usize; let em = |i: usize| ini.get(i).copied().unwrap_or(dur);
        self.cenas = f.cenas.iter().enumerate().map(|(k, c)| (if k == 0 { 0 } else { q((em(c.i) - 0.25).max(0.0)) }, c.lugar.clone(), FUNDOS.iter().position(|x| x.0 == c.fundo).map(|i| (i, c.dentro)))).collect();
        let mut s: Vec<_> = f.sons.iter().map(|s| { let (a, b) = (em(s.i), em(s.i + 1)); (q(a + (b - a) * s.p.clamp(0.0, 1.0) as f64), s.som.clone(), s.n) }).filter(|s| s.0 + q(0.05) >= self.pos).collect(); s.sort_by_key(|x| x.0); self.toques = s.into();
        if pri { if let Some((l, c)) = self.agora(self.pos) { self.lugar = l.clone(); if self.pos == 0 && c.is_some() && FASE.lock().unwrap().1 == c { self.cg = if c.is_some_and(|c| c.1) { entra(&l) } else { 1.0 } } if let Some((q, d)) = c { self.cama = Some(Cama { q, dentro: d, som: cama(q, d, self.taxa) }) } } }
    }
    fn agora(&self, p: usize) -> Option<(String, Option<(usize, bool)>)> { self.cenas.iter().rev().find(|c| c.0 <= p).map(|c| (c.1.clone(), c.2)) }
    fn abre(&mut self, l: &str) { if !self.ecos.contains_key(l) { let (r, lp, g) = resposta(l, self.taxa); self.ecos.insert(l.into(), Ecoa { d: Dobra::nova(&r), ds: Dobra::nova(&r), lp: lp.map(|f| Filtro::novo(&Banda { t: "lp".into(), f, g: 0.0, q: 0.7071 }, self.taxa as f64)), g }); } }
    /// N quadros de voz viram N quadros de cada camada.
    pub fn passo(&mut self, x: &[f32]) -> Camadas {
        let t = self.taxa as f32; let meio = self.pos + N / 2; let (quer, fundo) = self.agora(meio).unwrap_or(("nenhum".into(), None));
        let quer2 = quer.clone(); if self.novo.is_none() && quer != self.lugar { self.novo = Some((quer, 0.0)) } let (de, para) = (self.lugar.clone(), self.novo.clone()); self.abre(&de); if let Some((p, _)) = &para { self.abre(&p.clone()) }
        let voz: Vec<f32> = x.iter().flat_map(|v| [*v, *v]).collect(); let mut eco: Dois = vec![[0.0; 2]; N]; let mut sons: Dois = vec![[0.0; 2]; N];
        // os sons curtos entram secos, e também passam pelo lugar
        while self.toques.front().is_some_and(|s| s.0 < self.pos + N) { let s = self.toques.pop_front().unwrap(); if self.vivos.len() < 6 { self.vivos.push((s.0, som(&s.1, s.2, self.taxa))) } }
        for (a, s) in &self.vivos { for i in a.saturating_sub(self.pos).min(N)..N { let Some(v) = s.get(self.pos + i - a) else { break }; sons[i][0] += v[0]; sons[i][1] += v[1] } } self.vivos.retain(|(a, s)| a + s.len() > self.pos + N); let mono: Vec<f32> = sons.iter().map(|v| (v[0] + v[1]) * 0.45).collect();
        // a troca de lugar é uma passagem de um pro outro; o eco do antigo termina de morrer sozinho
        let passo = 1.0 / (0.12 * t); let k0 = para.as_ref().map_or(0.0, |p| p.1); let troca = para.is_some(); let peso = |i: usize| if troca { (k0 + i as f32 * passo).min(1.0) } else { 0.0 };
        for (nome, e) in self.ecos.iter_mut() { let w = |i: usize| if *nome == de { 1.0 - peso(i) } else if para.as_ref().is_some_and(|p| p.0 == *nome) { peso(i) } else { 0.0 }; let y: Vec<f32> = (0..N).map(|i| x[i] * w(i)).collect(); let ys: Vec<f32> = (0..N).map(|i| mono[i] * w(i)).collect(); e.d.passo(&y, &mut eco); e.ds.passo(&ys, &mut sons);
            // o que o lugar tira da voz vai junto do eco: sem ele, a voz é a original
            for (i, v) in y.iter().enumerate() { let d = match &mut e.lp { Some(f) => (0.35 * *v + 0.65 * f.anda(0, *v as f64) as f32) * e.g, _ => *v * e.g }; eco[i][0] += d - v; eco[i][1] += d - v } }
        if let Some((p, _)) = para { let k = peso(N); if k >= 1.0 { self.lugar = p; self.novo = None } else { self.novo = Some((p, k)) } } if self.ecos.len() > 4 { let (a, b) = (self.lugar.clone(), self.novo.as_ref().map(|x| x.0.clone())); self.ecos.retain(|k, e| *k == a || b.as_deref() == Some(k) || e.d.x.iter().any(Option::is_some)) }
        // o fundo: sai um, entra o outro
        let certo = self.cama.as_ref().map(|c| (c.q, c.dentro)) == fundo; if !certo && self.cg <= 0.0 { self.cama = fundo.map(|(q, dentro)| Cama { q, dentro, som: cama(q, dentro, self.taxa) }) } let certo = self.cama.as_ref().map(|c| (c.q, c.dentro)) == fundo; let mut f = vec![0f32; N * 2]; let (sobe, desce) = (1.0 / (1.4 * t), 1.0 / (0.9 * t)); let alvo = match (certo, fundo) { (false, _) | (_, None) => 0.0, (_, Some((_, true))) => entra(&quer2), _ => 1.0 };
        if let Some(c) = &self.cama { let n = c.som.len(); for i in 0..N { self.cg = if self.cg < alvo { (self.cg + sobe).min(alvo) } else { (self.cg - desce).max(alvo) }; let v = c.som[(self.fase + i) % n]; f[i * 2] = v[0] * self.cg; f[i * 2 + 1] = v[1] * self.cg } self.fase = (self.fase + N) % n }
        self.pos += N; Camadas { voz, eco: eco.concat(), fundo: f, sons: sons.concat(), qual: self.cama.as_ref().map_or(0, |c| c.q) }
    }
}
/// As frases do trecho em segundos do que toca, e quanto ele dura.
pub type Pauta = Box<dyn Fn() -> Option<(Arc<Folha>, Vec<f64>, f64)> + Send>;
/// Um trecho com a voz e a cena, lido aos poucos por quem toca. Os volumes valem na hora.
pub struct Fio { v: Arc<Vec<i16>>, taxa: u32, pos: usize, palco: Option<Palco>, pauta: Option<Pauta>, m: [f32; 3], fora: VecDeque<u8>, junto: Vec<[f32; 2]> }
impl Fio {
    pub fn novo(v: Arc<Vec<i16>>, taxa: u32, pauta: Option<Pauta>) -> Self { let _ = LazyLock::force(&G); Self { v, taxa, pos: 0, palco: None, pauta, m: [0.0; 3], fora: VecDeque::new(), junto: vec![] } }
    /// Tamanho do arquivo que ele finge ser: WAV de dois canais.
    pub fn tam(&self) -> u64 { 44 + self.v.len() as u64 * 4 }
    fn cabeca(&self) -> Vec<u8> { let n = self.v.len() as u32 * 4; let mut o = Vec::with_capacity(44); o.extend(b"RIFF"); o.extend((n + 36).to_le_bytes()); o.extend(b"WAVEfmt "); o.extend(16u32.to_le_bytes()); o.extend(1u16.to_le_bytes()); o.extend(2u16.to_le_bytes()); o.extend(self.taxa.to_le_bytes()); o.extend((self.taxa * 4).to_le_bytes()); o.extend(4u16.to_le_bytes()); o.extend(16u16.to_le_bytes()); o.extend(b"data"); o.extend(n.to_le_bytes()); o }
    pub fn vai(&mut self, b: u64) { self.fora.clear(); let mut b = b as usize; if b < 44 { self.fora.extend(&self.cabeca()[b..]); b = 44 } let r = (b - 44) % 4; self.pos = (b - 44) / 4; self.palco = None; self.m = [0.0; 3]; if r > 0 { self.gera(); for _ in 0..r { self.fora.pop_front(); } } }
    fn gera(&mut self) { let fim = self.v.len(); if self.pos >= fim { return } let n = N.min(fim - self.pos); let mut x: Vec<f32> = self.v[self.pos..self.pos + n].iter().map(|v| *v as f32 / 32768.0).collect(); x.resize(N, 0.0); let (taxa, pos) = (self.taxa, self.pos); let p = self.palco.get_or_insert_with(|| Palco::novo(taxa, pos)); if let Some((f, i, d)) = self.pauta.as_ref().and_then(|p| p()) { p.folha(&f, &i, d) }
        let mut c = p.passo(&x); if n < N || self.pos + n == fim { let m = n.min(600); for l in [&mut c.eco, &mut c.sons] { for i in 0..m { let g = (m - i) as f32 / m as f32; let j = (n - m + i) * 2; l[j] *= g; l[j + 1] *= g } } *FASE.lock().unwrap() = (p.fase, p.cama.as_ref().map(|c| (c.q, c.dentro))) }
        self.junto.clear(); c.mistura(0, n, &mut self.m, &mut self.junto); for q in &self.junto { for s in q { self.fora.extend(((s * 32767.0).clamp(-32768.0, 32767.0) as i16).to_le_bytes()) } } self.pos += n }
    pub fn le(&mut self, b: &mut [u8]) -> usize { while self.fora.len() < b.len() && self.pos < self.v.len() { self.gera() } let n = b.len().min(self.fora.len()); for (a, x) in b.iter_mut().zip(self.fora.drain(..n)) { *a = x } n }
}
