# Modelagem do banco de dados

O Rali guarda os dados no **Cloud Firestore**, o banco de documentos (NoSQL) do Firebase. As contas dos proprietários ficam no **Firebase Authentication**. Este documento descreve o banco em três níveis:

1. **Modelo conceitual:** o que o sistema guarda e como as coisas se relacionam.
2. **Modelo no Firestore:** as coleções, os documentos, os campos e os ids.
3. **Integridade e segurança:** como o modelo garante as regras de negócio e quem pode ler e gravar cada coleção.

Tudo aqui foi conferido com o código em `code/lib/features/booking/data/firestore_paths.dart`, com as regras em `code/firestore.rules` e com os índices em `code/firestore.indexes.json`.

| Arquivo | Conteúdo |
| --- | --- |
| `README.md` | este documento |
| `modelo-conceitual.png` | diagrama de entidades e relacionamentos |
| `modelo-firestore.png` | diagrama das coleções e dos campos no Firestore |
| `diagramas.pdf` | os dois diagramas em formato vetorial, para imprimir |

Os diagramas são gerados a partir de `docs/latex/modelagem-diagramas.tex` pelo mesmo comando dos PDFs: `bash docs/latex/build.sh`.

## 1. Modelo conceitual

![Modelo conceitual](modelo-conceitual.png)

### Entidades

| Entidade | O que é | Atributos |
| --- | --- | --- |
| Proprietário | dono de um espaço; entra com e-mail e senha | uid, e-mail, senha, e-mail confirmado |
| Espaço | o local com as quadras (arena, clube) | id, nome, endereço, publicado, criado em |
| Quadra | uma quadra do espaço | id, nome, piso (saibro, rápido ou grama), ativa, ordem de exibição |
| Reserva | o uso de uma quadra por 1 hora | código, data, hora, nome e telefone do cliente, status (ativa ou cancelada), criada em, cancelada em |
| Bloqueio | um horário que o proprietário fechou | data, hora, motivo (opcional) |
| Cliente | quem reserva; não tem conta | telefone (identifica o cliente), nome completo |

### Relacionamentos

| Relacionamento | Cardinalidade | Observação |
| --- | --- | --- |
| Proprietário administra Espaço | 1 : 1 | cada proprietário tem um espaço e cada espaço tem um dono (mudança SM01) |
| Espaço tem Quadra | 1 : N | as três quadras de exemplo são Ouro, Pedra-sabão e Itacolomi |
| Quadra recebe Reserva | 1 : N | no máximo uma reserva **ativa** por quadra, data e hora |
| Quadra tem Bloqueio | 1 : N | no máximo um bloqueio por quadra, data e hora, e nunca sobre um horário reservado |
| Cliente faz Reserva | 1 : N | no máximo 2 reservas ativas por dia em cada espaço |

### Regras de negócio que o modelo precisa garantir

- Reservas de 1 hora, das 07h às 22h (o último horário começa às 21h), de hoje até 6 dias à frente.
- Uma quadra, numa data e hora, tem no máximo uma reserva ativa ou um bloqueio.
- Um cliente (telefone) tem no máximo 2 reservas ativas por dia em cada espaço.
- O código da reserva é secreto: quem o tem consulta e cancela a reserva. O proprietário também cancela, informando o motivo (mudança SM03).
- O cancelamento devolve o horário e o limite do dia do cliente.
- Reserva cancelada não é apagada: continua no histórico e no relatório de locações.
- Só espaços publicados aparecem para os clientes, e cada proprietário só vê e altera o próprio espaço.

## 2. Do conceitual para o Firestore

O Firestore não tem tabelas, junções (joins), chave única nem contagem dentro das regras de segurança. Por isso o modelo usa os próprios **ids dos documentos** para garantir unicidade e limites:

| Decisão | Por quê |
| --- | --- |
| Espaço vira `venues/{venueId}`, e quadras e bloqueios viram subcoleções dele | os dados de um espaço ficam juntos, e as regras descobrem o dono pelo caminho do documento |
| Reserva vira `bookings/{código}`, fora do espaço | o id é o próprio código: a consulta é um `get` direto, sem listar nada; o proprietário lista as do seu espaço filtrando por `venueId` |
| Cliente não vira coleção | ele não tem conta; nome e telefone ficam na reserva, e o limite diário usa os bilhetes (`clientDays`) |
| Proprietário fica no Firebase Authentication, com `admins/{uid}` apontando para o espaço | o Auth guarda e-mail e senha com segurança; o `admins` liga a conta ao espaço para as regras |
| A trava do horário é um documento com id `quadra_data_hora` (`slots`) | dois documentos não podem ter o mesmo id, então duas reservas ativas no mesmo horário são impossíveis |
| O limite diário usa dois ids possíveis por telefone e dia (`_1` e `_2`) | não existe um terceiro id, então a terceira reserva ativa do dia é recusada |
| Documentos públicos guardam só o SHA-256 do código (`bookingHash`) | quem lê a trava ou o bilhete não descobre o código, que funciona como senha |
| Nome do espaço, nome e piso da quadra são copiados na reserva | o histórico e o relatório não mudam se a quadra ou o espaço forem renomeados |

## 3. Modelo no Firestore

![Coleções no Firestore](modelo-firestore.png)

### Ids dos documentos

| Documento | Formato do id | Exemplo |
| --- | --- | --- |
| `admins/{uid}` | uid do Firebase Authentication | `k3Jd9...` |
| `venues/{venueId}` | nome do espaço em minúsculas, sem acento, com hífen (até 50 caracteres); se já existir, ganha `-2`, `-3`... | `arena-ouro-preto` |
| `courts/{courtId}` | nome da quadra no mesmo formato | `pedra-sabao` |
| `slots/{id}`, `blocks/{id}`, `blockNotes/{id}` | `quadra_AAAAMMDD_HH` | `ouro_20261208_18` |
| `clientDays/{id}` | `telefone_AAAAMMDD_n`, com `n` 1 ou 2 | `31988120001_20261208_1` |
| `proofs/{id}` | SHA-256 do código, em hexadecimal (64 caracteres) | `8d096a4f...ffc4258` |
| `bookings/{código}` | `TN-` e 16 caracteres em 4 grupos, sem letras ambíguas (sem I, O, 0 e 1): 80 bits, impossível de adivinhar | `TN-4K7Q-9XM2-B3HD-PW6A` |

Datas são texto no formato `AAAA-MM-DD` (dia local do espaço) e horas são números inteiros de 7 a 21. Os instantes `createdAt` e `cancelledAt` são `timestamp` gravados com o horário do servidor. Nas reservas, as regras exigem `request.time`, então o relógio do aparelho não conta.

### `admins/{uid}`

Liga a conta do proprietário ao espaço dele. Nasce junto com o espaço e nunca muda.

| Campo | Tipo | Regra |
| --- | --- | --- |
| `venueId` | string | id do espaço criado na mesma operação, cujo `ownerUid` é este uid |

### `venues/{venueId}`

O espaço (arena).

| Campo | Tipo | Regra |
| --- | --- | --- |
| `name` | string | de 3 a 40 caracteres |
| `address` | string | até 80 caracteres (pode ficar vazio) |
| `ownerUid` | string | uid do dono; não muda |
| `published` | bool | nasce `false`; publicar exige e-mail confirmado |
| `createdAt` | timestamp | horário do servidor |

### `venues/{venueId}/courts/{courtId}`

As quadras do espaço.

| Campo | Tipo | Regra |
| --- | --- | --- |
| `name` | string | de 1 a 30 caracteres, sem repetir o nome de outra quadra do espaço |
| `surface` | string | `saibro`, `rapido` ou `grama` |
| `active` | bool | quadra desativada não aparece para o cliente e não aceita reserva |
| `order` | int | ordem de exibição |

### `venues/{venueId}/slots/{quadra_AAAAMMDD_HH}`

A **trava** de um horário reservado. Existe enquanto a reserva está ativa. É pública (o cliente vê o horário ocupado), mas não tem nome, telefone nem código.

| Campo | Tipo | Regra |
| --- | --- | --- |
| `courtId` | string | quadra ativa do espaço |
| `date` | string | `AAAA-MM-DD`, dentro da janela de reserva |
| `hour` | int | de 7 a 21 |
| `bookingHash` | string | SHA-256 do código da reserva (64 caracteres hexadecimais) |

### `venues/{venueId}/blocks/{quadra_AAAAMMDD_HH}`

Um horário **bloqueado** pelo proprietário. É público e não tem texto livre.

| Campo | Tipo | Regra |
| --- | --- | --- |
| `courtId` | string | quadra do espaço |
| `date` | string | `AAAA-MM-DD` |
| `hour` | int | de 7 a 21 |

### `venues/{venueId}/blockNotes/{quadra_AAAAMMDD_HH}`

O **motivo** de um bloqueio, num documento separado para que só o proprietário o leia. Só existe quando o motivo foi preenchido.

| Campo | Tipo | Regra |
| --- | --- | --- |
| `reason` | string | até 200 caracteres |

### `venues/{venueId}/clientDays/{telefone_AAAAMMDD_n}`

O **bilhete** de uma reserva ativa do cliente no dia. Só existem os ids terminados em `_1` e `_2`, e isso impõe o limite de 2 reservas ativas por dia. Some quando a reserva é cancelada.

| Campo | Tipo | Regra |
| --- | --- | --- |
| `phone` | string | DDD e número, 10 ou 11 dígitos |
| `date` | string | `AAAA-MM-DD` |
| `n` | int | 1 ou 2 |
| `bookingHash` | string | SHA-256 do código da reserva |

### `venues/{venueId}/proofs/{SHA-256 do código}`

A **prova**: documento privado (ninguém lê) que guarda o código. As regras de segurança a usam para ligar a trava, o bilhete e a reserva sem expor o código em documento público.

| Campo | Tipo | Regra |
| --- | --- | --- |
| `token` | string | o código da reserva; o id da prova é o SHA-256 dele |
| `courtId` | string | igual ao da reserva |
| `date` | string | igual ao da reserva |
| `hour` | int | igual ao da reserva |
| `phone` | string | igual ao telefone da reserva |
| `ticketId` | string | id do bilhete usado (`telefone_AAAAMMDD_1` ou `_2`) |

### `bookings/{código}`

A **reserva**. O id é o próprio código.

| Campo | Tipo | Regra |
| --- | --- | --- |
| `venueId` | string | espaço da reserva |
| `venueName` | string | cópia do nome do espaço no momento da reserva |
| `courtId` | string | quadra reservada |
| `courtName` | string | cópia do nome da quadra |
| `surface` | string | cópia do piso da quadra |
| `date` | string | `AAAA-MM-DD`, dentro da janela de reserva |
| `hour` | int | de 7 a 21 |
| `clientName` | string | nome completo, de 5 a 80 caracteres (o app exige nome e sobrenome) |
| `clientPhone` | string | DDD e número, 10 ou 11 dígitos, sem o 55 |
| `status` | string | `active` ou `cancelled` |
| `createdAt` | timestamp | horário do servidor |
| `cancelledAt` | timestamp | horário do servidor; só existe na reserva cancelada |

## 4. Integridade: como cada regra é garantida

| Regra | Como o modelo garante | Onde |
| --- | --- | --- |
| Sem duas reservas ativas no mesmo horário (RNF05) | a reserva cria a trava `slots/{quadra_data_hora}` na mesma transação; se a trava já existe, a transação falha. Dois pedidos ao mesmo tempo disputam o mesmo id, e só um grava | `createBooking` e regras de `slots` |
| Máximo de 2 reservas ativas por dia (RF06) | a reserva ocupa o bilhete `_1` ou `_2` do telefone no dia; sem bilhete livre, a reserva é recusada | `createBooking` e regras de `clientDays` |
| Bloqueio e reserva não ocupam o mesmo horário (RF14) | trava e bloqueio usam o mesmo id; a reserva exige que não exista bloqueio, e o bloqueio exige que não exista trava | regras de `slots` e `blocks` |
| Reserva só é concluída depois de gravada (RNF07) | os 4 documentos são gravados numa única transação; o ingresso só aparece depois que ela confirma | `createBooking` |
| Código impossível de adivinhar (RF07) | 16 caracteres de um alfabeto de 32 símbolos (80 bits), gerados com `Random.secure()`; os documentos públicos guardam só o SHA-256 | `BookingPolicy.generateCode` e `codeHash` |
| Cancelamento devolve o horário e o limite (RF09, RF22) | a reserva passa a `cancelled` e, na mesma transação, a trava, o bilhete e a prova são apagados; as regras só deixam apagá-los se a reserva ficar cancelada | `cancelBooking` e regras |
| Reserva nunca é apagada | as regras proíbem excluir `bookings`; a única alteração permitida é de `active` para `cancelled` | regras de `bookings` |
| Dados válidos antes de gravar (RNF04) | o app valida nome, telefone, horário e janela de dias; as regras conferem de novo tipos, tamanhos, campos permitidos e o horário do servidor | `BookingPolicy` e `firestore.rules` |
| Cada proprietário só mexe no próprio espaço (RF20, RNF03) | `admins/{uid}` aponta para o espaço; toda escrita de proprietário passa por `isOwnerOf(venueId)` | regras |
| Histórico estável | nome do espaço, nome e piso da quadra são copiados na reserva | `createBooking` |

## 5. Operações: o que é lido e gravado junto

| Operação | Quem | Lê | Grava |
| --- | --- | --- | --- |
| Criar conta e espaço | proprietário | `venues/{id}` (para achar um id livre) | `venues/{id}` e `admins/{uid}`, na mesma transação |
| Publicar ou editar o espaço | proprietário | - | `venues/{id}` (`published`, `name`, `address`) |
| Cadastrar, editar ou (des)ativar quadra | proprietário | `courts` (nomes repetidos) | `courts/{courtId}` |
| **Reservar** | cliente | espaço, quadra, trava, bloqueio, reserva com o mesmo código, bilhetes `_1` e `_2` | **4 documentos numa transação:** `slots`, `bookings`, `clientDays` e `proofs` |
| Consultar pelo código | cliente | `bookings/{código}` | - |
| **Cancelar** (cliente pelo código ou proprietário com o motivo) | cliente ou proprietário | a reserva e os bilhetes do dia | numa transação: `bookings` (`status` e `cancelledAt`); apaga `slots`, `clientDays` e `proofs` |
| Bloquear de 1 a 3 horas | proprietário | a trava de cada hora | `blocks` e, com motivo, `blockNotes` |
| Desbloquear | proprietário | - | apaga `blocks` e `blockNotes` |

O motivo do cancelamento feito pelo proprietário não é gravado no banco: ele vai para o cliente na mensagem do WhatsApp, que o próprio proprietário envia.

## 6. Consultas e índices

| Consulta | Usada em | Índice |
| --- | --- | --- |
| `venues` com `published == true` | escolha do espaço | automático (um campo) |
| `slots` e `blocks` com `date` entre dois dias | horários ocupados e bloqueados da semana | automático (um campo) |
| `bookings` com `venueId == X` e `date` entre dois dias | agenda, lista de reservas e relatório do proprietário | **composto** `venueId` + `date`, em `firestore.indexes.json` |
| `get` em `bookings/{código}` | Minhas reservas e ingresso | nenhum (leitura direta pelo id) |
| `get` em `clientDays/{id}` | conferir os bilhetes do dia | nenhum (não há listagem) |

## 7. Quem lê e quem grava

Resumo de `code/firestore.rules`. "Dono" é o proprietário autenticado cujo `admins/{uid}` aponta para o espaço.

| Coleção | Leitura | Criação | Alteração | Exclusão |
| --- | --- | --- | --- | --- |
| `admins` | o próprio usuário | o próprio usuário, junto com o espaço | nunca | nunca |
| `venues` | todos, se publicado; o dono, sempre | usuário autenticado, junto com o `admins`, não publicado | dono (nome, endereço e publicação) | nunca |
| `courts` | todos | dono | dono | dono |
| `slots` | todos | qualquer um, só junto com a prova, com a quadra ativa e sem bloqueio | nunca | só se a reserva ficar cancelada na mesma operação |
| `blocks` | todos | dono, se o horário não estiver reservado | dono | dono |
| `blockNotes` | dono | dono | dono | dono |
| `clientDays` | quem sabe o id (sem listagem) | qualquer um, só junto com a prova | nunca | só se a reserva ficar cancelada na mesma operação |
| `proofs` | ninguém | qualquer um, só junto com a reserva | nunca | só se a reserva ficar cancelada na mesma operação |
| `bookings` | quem tem o código; o dono lista as do espaço | qualquer um, com trava e bilhete na mesma operação | só de `active` para `cancelled` | nunca |

As regras são testadas por 55 testes em `code/tools/firestore_rules_test/rules.test.js`, incluindo dois pedidos ao mesmo tempo para o mesmo horário.

## 8. Exemplo completo de uma reserva

Ana Ribeiro, telefone (31) 98812-0001, reserva a Quadra Ouro da Arena Ouro Preto em 08/12/2026 às 18h. É a primeira reserva dela no dia. A transação grava estes 4 documentos:

```text
bookings/TN-4K7Q-9XM2-B3HD-PW6A
  venueId: "arena-ouro-preto"        venueName: "Arena Ouro Preto"
  courtId: "ouro"                    courtName: "Ouro"        surface: "saibro"
  date: "2026-12-08"                 hour: 18
  clientName: "Ana Ribeiro"          clientPhone: "31988120001"
  status: "active"                   createdAt: <horário do servidor>

venues/arena-ouro-preto/slots/ouro_20261208_18
  courtId: "ouro"   date: "2026-12-08"   hour: 18
  bookingHash: "8d096a4fd849324d05a92a7056bad5af0c667134559d73d9d2a7675f4ffc4258"

venues/arena-ouro-preto/clientDays/31988120001_20261208_1
  phone: "31988120001"   date: "2026-12-08"   n: 1
  bookingHash: "8d096a4fd849324d05a92a7056bad5af0c667134559d73d9d2a7675f4ffc4258"

venues/arena-ouro-preto/proofs/8d096a4fd849324d05a92a7056bad5af0c667134559d73d9d2a7675f4ffc4258
  token: "TN-4K7Q-9XM2-B3HD-PW6A"
  courtId: "ouro"   date: "2026-12-08"   hour: 18
  phone: "31988120001"   ticketId: "31988120001_20261208_1"
```

Se a reserva for cancelada, `bookings/TN-4K7Q-9XM2-B3HD-PW6A` passa a ter `status: "cancelled"` e `cancelledAt`, e os outros três documentos são apagados. O horário das 18h volta a ficar livre e Ana volta a ter 2 reservas disponíveis no dia.

## 9. Relação com os requisitos

| Requisito | Parte do modelo |
| --- | --- |
| RF01, RF03, RF12 | `courts` (`active`) e `slots` e `blocks` por data |
| RF04, RF05, RF07 | `bookings`, trava `slots` e código como id |
| RF06 | bilhetes `clientDays` (`_1` e `_2`) |
| RF08, RF09, RF22 | `get` e cancelamento em `bookings`, com a remoção da trava, do bilhete e da prova |
| RF10, RF20, RNF03 | Firebase Authentication, `admins` e `venues` (`ownerUid`, `published`) |
| RF11, RF13 | `courts` |
| RF14 | `blocks` e `blockNotes` |
| RF15 a RF19 | consulta de `bookings` por `venueId` e `date` (índice composto) e as cópias de nome e piso |
| RNF04 a RNF07 | seção 4 deste documento |

## 10. Como ver o banco

- **Banco local:** siga "Banco local com dados de exemplo" em [`code/README.md`](../../code/README.md). Depois do `seed`, as coleções aparecem em http://127.0.0.1:4000/firestore e mudam a cada reserva e cancelamento feitos no app.
- **Banco real:** console do Firebase, projeto `rali-4d19d`, menu Firestore Database (só para os membros do projeto).
