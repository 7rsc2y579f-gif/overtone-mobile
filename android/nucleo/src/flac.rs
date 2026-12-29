//! Guarda voz em FLAC, sem perda: metade do tamanho do WAV e abre em qualquer tocador. Só mono de 16 bits, que é o que a voz usa.
struct Bits { b: Vec<u8>, a: u64, n: u32 }
impl Bits {
    fn poe(&mut self, v: u64, n: u32) { if n == 0 { return } self.a = self.a << n | v & (u64::MAX >> (64 - n)); self.n += n; while self.n >= 8 { self.n -= 8; self.b.push((self.a >> self.n) as u8) } }
    fn um(&mut self, mut q: u32) { while q >= 32 { self.poe(0, 32); q -= 32 } self.poe(1, q + 1) }
    fn fecha(&mut self) { if self.n > 0 { self.poe(0, 8 - self.n) } }
}
fn crc8(b: &[u8]) -> u8 { b.iter().fold(0u8, |c, x| (0..8).fold(c ^ x, |c, _| if c & 128 != 0 { c << 1 ^ 7 } else { c << 1 })) }
fn crc16(b: &[u8]) -> u16 { b.iter().fold(0u16, |c, x| (0..8).fold(c ^ (*x as u16) << 8, |c, _| if c & 0x8000 != 0 { c << 1 ^ 0x8005 } else { c << 1 })) }
const Q: usize = 4096;
pub fn mono(v: &[i16], taxa: u32) -> Vec<u8> {
    let mut o = Bits { b: Vec::with_capacity(v.len()), a: 0, n: 0 }; o.b.extend_from_slice(b"fLaC\x80\0\0\x22"); for _ in 0..2 { o.poe(Q as u64, 16) } o.poe(0, 48); o.poe(taxa as u64, 20); o.poe(0, 3); o.poe(15, 5); o.poe(v.len() as u64, 36); o.b.extend_from_slice(&[0; 16]);
    for (k, q) in v.chunks(Q).enumerate() {
        let ini = o.b.len(); o.poe(0xfff8, 16); o.poe(7, 4); o.poe(0, 4); o.poe(0, 4); o.poe(4, 3); o.poe(0, 1); let k = k as u32; if k < 0x80 { o.poe(k as u64, 8) } else if k < 0x800 { o.poe((0xc0 | k >> 6) as u64, 8); o.poe((0x80 | k & 63) as u64, 8) } else if k < 0x10000 { o.poe((0xe0 | k >> 12) as u64, 8); o.poe((0x80 | k >> 6 & 63) as u64, 8); o.poe((0x80 | k & 63) as u64, 8) } else { o.poe((0xf0 | k >> 18) as u64, 8); for s in [12, 6, 0] { o.poe((0x80 | k >> s & 63) as u64, 8) } }
        o.poe(q.len() as u64 - 1, 16); let c = crc8(&o.b[ini..]); o.poe(c as u64, 8);
        if q.iter().all(|x| *x == q[0]) { o.poe(0, 8); o.poe(q[0] as u16 as u64, 16) } else {
            // cada vez a diferença da diferença: fica a que deixar os números menores
            let mut r: Vec<i32> = q.iter().map(|&x| x as i32).collect(); let (mut ord, mut m, mut bom) = (0usize, r.iter().map(|x| x.unsigned_abs() as u64).sum::<u64>(), r.clone()); for g in 1..=4usize.min(q.len() - 1) { for i in (g..r.len()).rev() { r[i] -= r[i - 1] } let s = r[g..].iter().map(|x| x.unsigned_abs() as u64).sum::<u64>(); if s < m { m = s; ord = g; bom.clone_from(&r) } }
            o.poe((8 | ord as u64) << 1, 8); for x in &q[..ord] { o.poe(*x as u16 as u64, 16) } o.poe(0, 2);
            let u: Vec<u32> = bom[ord..].iter().map(|&x| ((x << 1) ^ (x >> 31)) as u32).collect(); let po = if q.len() == Q { 4 } else { 0 }; o.poe(po, 4); let cada = q.len() >> po; let mut i = 0;
            for p in 0..1usize << po { let n = cada - if p == 0 { ord } else { 0 }; let l = &u[i..i + n]; i += n; let k = (0..15u32).min_by_key(|k| l.iter().map(|x| (x >> k) as u64 + 1 + *k as u64).sum::<u64>()).unwrap(); o.poe(k as u64, 4); for x in l { o.um(x >> k); o.poe(*x as u64, k) } }
        }
        o.fecha(); let c = crc16(&o.b[ini..]); o.poe(c as u64, 16);
    } o.b
}
