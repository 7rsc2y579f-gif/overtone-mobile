//! As contas que o som usa, iguais às do PC.
use serde::{Deserialize, Serialize}; use std::f64::consts::PI as P64;
pub struct Fourier { c: Vec<f32>, s: Vec<f32>, pub volta: Vec<usize>, n: usize }
impl Fourier {
    pub fn novo(n: usize) -> Self { let b = n.trailing_zeros(); Self { c: (0..n / 2).map(|i| (2.0 * std::f32::consts::PI * i as f32 / n as f32).cos()).collect(), s: (0..n / 2).map(|i| (2.0 * std::f32::consts::PI * i as f32 / n as f32).sin()).collect(), volta: (0..n).map(|i| i.reverse_bits() >> (usize::BITS - b)).collect(), n } }
    /// Os dados já entram na ordem de `volta`.
    pub fn gira(&self, re: &mut [f32], im: &mut [f32]) {
        let n = self.n; let mut t = 2;
        while t <= n { let m = t / 2; let p = n / t; for i in (0..n).step_by(t) { let (ra, rb) = re[i..i + t].split_at_mut(m); let (ia, ib) = im[i..i + t].split_at_mut(m); for j in 0..m { let (c, s) = (self.c[j * p], self.s[j * p]); let x = rb[j] * c - ib[j] * s; let y = rb[j] * s + ib[j] * c; rb[j] = ra[j] - x; ib[j] = ia[j] - y; ra[j] += x; ia[j] += y } } t *= 2 }
    }
}
#[derive(Clone, Serialize, Deserialize, PartialEq, Debug)] #[serde(default)]
pub struct Banda { pub t: String, pub f: f64, pub g: f64, pub q: f64 }
impl Default for Banda { fn default() -> Self { Self { t: "pk".into(), f: 1000.0, g: 0.0, q: 1.0 } } }
#[derive(Clone, Copy, Default)] pub struct Filtro { b: [f64; 3], a: [f64; 2], z: [[f64; 2]; 2] }
impl Filtro {
    pub fn novo(b: &Banda, taxa: f64) -> Self {
        let f = b.f.clamp(10.0, taxa * 0.49); let w = 2.0 * P64 * f / taxa; let (s, c) = w.sin_cos(); let q = b.q.clamp(0.1, 12.0); let al = s / (2.0 * q); let a = 10f64.powf(b.g.clamp(-24.0, 24.0) / 40.0); let r = 2.0 * a.sqrt() * al;
        let (b0, b1, b2, a0, a1, a2) = match b.t.as_str() {
            "ls" => (a * ((a + 1.0) - (a - 1.0) * c + r), 2.0 * a * ((a - 1.0) - (a + 1.0) * c), a * ((a + 1.0) - (a - 1.0) * c - r), (a + 1.0) + (a - 1.0) * c + r, -2.0 * ((a - 1.0) + (a + 1.0) * c), (a + 1.0) + (a - 1.0) * c - r),
            "hs" => (a * ((a + 1.0) + (a - 1.0) * c + r), -2.0 * a * ((a - 1.0) + (a + 1.0) * c), a * ((a + 1.0) + (a - 1.0) * c - r), (a + 1.0) - (a - 1.0) * c + r, 2.0 * ((a - 1.0) - (a + 1.0) * c), (a + 1.0) - (a - 1.0) * c - r),
            "bp" => (al, 0.0, -al, 1.0 + al, -2.0 * c, 1.0 - al), "hp" => ((1.0 + c) / 2.0, -(1.0 + c), (1.0 + c) / 2.0, 1.0 + al, -2.0 * c, 1.0 - al), "lp" => ((1.0 - c) / 2.0, 1.0 - c, (1.0 - c) / 2.0, 1.0 + al, -2.0 * c, 1.0 - al),
            _ => (1.0 + al * a, -2.0 * c, 1.0 - al * a, 1.0 + al / a, -2.0 * c, 1.0 - al / a) };
        Self { b: [b0 / a0, b1 / a0, b2 / a0], a: [a1 / a0, a2 / a0], z: [[0.0; 2]; 2] }
    }
    #[inline] pub fn anda(&mut self, c: usize, x: f64) -> f64 { let z = &mut self.z[c]; let y = self.b[0] * x + z[0]; z[0] = self.b[1] * x - self.a[0] * y + z[1]; z[1] = self.b[2] * x - self.a[1] * y; y }
}
