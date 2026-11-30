# Contribuindo

Este é um projeto **pessoal**, publicado como estudo de caso. Sugestões e correções são bem-vindas por
*issue* ou *pull request*, mas não há garantia de prazo nem de que o escopo mude: ele segue o [`SPEC.md`](SPEC.md).

## Antes de abrir um PR

```bash
flutter pub get
dart format .
flutter analyze
flutter test

cd wear && ./gradlew testDebugUnitTest      # se mexer no relógio
cd server-mcp && npm ci && npm run typecheck && npm test   # se mexer no servidor
```

O CI roda o mesmo conjunto em cada push e pull request.

## Convenções

- Interface em **português (pt-BR)**; código e identificadores em **inglês**.
- **Migração Drift testada** para qualquer mudança de esquema. Nunca recriar o banco do usuário.
- **Sem dados inventados:** valores nutricionais vêm de fontes citadas no `SPEC.md` ou do usuário.
- **Nenhum segredo no repositório.** Chaves e tokens ficam no armazenamento seguro do aparelho ou nas
  variáveis de ambiente do servidor.
- Dependência nova registra nome, versão e licença na seção 5 do `SPEC.md`, depois de conferir a manutenção.
- Commits pequenos, no imperativo, um assunto por commit.
- Os arquivos gerados (`*.g.dart`) são versionados: rode o `build_runner` e inclua o resultado.

## Capturas de tela

`tool/screenshots.sh` captura e prepara as imagens do README (veja o cabeçalho do script). Confira antes de
publicar se a imagem não mostra dados pessoais.
