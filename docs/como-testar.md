# Como testar o Rali na sua máquina

Este guia mostra como testar o sistema inteiro num computador, sem depender de nenhuma conta do grupo. Há três níveis, do mais rápido ao mais completo:

1. **Abrir o site publicado:** nada para instalar (seção 1).
2. **Rodar os testes automáticos:** 161 testes do app e 55 testes das regras de segurança do banco (seção 4).
3. **Rodar o app no computador com um banco local já preenchido** e seguir o roteiro de teste, que passa por todos os requisitos (seções 5 e 6).

Nos níveis 2 e 3 nada é gravado no banco real: o banco local (Firebase Emulator Suite) roda no próprio computador e é apagado ao fechar.

## 1. Sem instalar nada: o site publicado

Abra https://rali-4d19d.web.app no navegador do computador ou do celular. As reservas feitas ali vão para o banco real do projeto.

Para testar a área do proprietário no site, toque em "Sou o proprietário" e entre com a conta de demonstração:

- E-mail: `professor@rali.test`
- Senha: `rali-professor-2026`

Essa conta administra a Arena de Demonstração, já publicada, com as quadras Ouro, Pedra-sabão e Itacolomi. A agenda começa vazia: para ver reservas nela, faça antes algumas reservas como cliente na Arena de Demonstração. Com isso, os passos 10 a 16 do roteiro (seção 6) também valem no site, com essa conta no lugar de `dono@rali.app`.

Para testar o cadastro de um espaço novo (passo 17), use em "Criar o meu espaço" um e-mail seu, porque o espaço só é publicado depois de confirmar o e-mail.

## 2. O que instalar

| Ferramenta | Versão | Para quê | Para conferir |
| --- | --- | --- | --- |
| Git | qualquer | baixar o código | `git --version` |
| Flutter | **3.47.9** (canal stable) | rodar o app e os testes | `flutter --version` |
| Google Chrome | atual | abrir o app | - |
| Node.js | 22 ou mais novo | dados de exemplo e testes das regras | `node --version` |
| Java (JDK) | 21 ou mais novo | emulador do Firestore | `java -version` |
| Firebase CLI | 15.34.2 | emulador do banco | `firebase --version` |

- **Flutter:** use a 3.47.9, a mesma do projeto e da integração contínua. Nas versões a partir da 3.50, o `flutter analyze` acusa `'package:flutter/material.dart' is deprecated` e termina com erro, embora o código seja o mesmo. Para instalar a 3.47.9 ao lado de outra versão:

  ```powershell
  git clone --branch 3.47.9 https://github.com/flutter/flutter.git C:\flutter-3.47.9
  C:\flutter-3.47.9\bin\flutter --version
  ```

  Depois use `C:\flutter-3.47.9\bin\flutter` no lugar de `flutter`, ou ponha essa pasta `bin` no início do PATH. No macOS e no Linux, troque o caminho por um como `~/flutter-3.47.9`.

- **Firebase CLI:** `npm install -g firebase-tools@15.34.2`. Não é preciso fazer login nem ter conta no Firebase para usar o banco local.

## 3. Baixar o código e as dependências

```powershell
git clone https://github.com/SamuellAguiar/Rali.git
cd Rali/code
flutter pub get
npm --prefix tools/firestore_rules_test install
```

Todos os comandos a seguir rodam dentro da pasta `code`.

## 4. Testes automáticos

```powershell
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
firebase emulators:exec --config tools/firestore_rules_test/firebase.json --only firestore --project demo-rali "node --test tools/firestore_rules_test/rules.test.js"
flutter build web --release
```

| Comando | Resultado esperado |
| --- | --- |
| `dart format` | `Formatted ... (0 changed)` |
| `flutter analyze` | `No issues found!` |
| `flutter test` | `+161: All tests passed!` |
| testes das regras | `tests 55`, `pass 55`, `fail 0` e `Script exited successfully (code 0)` |
| `flutter build web --release` | `Built build\web` |

Os testes das regras sobem um Firestore local na porta 8181, gravam e leem como cliente, como proprietário e como estranho, e conferem o que as regras deixam passar, inclusive dois pedidos ao mesmo tempo para o mesmo horário. Nas mensagens aparecem vários `PERMISSION_DENIED`: são as tentativas que os testes esperam que sejam recusadas.

A cobertura sai com `flutter test --coverage` (arquivo `coverage/lcov.info`; o projeto mede 93,4%). A relação entre cada requisito e o teste que o cobre está em [`rastreabilidade.md`](rastreabilidade.md).

## 5. O app no computador, com o banco local

Abra dois terminais na pasta `code`.

**Terminal 1, o banco local** (deixe aberto):

```powershell
firebase emulators:start --only auth,firestore
```

Espere aparecer `All emulators ready!`. O banco usa as portas 9099 (contas), 8085 (Firestore) e 4000 (painel).

**Terminal 2, os dados de exemplo e o app:**

```powershell
node tools/seed/seed.mjs
flutter run -d chrome --dart-define=EMULADOR=true
```

- O `seed.mjs` cria a Arena Ouro Preto com as quadras Ouro, Pedra-sabão e Itacolomi, 7 reservas ativas, 1 cancelada e 2 horários bloqueados. No fim, ele mostra os códigos das reservas e a conta do proprietário: `dono@rali.app`, senha `rali-local-123`.
- O Chrome abre sozinho, em cerca de um minuto na primeira vez. A faixa "Running in emulator mode" no pé da página é normal e indica que o app está no banco local.
- O `--dart-define=EMULADOR=true` é o que liga o app ao banco local. Sem ele, o app usa o banco real.
- O banco pode ser visto em http://127.0.0.1:4000/firestore. Cada reserva cria na hora documentos em `bookings`, `slots`, `clientDays` e `proofs`, e o cancelamento apaga a trava, o bilhete e a prova. A [modelagem do banco](modelagem/README.md) explica cada coleção.
- Para recomeçar do zero, rode `node tools/seed/seed.mjs` de novo.
- Para fechar: `q` no terminal 2 e `Ctrl+C` no terminal 1.

## 6. Roteiro de teste

Siga na ordem. Os horários e códigos citados são os do `seed.mjs`, que marca reservas a partir da hora atual. Para ver o layout de celular, abra as ferramentas do Chrome (F12) e ative o modo de dispositivo (`Ctrl+Shift+M`) com 390 px de largura; a partir de 900 px o app usa o layout de computador.

### Cliente

| # | O que fazer | O que deve acontecer | Requisito |
| --- | --- | --- | --- |
| 1 | Abrir o app | Uma abertura curta (a quadra com o sol) some sozinha em menos de 3 s; um toque pula. Como só há um espaço, o app abre direto nele | RF01, RF02 |
| 2 | Olhar os dias e as quadras | Hoje e os próximos 6 dias. Cada quadra mostra os horários do dia; os ocupados aparecem riscados e hachurados | RF01, RF03 |
| 3 | Tocar num horário livre (no computador, basta passar o mouse) | O horário fica azul, e a sombra da rede no cartaz da quadra vai até a hora, com o numeral da hora | RF03 |
| 4 | Escolher 2 horários do mesmo dia, informar nome completo e telefone e confirmar | O ingresso aparece com o carimbo "Dentro.", o código `TN-XXXX-XXXX-XXXX-XXXX` e o QR Code de cada reserva. No painel do banco surgem os documentos novos | RF04, RF05, RF07, RF21 |
| 5 | Tentar escolher um terceiro horário no mesmo dia | Aviso: "Você já escolheu 2 horários nesse dia. Remova um para escolher outro." | RF06 |
| 6 | Reservar de novo nesse dia com o mesmo telefone | Recusado: "Você já tem 2 reservas nesse dia. Cancele uma para reservar outra." (cenário de teste 3) | RF06 |
| 7 | Abrir o app em duas abas, escolher o mesmo horário livre e preencher os dados nas duas; confirmar numa e depois na outra | A segunda é recusada: "Esse horário não está mais disponível." (cenário de teste 2) | RF05, RNF05 |
| 8 | Em "Minhas reservas", colar um dos códigos e consultar | A reserva aparece como ativa, com o botão que abre o WhatsApp com o ingresso | RF08, RF21 |
| 9 | Tocar em "Cancelar reserva" e arrastar o rodo até o fim | O carimbo "Fora." aparece e a reserva fica "Cancelada". Na tela de reserva, o horário volta a ficar livre. Soltar o rodo antes do fim não cancela | RF09 |

### Proprietário

| # | O que fazer | O que deve acontecer | Requisito |
| --- | --- | --- | --- |
| 10 | Sem entrar, abrir `/admin` na barra de endereço | O app volta para a tela de login | RF02, RNF03 |
| 11 | "Sou o proprietário" > entrar com `dono@rali.app` e `rali-local-123` | A agenda abre com o resumo do dia, as próximas reservas e a utilização das quadras | RF10, RF18 |
| 12 | Na aba Quadras, cadastrar uma quadra, editar o nome e o piso e desativar outra | A quadra desativada some para o cliente; ativar de novo traz ela de volta | RF11, RF12, RF13 |
| 13 | Na agenda, tocar num horário livre e bloquear de 1 a 3 horas, com um motivo | Para o cliente, o horário fica indisponível. O motivo só o proprietário vê. Tocar no bloqueio permite desbloquear | RF14 |
| 14 | Na aba Reservas, filtrar por período, quadra, cliente e status e abrir uma reserva | A ficha mostra cliente, telefone, quadra, data, horário, código e status | RF15, RF16, RF17 |
| 15 | Em Reservas, escolher um período e gerar o relatório | Só as locações do período, com os clientes identificados e os totais; "Copiar relatório" copia em formato de planilha (cenário de teste 4) | RF19 |
| 16 | Abrir uma reserva ativa > "Cancelar reserva" > escrever o motivo > "Confirmar cancelamento" | "Reserva cancelada." e o botão "Enviar o motivo pelo WhatsApp", que abre a conversa com o telefone do cliente e a mensagem com o motivo (cenário de teste 5) | RF22 |
| 17 | Sair, tocar em "Criar o meu espaço" e cadastrar outra conta e outro espaço | A conta entra direto no próprio espaço, que ainda não aparece para os clientes. O link de confirmação do e-mail não chega por e-mail no banco local: ele aparece no terminal 1. Abra o link e toque em "Publicar espaço" | RF20 |

Se o aparelho estiver com a opção de reduzir movimento ligada, as animações não aparecem e as telas mostram direto o estado final. É o comportamento esperado.

## 7. Problemas comuns

| Problema | O que fazer |
| --- | --- |
| `flutter analyze` acusa `material.dart is deprecated` | O Flutter é mais novo que o do projeto. Use o 3.47.9 (seção 2) |
| `Could not start Firestore Emulator, port taken` | Outro programa usa a porta. Feche o emulador anterior. No Windows, `Get-NetTCPConnection -LocalPort 8085` mostra o processo, e `Stop-Process -Id <número>` o encerra. Nos testes das regras, a porta é a 8181 |
| `java` não encontrado | Instale o JDK 21 ou mais novo e abra um terminal novo |
| O Chrome não abre sozinho | Rode `flutter run -d web-server --web-port 8090 --dart-define=EMULADOR=true` e abra http://localhost:8090 |
| O app abre mas não carrega as quadras | O banco local não está rodando ou faltou o `seed.mjs`: confira o terminal 1 e rode o seed de novo |
| A primeira execução demora | O Flutter compila o app na primeira vez; as seguintes são mais rápidas |
