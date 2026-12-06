# Rastreabilidade: requisitos x app

Liga cada requisito do enunciado (`enunciado_tp_csi405_2026_2.pdf`) e do Documento de Visão v1.5 ao lugar no código (`code/`) e ao teste que o cobre. Os requisitos da Visão estão numerados de RF01 a RF22 e de RNF01 a RNF08.

A modelagem do banco (coleções, campos, integridade e regras de acesso) está em `docs/modelagem/`. Os testes do app ficam em `code/test/` e os das regras do Firestore em `code/tools/firestore_rules_test/rules.test.js`. Conferência de 05/12/2026: 158 testes do app e 55 das regras passam, com 93,1% das linhas cobertas.

## 1. Enunciado

| Enunciado | Situação | Onde no app | Teste |
| --- | --- | --- | --- |
| Aplicação web em Flutter | Atende | `code/` (Flutter web, publicado no Firebase Hosting) | CI: `flutter build web` |
| Cliente consulta quadras e horários disponíveis | Atende | `home_page.dart` (grade de horários por quadra e dia) | `booking_flow_test.dart` |
| Reserva de um horário de 1 hora | Atende | `BookingRules.slotDuration`, `booking_form.dart`, `confirm_booking.dart` | `booking_flow_test.dart`, `firestore_booking_repository_test.dart` |
| No máximo 2 horários por dia | Atende | `BookingDraft.toggle` e transação com `clientDays/{telefone_data_1}` e `_2` | `booking_flow_test.dart`, `rules.test.js` |
| Reserva sem conta nem login | Atende | rotas do cliente são públicas | `widget_test.dart` |
| Nome completo e telefone | Atende | `BookingPolicy.validateClient` e `firestore.rules` | `booking_policy_test.dart`, `rules.test.js` |
| Proprietário faz login | Atende | `/admin/login`; só entra quem tem `admins/{uid}` | `widget_test.dart`, `firebase_auth_repository_test.dart`, `rules.test.js` |
| Cadastra e gerencia as quadras | Atende | `admin_courts_page.dart` (cadastrar, editar, ativar/desativar) | `admin_flow_test.dart` |
| Disponibiliza as quadras para agendamento | Atende | quadra ativa ou desativada | `admin_flow_test.dart` |
| Consulta os agendamentos | Atende | `admin_bookings_page.dart`, agenda em `admin_day_page.dart` | `admin_flow_test.dart`, `bookings_view_test.dart` |
| Relatório das locações de um período, com os clientes identificados | Atende | `admin_bookings_page.dart` (período livre e relatório), `booking_report.dart` (totais, clientes, por quadra, CSV) | `admin_flow_test.dart`, `booking_report_test.dart` |
| Decisões extras registradas como premissas | Atende | Visão v1.5, seção 3.2 (inclui as mudanças SM01, SM02 e SM03) | - |
| Visão, requisitos, EAP, cronograma, riscos, qualidade e custos | Atende | `docs/TP_GPS_*.pdf`, fontes em `docs/latex/` | - |
| Habilidades interpessoais, comunicações e partes interessadas | Atende | partes interessadas na Visão v1.5 (seção 2.3); plano de comunicações, organização da equipe, conflitos e confiança no Relatório Consolidado v1.3 | - |
| Relatório consolidado com introdução, conclusão e link do repositório | Atende | `docs/TP_GPS_Relatorio_Consolidado.pdf` | - |

## 2. Documento de Visão

### Requisitos funcionais

| Requisito | Situação | Onde no app |
| --- | --- | --- |
| RF01: cliente visualiza as quadras disponíveis | Atende | `home_page.dart`; quadras desativadas não aparecem |
| RF02: rota pública e rota privada | Atende | `/admin/**` redireciona para o login (`app_router.dart`) |
| RF03: cliente escolhe a data e vê os horários de cada quadra | Atende | seletor dos 7 dias e um cartão por quadra com os horários |
| RF04: reserva de 1 hora com nome completo e telefone | Atende | `booking_form.dart` |
| RF05: confere se a quadra continua livre antes de concluir | Atende | transação em `firestore_booking_repository.dart`; a trava em `slots/` recusa o segundo pedido |
| RF06: impede mais de 2 agendamentos do mesmo cliente no dia | Atende | mesmo cliente = mesmo telefone, no mesmo espaço |
| RF07: gera código único | Atende | `BookingPolicy.generateCode`, `TN-XXXX-XXXX-XXXX-XXXX` |
| RF08: consulta pelo código | Atende | `booking_lookup_page.dart` (`/e/:espaco/consultar`) |
| RF09: cliente cancela pelo código | Atende | botão "Cancelar reserva" com confirmação; libera o horário e o limite do dia |
| RF10: login do proprietário | Atende | `admin_login_page.dart`, `auth_repository.dart` |
| RF11: cadastra quadras | Atende | `admin_courts_page.dart` |
| RF12: ativa e desativa quadras | Atende | `admin_courts_page.dart` |
| RF13: altera o nome e o piso de uma quadra | Atende | `admin_courts_page.dart` |
| RF14: bloqueia horários de uma quadra | Atende | agenda, `admin_sheets.dart`; 1 a 3 horas, motivo opcional, não bloqueia horário reservado |
| RF15: visualiza os agendamentos | Atende | `admin_bookings_page.dart` e agenda |
| RF16: filtra por período, quadra, cliente e status | Atende | `admin_bookings_page.dart`; inclui período livre (de/até) |
| RF17: mostra cliente, telefone, quadra, data, horário, código e status | Atende | lista de reservas e ficha da reserva (`admin_sheets.dart`) |
| RF18: resumo com reservas do dia, próximas reservas e utilização | Atende | `admin_day_page.dart`: números do dia, "Próximas reservas" e utilização (reservados / horários não bloqueados, só quadras ativas) |
| RF19: relatório de locações de um período, com os clientes | Atende | `admin_bookings_page.dart`, `booking_report.dart` |
| RF20: proprietário cria conta e espaço, publica e administra só o seu | Atende | `admin_signup_page.dart`, `auth_repository.dart`, `lib/features/venue/`, `isOwnerOf` em `firestore.rules` |
| RF21: ingresso com código e QR Code e envio pelo WhatsApp | Atende | `ticket_page.dart`, `ticket_card.dart`, `whatsapp_button.dart`, `booking_share.dart` |
| RF22: proprietário cancela a reserva e envia o motivo ao cliente pelo WhatsApp | Atende | ficha da reserva em `admin_sheets.dart` (motivo obrigatório, cancelamento e botão do WhatsApp); mensagem em `BookingShare.cancellationText` (`booking_share.dart`); o cancelamento é o mesmo do cliente (`cancelBooking`) |

Testes por requisito: RF01 a RF09 em `booking_flow_test.dart` e `firestore_booking_repository_test.dart`; RF10 a RF19 em `admin_flow_test.dart`, `bookings_view_test.dart`, `booking_report_test.dart` e `widget_test.dart`; RF20 em `venue_flow_test.dart` e `firebase_auth_repository_test.dart`; RF21 em `share_flow_test.dart` e `booking_share_test.dart`; RF22 em `admin_flow_test.dart` e `booking_share_test.dart`. As regras de RF05, RF06, RF14, RF17 e RF20 também em `rules.test.js`.

### Cenários de teste e requisitos não funcionais

| Item | Situação | Evidência |
| --- | --- | --- |
| Cenário 1: reserva registrada com código | Atende | `booking_flow_test.dart` |
| Cenário 2: horário já reservado é recusado com aviso | Atende | `booking_flow_test.dart`, `rules.test.js` (inclui dois pedidos ao mesmo tempo) |
| Cenário 3: terceiro agendamento no dia é recusado com aviso | Atende | `booking_flow_test.dart`, `rules.test.js` |
| Cenário 4: relatório só com as locações do período, com os clientes | Atende | `admin_flow_test.dart`, `booking_report_test.dart` |
| Cenário 5: proprietário cancela com o motivo, libera o horário e abre o WhatsApp do cliente | Atende | `admin_flow_test.dart` ("o proprietário cancela com o motivo e avisa o cliente pelo WhatsApp") |
| RNF01: interface simples, sem treinamento | Atende | 3 passos no computador e 4 no celular (horário, continuar, dados, ingresso) |
| RNF02: responsiva, primeiro para celular, com layout para tablet e computador | Atende | `responsive.dart`, `client_shell.dart`, `admin_shell.dart`; `responsive_test.dart` nas larguras 390, 820 e 1440 px |
| RNF03: funções administrativas só para quem está logado | Atende | redirecionamento no roteador e `isOwnerOf` em `firestore.rules` |
| RNF04: dados validados antes de gravar | Atende | `BookingPolicy` no app e validações nas regras |
| RNF05: sem duas reservas ativas no mesmo horário | Atende | trava `slots/{quadra_data_hora}` na mesma transação |
| RNF06: dados continuam após fechar o app | Atende | Firestore |
| RNF07: reserva só concluída depois de gravada | Atende | o ingresso só aparece depois que a transação confirma |
| RNF08: mesmos componentes, tipografia e mensagens | Atende | tema único em `lib/app/theme/` e `app_theme_test.dart`; animações com os tempos de `rali_motion.dart`, que respeitam "reduzir movimento" (`animations_test.dart`) |

## 3. Mudanças aprovadas

Registradas no Documento de Tempo (seção 6.2), na EAP (seção 7.1) e no Documento de Custos (seção 5.1).

| Mudança | O que entrou no app | Teste |
| --- | --- | --- |
| SM01 (02/11/2026): vários proprietários, QR Code, WhatsApp, reservas por dia | `lib/features/venue/`, `admin_signup_page.dart`, `booking_share.dart`, `whatsapp_button.dart`, `ticket_card.dart`, agrupamento por dia em `admin_bookings_page.dart`, índice `venueId` + `date` | `venue_flow_test.dart`, `share_flow_test.dart`, `bookings_view_test.dart`, `watch_bookings_test.dart`, `rules.test.js` |
| SM02 (03/12/2026): layout para computador e fluxo mais simples | `responsive.dart`; grade de horários e formulário em `home_page.dart` e `booking_form.dart`; cancelamento por botão em `booking_lookup_page.dart`; menu lateral em `admin_shell.dart`; agenda em grade em `admin_day_page.dart`; janelas no lugar das folhas em `admin_sheets.dart` | `booking_flow_test.dart`, `responsive_test.dart`, `admin_flow_test.dart` |
| SM03 (05/12/2026): cancelamento pelo proprietário com o motivo enviado pelo WhatsApp | ficha da reserva em `admin_sheets.dart`; `cancellationText` em `booking_share.dart`; texto livre no `whatsapp_button.dart` | `admin_flow_test.dart`, `booking_share_test.dart` |

## 4. Segurança

Revisão feita em 02/11/2026 nas regras do Firestore e na configuração do Hosting.

| Problema | Correção | Teste |
| --- | --- | --- |
| O código da reserva ficava na trava pública e permitia ler nome e telefone e cancelar sem login | código de 80 bits; a trava guarda só o SHA-256; `proofs/{hash}` privado liga trava, limite diário e reserva | `rules.test.js`, `booking_policy_test.dart`, `firestore_booking_repository_test.dart` |
| O contador diário podia ser alterado por qualquer um | dois documentos por telefone e dia, criados e apagados junto com a reserva | `rules.test.js` |
| Campos da reserva sem validação (`courtName`, `surface`, `createdAt`, data) | as regras conferem a quadra, o horário do servidor e a janela de dias | `rules.test.js` |
| Motivo do bloqueio público | vai para `blockNotes`, que só o proprietário lê | `rules.test.js`, `admin_flow_test.dart` |
| Espaço recém-criado aparecia na lista pública | o espaço nasce não publicado e só é publicado com e-mail confirmado | `rules.test.js`, `venue_flow_test.dart` |
| Página podia ser aberta dentro de outro site | `X-Frame-Options`, `frame-ancestors`, `nosniff`, `Referrer-Policy` e `Permissions-Policy` no `firebase.json` | conferido no site publicado em 05/12/2026: os cabeçalhos estão ativos |
| Acesso automatizado à API com a chave web | App Check opcional (`--dart-define=RECAPTCHA_SITE_KEY`) | configuração no console |
| Permissões do CI | `permissions: contents: read`, ações fixadas por hash e `firebase-tools` com versão fixa | `.github/workflows/ci.yml` |

## 5. Versões dos documentos

| Documento | Versão | O que mudou na última versão |
| --- | --- | --- |
| Visão | 1.5 | partes interessadas (seção 2.3) |
| EAP | 1.3 | comunicação e partes interessadas no pacote 1.1.7 |
| Tempo | 1.5 | situação das atividades depois da publicação da versão final |
| Riscos | 1.4 | R1 medido no site publicado |
| Qualidade | 1.3 | Q10 medido no site publicado, Q13 atingida e Q14 não medida (horas não apontadas) |
| Custos | 1.4 | WhatsApp na lista de ferramentas; orçamento total inalterado (R$ 9.460,00) |
| Relatório consolidado | 1.3 | comunicação, partes interessadas e equipe; duas lições novas |
