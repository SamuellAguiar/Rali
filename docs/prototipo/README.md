# Protótipo das telas

O protótipo do Rali está no Figma: https://www.figma.com/design/pOu0OnIM41KlQf4kePX0GQ/Rali---Prot%C3%B3tipo?node-id=2-4&p=f&t=NJ40hS85Ovirs6uP-0

Ele foi feito na atividade P3 do cronograma e atualizado na mudança SM02, que encurtou o fluxo de reserva e criou as telas para computador, e na mudança SM03, que trouxe o cancelamento pelo proprietário. Em 05/12/2026 ganhou também as animações do app (abertura, sombra da hora escolhida, carimbos e rodo). As telas seguem o app em `code/`: mesmas cores, fontes, textos e fluxos.

## Como abrir

O arquivo tem 3 páginas:

- **Capa:** nome do projeto, autoria e como navegar.
- **Telas:** 20 telas em 4 seções (cliente no celular, cliente no computador, proprietário no celular e proprietário no computador).
- **Componentes:** botões, horários, campos, abas, marca, quadra, QR Code, carimbo e rodo, além das cores e dos estilos de texto.

Para navegar, abra a página Telas, inicie a apresentação do protótipo e escolha um dos 4 fluxos: Cliente no celular, Cliente no computador, Proprietário no celular ou Proprietário no computador. Os horários, botões e abas levam às próximas telas, como no app.

## Telas do cliente

![Telas do cliente no celular](imagens/cliente-celular.png)

![Telas do cliente no computador](imagens/cliente-computador.png)

| Tela | O que mostra | Para onde leva |
| --- | --- | --- |
| 0. Abertura | a quadra de saibro vista de cima, a marca "Rali" com a sombra e "Escolha a hora pela sombra." | um toque, ou 2,6 segundos, leva à tela 1 |
| 1. Reservar | espaço, dias, o cartaz de cada quadra (o piso visto de cima, com a sombra da rede) e os horários livres e ocupados (hachurados) | tocar em 15h na Quadra Ouro leva à tela 2 |
| 2. Horários escolhidos | 15h e 17h escolhidos, o cartaz da Quadra Ouro com "17:00 com luz natural" e a barra com "Continuar" | "Continuar" abre a tela 3 |
| 3. Seus dados | horários escolhidos, nome e telefone | "Confirmar 2 reservas" leva à tela 4 |
| 4. Ingresso | o carimbo "Dentro.", os dados, o código e o QR Code de cada reserva e o botão do WhatsApp | "Ver em minhas reservas" leva à tela 5 |
| 5. Minhas reservas | consulta pelo código | "Cancelar reserva" abre a tela 6 |
| 6. Cancelar reserva | pedido de confirmação com o rodo | arrastar o rodo leva à tela 7; "Voltar" volta à 5 |
| 7. Reserva cancelada | o carimbo "Fora." e a reserva com a etiqueta "Cancelada" | "Fazer nova reserva" volta à tela 1 |
| 1. Reservar (computador) | quadras lado a lado, com "17:00" no cartaz da Quadra Ouro, e o formulário fixo à direita | "Confirmar 2 reservas" leva ao ingresso |
| 2. Ingresso (computador) | o carimbo "Dentro." e os dois ingressos numa coluna central | "Fazer outra reserva" volta à reserva |

## Telas do proprietário

![Telas do proprietário no celular](imagens/proprietario-celular.png)

![Telas do proprietário no computador](imagens/proprietario-computador.png)

| Tela | O que mostra | Para onde leva |
| --- | --- | --- |
| 1. Entrar | e-mail, senha e os links de recuperar senha e criar o espaço | "Entrar" leva à agenda |
| 2. Agenda | resumo do dia, próximas reservas, os 7 dias e as horas de cada quadra | tocar na reserva das 14h abre a tela 3; abas Reservas e Quadras |
| 3. Ficha da reserva | cliente, telefone, código e status da reserva, com os botões de copiar o telefone, enviar a confirmação e cancelar | "Cancelar reserva" leva à tela 4; o "x" volta à agenda |
| 4. Cancelar com motivo | o campo do motivo, "Confirmar cancelamento" e "Voltar" (mudança SM03) | "Confirmar cancelamento" leva à tela 5; "Voltar" volta à 3 |
| 5. Reserva cancelada | "Reserva cancelada." e o botão que abre o WhatsApp do cliente com o motivo | o "x" volta à agenda |
| 6. Reservas | busca, filtros por status, período e quadra, relatório e lista por dia | abas Agenda e Quadras |
| 7. Quadras | dados do espaço, link para os clientes, quadras com a chave de ativar e o botão de cadastrar | abas Agenda e Reservas |
| 1. Agenda (computador) | grade de horas x quadras, com reservas, horários livres e um horário bloqueado | menu lateral |
| 2. Reservas (computador) | filtros e relatório à esquerda, lista por dia à direita, com as canceladas | menu lateral |
| 3. Quadras (computador) | espaço à esquerda, quadras à direita | menu lateral |

## Componentes

| Componente | Variantes |
| --- | --- |
| Botão | Primário, Destaque, Secundário, Perigo, Claro (área do proprietário) e Escuro |
| Horário | Livre (contorno), Ocupado (riscado e hachurado, "na sombra") e Escolhido (azul) |
| Dia | Selecionado e Normal |
| Campo | Claro e Escuro |
| Cabeçalho da quadra | Saibro, Rápido e Grama, com a quadra vista de cima e a sombra da rede; a opção "Hora escolhida" mostra o numeral da hora e a luz (natural ou refletores) |
| Abas do cliente | Reservar e Minhas reservas ativas |
| Abas do proprietário | Agenda, Reservas e Quadras ativas |
| Marca | Claro e Escuro |
| Quadra vista de cima | usada no ingresso, na entrada do proprietário e na capa |
| QR Code do ingresso | um por código; o QR é real e aponta para o endereço do ingresso |
| Carimbo | "Dentro." (ingresso) e "Fora." (reserva cancelada) |
| Rodo | a confirmação do cancelamento: arrastar o cabo pela trilha |

Botões, horários e cartões têm o canto inferior direito cortado, como no app. As cores ficam nas variáveis "Rali" e os textos em 11 estilos (Título e Texto).

## O que mudou nas telas com a SM02

Na mudança SM02 (03/12/2026) o fluxo ficou mais curto e o app ganhou um layout para computador. A identidade (cores, fontes, canto cortado e a quadra vista de cima) continuou a mesma.

| Antes | Depois |
| --- | --- |
| Abertura antes de reservar | o app abre direto na escolha do espaço (ou no único espaço); a abertura virou uma animação curta por cima, que some sozinha |
| Cartazes em carrossel e régua de arrastar até a hora | um cartão por quadra com todos os horários do dia; um toque escolhe ou desfaz. O cartaz da quadra continua com o sol percorrendo o dia e a sombra indo até a hora escolhida |
| "Marcar" e depois "Continuar" na folha da quadra | no computador o formulário fica ao lado da grade; no celular uma barra mostra os escolhidos e o botão "Continuar" |
| Carimbos "Dentro." e "Fora." | os carimbos continuam, junto com "Reserva confirmada." e a etiqueta "Cancelada" |
| Arrastar o rodo para cancelar | botão "Cancelar reserva" com confirmação; a confirmação é passar o rodo |
| Relógio de sol com um arco por hora | agenda: lista de horas por quadra no celular e grade horas x quadras no computador, com as próximas reservas do dia |
| Coluna de celular em qualquer tela | a partir de 900 px: abas no topo para o cliente, menu lateral para o proprietário, janelas no lugar das folhas |

## Cores

Definidas em `code/lib/app/theme/rali_colors.dart` e, no Figma, nas variáveis "Rali".

| Token no código | Variável no Figma | Hex | Uso |
| --- | --- | --- | --- |
| `RaliColors.cal` / `cal2` | `cor/cal` / `cor/cal2` | `#ECECE6` / `#DDDDD4` | fundo do cliente; campos, dias e horários ocupados |
| `RaliColors.ferro` / `ferro2` / `ferro3` | `cor/ferro` / `cor/ferro2` / `cor/ferro3` | `#17191F` / `#21252D` / `#30353F` | texto e fundo da área do proprietário |
| `RaliColors.giz` | `cor/giz` | `#F4F1E8` | linhas da quadra, cartões e texto sobre fundo escuro |
| `RaliColors.sinal` | `cor/sinal` | `#2257D6` | horário escolhido, botão "Continuar" e foco |
| `RaliColors.perigo` | `cor/perigo` | `#A6261C` | cancelar |
| `colorScheme.error` do tema escuro (`app_theme.dart`) | `cor/perigo-noite` | `#FF8A80` | cancelar na área do proprietário, sobre o fundo escuro |
| `RaliColors.textoSuave` / `textoNoite` | `cor/texto-suave` / `cor/texto-noite` | `#4A4E57` / `#B9BDC6` | texto secundário (contraste de pelo menos 4,5:1) |
| `RaliPisos.ouro` | `piso/ouro` | `#D8703A` (sombra `#9C4219`) | quadra Ouro, saibro |
| `RaliPisos.pedraSabao` | `piso/pedra-sabao` | `#86A6A0` (sombra `#4E6E69`) | quadra Pedra-sabão, piso rápido |
| `RaliPisos.itacolomi` | `piso/itacolomi` | `#A3B04A` (sombra `#66731F`) | quadra Itacolomi, grama sintética |

O estado de um horário não depende só da cor: livre tem contorno, ocupado é riscado e escolhido é preenchido.

## Tipografia

- Títulos, números e botões: Anybody (fonte variável com eixo de largura `wdth`, usado entre 106 e 150).
- Texto: Hanken Grotesk, 16 px no corpo.

As duas têm licença OFL e ficam em `code/assets/fonts/`. A Anybody não tem o caractere de seta, então o app usa `Icons.arrow_forward`.

## Animações no app

Os tempos e curvas ficam em `code/lib/app/theme/rali_motion.dart`. Com a opção de reduzir movimento do sistema ligada, as telas mostram o estado final sem animar e a abertura não aparece.

As animações da identidade (abertura, sol, sombra, carimbos e rodo) saíram na SM02 e voltaram em 05/12/2026 sem alongar o fluxo: nenhuma delas é um passo a mais para reservar ou cancelar.

| Animação | Onde | Implementação |
| --- | --- | --- |
| Abertura: o sol percorre a quadra e a sombra da marca gira | ao abrir o app em `/` ou na página de um espaço; some em menos de 3 s e um toque ou tecla pula | `IntroGate` (`intro_overlay.dart`) |
| Sol percorrendo o dia na quadra vista de cima, uma vez ao abrir, até a hora de agora (depois ele para, para o app não ficar redesenhando a tela à toa) | cartaz de cada quadra | `SunSweep` (`sun.dart`) |
| Sombra da rede indo até a hora escolhida (ou sob o mouse) e o numeral da hora esticando com a sombra | cartaz de cada quadra | `_CourtPoster` (`home_page.dart`), `Sun.numeralWidth` |
| Sombra da marca acompanhando o sol | topo da tela do cliente | `SunSweep` com `RaliWordmark` |
| Hora ocupada hachurada ("na sombra") e cor deslizando para o azul ao escolher | horários | `_HourChip` (`home_page.dart`) |
| Aba ativa deslizando | abas do celular | `ShadowTabBar` |
| Bola caindo e deixando a marca no piso | ingresso | `SunCourtPainter(ball: t)` |
| Carimbo "Dentro." batendo na tela | ingresso | `CallStamp` (`call_stamp.dart`) |
| Rodo passando pela trilha (volta se soltar antes do fim) | confirmação do cancelamento | `RodoSlider` (`rodo_slider.dart`) |
| Carimbo "Fora." | reserva cancelada em Minhas reservas | `CallStamp` |
| Chave liga/desliga | quadras do proprietário | `SunSwitch` |

## Rotas do app

| Tela | Rota | Arquivo |
| --- | --- | --- |
| Escolha do espaço | `/` | `venues_page.dart` |
| Reservar (dias, quadras, horários e dados) | `/e/:espaco` | `home_page.dart`, `booking_form.dart` |
| Ingresso | `/e/:espaco/reserva/:codigos` | `ticket_page.dart`, `ticket_card.dart` |
| Minhas reservas | `/e/:espaco/consultar?codigo=` | `booking_lookup_page.dart` |
| Entrar / criar espaço | `/admin/login`, `/admin/cadastro` | `admin_login_page.dart`, `admin_signup_page.dart` |
| Agenda | `/admin` | `admin_day_page.dart` |
| Reservas | `/admin/reservas` | `admin_bookings_page.dart` |
| Quadras | `/admin/quadras` | `admin_courts_page.dart` |

O formulário de dados no celular e as ações do proprietário abrem em folhas (no computador, em janelas), sem rota própria.

## Dados de exemplo

São fictícios: o espaço Arena Ouro Preto (Rua do Bosque, 240, Ouro Preto/MG), as quadras Ouro, Pedra-sabão e Itacolomi, os clientes e o e-mail `dono@rali.app`. São os mesmos do banco local (`code/tools/seed/seed.mjs`), mais as reservas feitas no próprio fluxo. O projeto não define preços, então eles não aparecem.

## Limitações

- O protótipo não acessa o banco: os dados e o dia (sexta, 4 de dezembro, 13h53) são fixos.
- As animações aparecem no estado final: o sol parado, a sombra já na hora escolhida e os carimbos já assentados. No app, elas se movem.
- O cancelamento pelo proprietário está só nas telas de celular; no computador, as mesmas etapas abrem numa janela no centro da tela.
- Os campos mostram valores já preenchidos; não dá para digitar.
- Os QR Codes são reais e apontam para o endereço do ingresso, mas as reservas do protótipo não existem no banco publicado.
