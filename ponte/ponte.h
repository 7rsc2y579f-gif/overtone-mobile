#pragma once
#include <stdint.h>
#include <stddef.h>
/// O que acontece com os amigos, em JSON: {"k": o quê, "v": detalhes}. Chega de qualquer linha.
typedef void (*ov_diz)(const char *json);
/// Um amigo quer algo daqui. tipo 0: o som de id; tipo 1: a capa id no tamanho lado. Responde com ov_dados e ov_fim.
typedef void (*ov_pede)(uint64_t n, int32_t tipo, const char *id, const char *lado);
int32_t ov_liga(const char *meu, const char *pasta, ov_diz diz, ov_pede pede);
/// Um pedido em JSON {"o": ...}. A resposta é solta com ov_solta. Nunca na linha da tela.
char *ov_faz(const char *json);
void ov_solta(char *s);
/// Devolve 0 quando ninguém mais quer o resto.
int32_t ov_dados(uint64_t n, const uint8_t *b, size_t tam, uint64_t total);
void ov_fim(uint64_t n, int32_t ok);
