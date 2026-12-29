//! A versão nova do app do Android. Ela vem do PC de um amigo, ou do servidor da pessoa, e só passa com a assinatura de quem faz o app.
use ring::{digest, signature::{RsaPublicKeyComponents, RSA_PKCS1_2048_8192_SHA256}}; use std::collections::HashMap;
pub const VERSAO: &str = env!("CARGO_PKG_VERSION"); pub const SO: &str = if cfg!(any(target_os = "android", test)) { "android" } else { "iphone" };
/// (o PC decide pela versão dele; aqui quem compara é a tela, que sabe a do app)
pub fn mais_nova(_: &str) -> bool { false }
fn un(t: &str) -> Option<Vec<u8>> { let t = t.trim(); if !t.len().is_multiple_of(2) || !t.is_ascii() { return None } (0..t.len() / 2).map(|i| u8::from_str_radix(&t[i * 2..i * 2 + 2], 16).ok()).collect() }
/// O APK de dentro do pacote e a versão dele, se tudo bate: assinatura, sistema, tamanho e conteúdo.
pub fn abre(b: &[u8]) -> Result<(String, &[u8]), &'static str> {
    let ruim = "Esse pacote não é de confiança. Nada foi trocado."; let i = b.windows(2).take(8192).position(|w| w == b"\n\n").ok_or(ruim)?; let (cab, z) = (std::str::from_utf8(&b[..i + 1]).map_err(|_| ruim)?, &b[i + 2..]);
    let j = cab.rfind("assinatura=").ok_or(ruim)?; let (m, ass) = (&cab[..j], un(&cab[j + 11..]).ok_or(ruim)?); let n = un(include_str!("overtone.n")).ok_or(ruim)?;
    RsaPublicKeyComponents { n: &n[..], e: &[1u8, 0, 1][..] }.verify(&RSA_PKCS1_2048_8192_SHA256, m.as_bytes(), &ass).map_err(|_| ruim)?;
    let c: HashMap<&str, &str> = m.lines().filter_map(|l| l.split_once('=')).collect(); if c.get("so") != Some(&"android") { return Err(ruim) }
    let sha: String = digest::digest(&digest::SHA256, z).as_ref().iter().map(|x| format!("{x:02x}")).collect();
    if c.get("tamanho").and_then(|t| t.parse().ok()) != Some(z.len()) || c.get("sha").copied() != Some(sha.as_str()) { return Err("O pacote veio cortado. Tenta de novo.") } Ok((c.get("overtone").copied().unwrap_or("").into(), z))
}
#[cfg(test)] mod testes {
    #[test] fn pacote() {
        let Ok(f) = std::env::var("OV_TESTE_ANDROID") else { return }; let b = std::fs::read(f).unwrap(); let (v, z) = super::abre(&b).unwrap(); assert_eq!(v.split('.').count(), 3); assert_eq!(&z[..2], b"PK"); let n = b.len();
        for i in [9, 20, n - 5] { let mut c = b.clone(); c[i] ^= 1; assert!(super::abre(&c).is_err(), "{i}") } assert!(super::abre(&b[..n - 9]).is_err()); assert!(super::abre(b"").is_err());
    }
}
