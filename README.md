# Treino

App pessoal (Flutter) para controle de treino e dieta, com app de Wear OS integrado.
Escopo completo em [`SPEC.md`](SPEC.md); fases em [`docs/fases/`](docs/fases/).

Status: **fases 1 a 6 entregues** (celular, relógio Wear OS, saúde, dieta e resumo semanal com IA). Em aberto: frequência cardíaca durante o treino (opcional). Decisões e protocolos em [`docs/decisoes/`](docs/decisoes/).
Gestão: [MemoryCard](https://github.com/Covil-Works/MemoryCard) (`.memorycard/`). Veja `memorycard list`.

## Pré-requisitos
- Flutter SDK (canal stable) e Android Studio com Android SDK
- Celular Android com depuração USB (ou sem fio) ativada

## Primeiros passos
Com o MemoryCard instalado (`npm install` e `npm link` no repositório dele), registre o projeto:
```
memorycard init
memorycard list
```

Depois, o app (o projeto Flutter já está criado; não rode `flutter create`):
```
flutter pub get
dart run build_runner build   # só se mudar tabelas do Drift
flutter test
flutter run
```
O relógio é um projeto Gradle à parte, em `wear/` (veja `docs/decisoes/01-relogio-tecnologia.md`).
Segredos (chave da IA) ficam no armazenamento seguro do aparelho, nunca no git.
