# Segurança

## Como reportar uma vulnerabilidade

Abra um [relatório privado de vulnerabilidade](../../security/advisories/new) no GitHub. Por favor, **não**
publique detalhes em *issues* abertas antes de uma correção.

## O que é relevante neste projeto

- O **servidor** (`server-mcp/`) é a única parte exposta à internet. Ele autentica por token fixo, falha fechado sem
  configuração e limita o tamanho do corpo (256 KB).
- O app guarda chaves e tokens no armazenamento seguro do Android e mantém `allowBackup` desligado.
- Nenhum segredo deve estar no repositório. Se encontrar algum, avise pelo canal acima.

Este é um projeto pessoal sem versões publicadas em lojas: correções entram na branch `main`.
