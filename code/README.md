# Rali - app

App de reserva de quadras de tênis em Flutter (web) com Firebase (Auth, Firestore e Hosting). Foi pensado primeiro para celular e tem um layout próprio para computador a partir de 900 px de largura.

## Funcionalidades

Cliente (sem login):

- escolher o espaço; se só houver um, o app já abre nele;
- escolher o dia (hoje e os próximos 6) e tocar nos horários livres de cada quadra;
- reservar horários de 1 hora com nome completo e telefone (no máximo 2 por dia no mesmo espaço);
- receber o ingresso com o código e o QR Code e mandar a confirmação pelo WhatsApp;
- consultar a reserva pelo código e cancelar com um botão; a confirmação é passar o rodo (com o teclado, Enter; com leitor de tela, um toque duplo).

Proprietário (com login):

- criar a conta e o espaço em `/admin/cadastro`; cada proprietário só vê o próprio espaço;
- editar nome e endereço do espaço, copiar o link para os clientes e publicar o espaço (exige e-mail confirmado);
- cadastrar, editar, ativar e desativar quadras;
- bloquear de 1 a 3 horas seguidas de uma quadra, com motivo opcional;
- acompanhar a agenda (lista de horas por quadra no celular, grade horas x quadras no computador), o resumo do dia e as próximas reservas;
- filtrar as reservas por período, quadra, cliente e status e gerar o relatório de locações (com exportação CSV);
- cancelar uma reserva pela ficha da reserva, informando o motivo; o horário volta a ficar livre e o WhatsApp abre na conversa com o cliente, com o motivo e o link para escolher outro horário.

## Regras adotadas

O enunciado deixa alguns pontos em aberto. As decisões abaixo estão na seção 3.2 do Documento de Visão:

- o cliente é identificado pelo telefone;
- funcionamento das 7h às 22h (último horário às 21h) e reservas até 7 dias à frente, contando hoje;
- o código da reserva tem o formato `TN-XXXX-XXXX-XXXX-XXXX` e serve para o cliente consultar e cancelar; o proprietário também cancela, informando o motivo;
- não dá para bloquear um horário que já está reservado;
- um espaço por proprietário, e o limite de 2 reservas por dia vale por espaço;
- o WhatsApp é aberto com a mensagem pronta e quem envia é o usuário (envio automático precisaria da API do WhatsApp Business).

## Stack

- Flutter 3 (web), Material 3, Riverpod, go_router
- Firebase Auth, Cloud Firestore, Firebase Hosting
- `qr_flutter` e `url_launcher`
- Testes: flutter_test, fake_cloud_firestore e mocktail; regras do Firestore testadas no emulador com Node
- CI no GitHub Actions (`.github/workflows/ci.yml` na raiz do repositório)

Fluxo de reserva: no computador são 3 passos (tocar no horário, preencher os dados, ver o ingresso); no celular são 4, com o botão "Continuar" que abre os dados.

## Organização do código

```
lib/
├── main.dart        inicialização (Firebase, banco local opcional, locale, ProviderScope)
├── app/             MaterialApp, tema, rotas
├── core/            regras fixas, datas, relógio, layout responsivo e componentes visuais
└── features/
    ├── auth/        login e cadastro do proprietário
    ├── booking/     reservas: domínio, Firestore e telas do cliente
    ├── venue/       espaços
    └── admin/       painel do proprietário
```

O layout muda em `lib/core/ui/responsive.dart` (`context.isDesktop`, a partir de 900 px): as estruturas `ClientShell` e `AdminShell` trocam as abas de baixo por abas no topo ou menu lateral, e cada tela escolhe entre uma ou duas colunas.

As telas dependem de interfaces (`BookingRepository`, `AdminRepository`, `AuthRepository`), então os testes trocam o Firestore por um fake.

Para evitar duas reservas no mesmo horário, cada reserva cria na mesma transação um documento de trava em `venues/{espaço}/slots/{quadra_data_hora}`; se dois clientes tentam o mesmo horário, só um consegue. O limite de 2 por dia funciona do mesmo jeito, com os documentos `clientDays/{telefone_data_1}` e `_2`. As regras em `firestore.rules` garantem isso também para quem acessa o banco por fora do app.

O código da reserva funciona como senha do cliente, então ele não aparece em nenhum documento público: a trava guarda só o SHA-256 do código, e um documento privado em `proofs/{hash}` liga trava, limite diário e reserva para as regras.

## Como rodar

Precisa do Flutter (stable), do Node.js e do Firebase CLI (`npm i -g firebase-tools`). Os comandos abaixo são executados dentro de `code/`.

```bash
flutter pub get
flutter run -d chrome
```

O projeto já aponta para o Firebase `rali-4d19d` (`.firebaserc`, `firebase.json` e `lib/firebase_options.dart`).

### Banco local com dados de exemplo

Para ver o banco funcionando sem mexer nos dados reais, o app pode usar o Firebase Emulator Suite (precisa de Java 21+). São três terminais, todos dentro de `code/`:

```bash
firebase emulators:start --only auth,firestore      # 1. liga o banco local
node tools/seed/seed.mjs                            # 2. grava os dados de exemplo
flutter run -d chrome --dart-define=EMULADOR=true   # 3. abre o app ligado ao banco local
```

- O banco local aparece em http://127.0.0.1:4000/firestore. Cada reserva feita no app cria na hora os documentos em `bookings`, `slots`, `clientDays` e `proofs`, e o cancelamento apaga a trava, o bilhete e a prova.
- Os dados de exemplo são o espaço Arena Ouro Preto (`/e/arena-ouro-preto`), as três quadras, 7 reservas ativas, 1 cancelada e 2 horários bloqueados. O script mostra os códigos das reservas no terminal.
- Login do proprietário no banco local: `dono@rali.app`, senha `rali-local-123`.
- O que cada coleção guarda, os ids e as regras de acesso estão na modelagem do banco, em [`docs/modelagem/`](../docs/modelagem/README.md).
- O banco local aplica as mesmas regras de `firestore.rules`. Rodar o script de novo apaga tudo e grava os dados outra vez.

O banco real fica no console do Firebase, em Firestore Database > Dados, no projeto `rali-4d19d`.

### Usar outro projeto Firebase

```bash
dart pub global activate flutterfire_cli
firebase login
firebase use --add
flutterfire configure
```

No console do Firebase, ative o login por e-mail/senha em Authentication, crie o banco do Firestore e publique as regras e os índices:

```bash
firebase deploy --only firestore:rules,firestore:indexes
```

Depois abra `/admin/cadastro` no app para criar a conta e o espaço. O espaço só aparece para os clientes depois que o proprietário confirma o e-mail e toca em "Publicar espaço" na aba Quadras.

## Testes

O passo a passo completo, com as versões das ferramentas e um roteiro de teste manual, está em [`docs/como-testar.md`](../docs/como-testar.md).

```bash
dart format .
flutter analyze
flutter test
```

Regras do Firestore e concorrência entre reservas (precisa de Java 21+):

```bash
npm --prefix tools/firestore_rules_test install
firebase emulators:exec --config tools/firestore_rules_test/firebase.json --only firestore --project demo-rali "node --test tools/firestore_rules_test/rules.test.js"
```

## Deploy

```bash
flutter build web --release
firebase deploy --only hosting,firestore:rules,firestore:indexes
```

Para ativar o App Check, gere uma chave reCAPTCHA v3 e compile com `--dart-define=RECAPTCHA_SITE_KEY=<chave>`. O `firebase.json` já define os cabeçalhos de segurança e de cache do Hosting.
