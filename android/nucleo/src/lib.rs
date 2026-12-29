//! O núcleo do Overtone no Android: os amigos (a mesma ponte do iPhone) e os audiobooks (o mesmo código do PC).
#![allow(dead_code)]
mod audiolivro; mod conta; mod espelho; mod flac; mod fora; pub mod janela; mod livro; mod lugar; mod motor;
use fora::{amigos, decodifica, lingua, mescla, miolo, outro, rede, tela};
use std::{path::PathBuf, sync::OnceLock};
static PASTA: OnceLock<PathBuf> = OnceLock::new();
pub fn dados() -> PathBuf { PASTA.get().cloned().unwrap_or_else(|| std::env::temp_dir().join("overtone-nucleo")) }
pub fn limpo(x: &str) -> bool { !x.is_empty() && x.bytes().all(|b| b.is_ascii_alphanumeric()) }
