# CLAUDE.md — instruções para o Claude Code

Projeto: **Treino**, app de treino e dieta em **Flutter**, com app de Wear OS. Uso pessoal.

## Antes de qualquer coisa
1. Leia `SPEC.md` (escopo, stack, arquitetura, estrutura alvo) e `skills/memorycard/SKILL.md` (como usar o MemoryCard).
2. O estado do projeto vive no **MemoryCard**: rode `memorycard current` ou `memorycard list` para ver onde paramos.
   A fase atual é a primeira task de fase (#1 a #6 e #8) que não está em `done`; a #7 guarda pendências e decisões do autor.
3. Trabalhe **uma fase por vez**, seguindo o arquivo correspondente em `docs/fases/` (a especificação).
4. Ao começar: `memorycard move <id> in-progress`. A cada item concluído: `memorycard todo done <id> <n>`.
   Decisões e pendências: `memorycard comment <id> "..."`. Ao fechar a fase: `memorycard move <id> done`.
5. Os arquivos em `docs/fases/` não levam checkboxes: não use eles para marcar progresso.
6. Se `memorycard` não estiver no PATH, siga a seção 1 da skill (pergunte ao autor antes de instalar qualquer coisa).

## Estado do repositório
O projeto Flutter já existe (não rode `flutter create`). O relógio é um projeto Gradle em `wear/` e o servidor
opcional está em `server-mcp/`. Veja o `README.md` para como rodar cada parte.

## Comandos
- Dependências: `flutter pub get`
- Geração de código (Drift/Riverpod): `dart run build_runner build --delete-conflicting-outputs`
- Análise e formatação: `flutter analyze` e `dart format .`
- Testes: `flutter test`
- Rodar no aparelho conectado: `flutter run`
- APK de debug: `flutter build apk --debug`

## Regras
- **Sem dados inventados:** nunca escreva valores nutricionais no código por conta própria.
  Use fontes citadas em `SPEC.md` ou entrada do usuário.
- **Dependências:** antes de adicionar, registrar nome, versão e licença na tabela da seção 5 do `SPEC.md`
  e conferir manutenção no pub.dev. Preferir open source; Play Services só onde o `SPEC.md` declara.
- **Segredos:** nenhuma chave de API no repositório.
- **Banco:** toda mudança de esquema exige migração Drift testada. Nunca recriar o banco do usuário.
- **Interface em português (pt-BR)**; código e identificadores em inglês.
- **Arquivos gerados** (`*.g.dart`, `android/` base) não se editam à mão, exceto onde a fase pedir.
- **Escopo:** não implementar itens de fases futuras sem o autor pedir.
- Commits pequenos, mensagem no imperativo, um assunto por commit.

## Dúvidas
Se um item depende de uma decisão em aberto (tabela da seção 3 do `SPEC.md`) ou de uma
verificação de licença, pare e pergunte ao autor em vez de assumir. Esses itens estão na task #7.
