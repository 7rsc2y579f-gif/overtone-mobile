"""Traz do app do PC o que o Android usa igual: os livros, a voz e os elementos da cena."""
import re,sys
S='G:/dev/nativo/src/'; D='G:/dev/overtone-ios/android/nucleo/src/'
rd=lambda n: open(S+n,encoding='utf-8').read().replace('\r\n','\n')
def wr(n,t): open(D+n,'w',encoding='utf-8',newline='\n').write(t)
def sub(t,a,b):
    assert t.count(a)>=1,a[:90]; return t.replace(a,b)
def linha(t,ini,b):
    l=t.split('\n'); k=[i for i,x in enumerate(l) if x.startswith(ini)]; assert len(k)==1,(ini,len(k)); l[k[0]]=b; return '\n'.join(l)
def sem_teste(t):
    i=t.find('#[cfg(test)]'); return t if i<0 else t[:i].rstrip()+'\n'
a=rd('audiolivro.rs')
a=sub(a,'motor::{Cmd, Estado, Faixa, Fora, Motor}','motor::{Cmd, Estado, Faixa}')
l=a.split('\n'); i=next(i for i,x in enumerate(l) if x.startswith('fn motor() {')); assert l[i+1].lstrip().startswith('std::thread::spawn(vigia)'); l[i:i+2]=['fn motor() { TX.get_or_init(|| { let (tx, rx) = channel(); let e = crate::motor::solta(rx); std::thread::spawn(vigia); (Mutex::new(tx), e) }); static O: std::sync::Once = std::sync::Once::new(); O.call_once(|| { std::thread::spawn(oficina); }); }','/// O tocador do celular passou de trecho ou parou.','pub fn mudou() { MUDOU.store(true, SeqCst) }']; a='\n'.join(l)
# aqui quem muda a velocidade é o tocador: os trechos têm sempre o tempo normal
a=sub(a,'id: nome(&m.id, t, m.vel)','id: nome(&m.id, t, 100)'); a=sub(a,'s: g.dur * 100.0 / m.vel as f64','s: g.dur')
a=sub(a,'s * 100.0 / m.vel as f64, true)','s, true)'); a=sub(a,'let v = m.vel as f64 / 100.0; if t == tr','let v = 1.0; if t == tr')
a=re.sub(r'if let Some\(a\) = crate::miolo::tem\(\) \{ manda\(Cmd::Volume\([^{}]*?\)\) \} ','manda(Cmd::Vel(m.vel)); ',a); assert 'Cmd::Vel(' in a
a=linha(a,'pub fn velocidade(','pub fn velocidade(id: &str, v: u32) { let v = if VELS.contains(&v) { v } else { 100 }; let mut e = est(); e.mexe(id, |m| m.vel = v); if e.id == id { manda(Cmd::Vel(v)) } }')
l=a.split('\n'); i=next(i for i,x in enumerate(l) if x.startswith('pub fn desvia(')); assert l[i-1].startswith('///'); del l[i-1:i+1]; a='\n'.join(l)
j=a.index('    static UM: Mutex<()>',a.index('pub fn arquivo(')); k=a.index('\n}\n',j) if '\n}\n' in a[j:] else None
l=a.split('\n'); i=next(i for i,x in enumerate(l) if x.startswith('pub fn arquivo(')); l[i]=l[i].replace('if vel == 100 { return o.is_file().then_some(o) }','o.is_file().then_some(o) }'); assert l[i].endswith('then_some(o) }'); f=i+1
while l[f].startswith('    '): f+=1
del l[i+1:f]; a='\n'.join(l)
wr('audiolivro.rs',sem_teste(a))
# no celular dá pra soltar o som de um livro: esse não volta sozinho
wr('espelho.rs',sub(sem_teste(rd('espelho.rs')),'let Some(a) = t.l.get(&m.id) else { continue }; if a.gr.keys().all','if pasta(&m.id).join("solto").exists() { continue } let Some(a) = t.l.get(&m.id) else { continue }; if a.gr.keys().all'))
v=sem_teste(rd('livro.rs')).split(chr(10)); o=[]; pula=False
for x in v: # o leitor de fotos do PDF é do Windows
    if x.startswith('#[cfg(windows)]'):
        pula=x.count('{')!=x.count('}'); continue
    if pula:
        pula=not x.startswith('}'); continue
    o.append(x.replace('#[cfg(not(windows))] ',''))
wr('livro.rs',chr(10).join(o))
wr('flac.rs',sem_teste(rd('flac.rs')))
g=sem_teste(rd('lugar.rs')); i=g.index('/// Fica entre quem lê o arquivo e o motor.'); g=g[:i]
g=sub(g,'atmos::{Bloco, Fourier}, decodifica::Peca, mesa::{Banda, Filtro}','conta::{Banda, Filtro, Fourier}')
g=sub(g,'mpsc::{sync_channel, Receiver}, ',''); g=sub(g,'atomic::{AtomicBool, AtomicU32, Ordering::*}','atomic::{AtomicU32, Ordering::*}')
wr('lugar.rs',g+r"""/// Um trecho com a voz e a cena, lido aos poucos por quem toca. Os volumes valem na hora.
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
""")
at=rd('atmos.rs'); me=rd('mesa.rs'); mc=rd('mescla.rs')
def bloco(t,ini):
    i=t.index(ini); n=0
    for k in range(t.index('{',i),len(t)):
        n+= (t[k]=='{')-(t[k]=='}')
        if n==0: return t[i:k+1]
wr('conta.rs','//! As contas que o som usa, iguais às do PC.\nuse serde::{Deserialize, Serialize}; use std::f64::consts::PI as P64;\n'+bloco(at,'pub struct Fourier').replace('pub volta','pub volta')+'\n'+bloco(at,'impl Fourier').replace('PI','std::f32::consts::PI')+'\n#[derive(Clone, Serialize, Deserialize, PartialEq, Debug)] #[serde(default)]\n'+bloco(me,'pub struct Banda')+'\n'+bloco(me,'impl Default for Banda')+'\n#[derive(Clone, Copy, Default)] '+bloco(me,'pub struct Filtro')+'\nimpl Filtro {\n'+bloco(me,'    pub fn novo(b: &Banda, taxa: f64)').replace('PI','P64')+'\n    #[inline] '+bloco(me,'pub fn anda(&mut self, c: usize, x: f64)')+'\n}\n')
