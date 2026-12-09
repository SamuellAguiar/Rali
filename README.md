# Rali

Sistema de reserva de quadras de tênis feito para o trabalho prático de CSI405 - Gerência de Projetos de Software (UFOP, 2026/2).

Integrantes: Samuell Carlos de Oliveira Aguiar (21.2.8025) e Gustavo Gomes Rolim (21.2.8031).

App publicado: https://rali-4d19d.web.app

Protótipo das telas (Figma): https://www.figma.com/design/pOu0OnIM41KlQf4kePX0GQ/Rali---Prot%C3%B3tipo?node-id=2-4&p=f&t=NJ40hS85Ovirs6uP-0

## Estrutura do repositório

```
.
├── code/    app em Flutter (web) com Firebase: código, testes e regras do Firestore
└── docs/    documentação entregue (PDFs), enunciado, fontes LaTeX e protótipo de design
```

## O sistema

O cliente escolhe o espaço, o dia e os horários livres de cada quadra e reserva horários de uma hora informando nome e telefone, sem criar conta. Cada cliente pode ter no máximo 2 reservas por dia. Depois ele consulta ou cancela a reserva pelo código, que também vai num QR Code e pode ser enviado pelo WhatsApp.

O proprietário cria a conta e o espaço, entra com e-mail e senha e administra o próprio espaço: cadastra e edita quadras, ativa e desativa, bloqueia horários, acompanha a agenda e as próximas reservas, cancela uma reserva explicando o motivo ao cliente pelo WhatsApp e gera o relatório de locações de um período.

O app funciona no celular e no computador: a partir de 900 px de largura o cliente vê as quadras lado a lado com o formulário da reserva, e o proprietário usa um menu lateral e uma agenda em grade.

Detalhes do app, de como rodar e dos testes estão em [code/README.md](code/README.md). Lá também está como abrir o app com um banco local já preenchido, para ver as coleções do Firestore mudando a cada reserva.

## Como testar

[docs/como-testar.md](docs/como-testar.md) mostra como rodar, em qualquer computador, os testes automáticos e o app com um banco local já preenchido, e traz um roteiro de teste que passa por todos os requisitos. Para só usar o app, basta abrir https://rali-4d19d.web.app.

## Documentação

| Documento | Versão | Arquivo |
| --- | --- | --- |
| Documento de Visão (com os requisitos) | 1.5 | [TP_GPS_Visao.pdf](docs/TP_GPS_Visao.pdf) |
| Estrutura Analítica do Projeto (EAP) | 1.3 | [TP_GPS_EAP.pdf](docs/TP_GPS_EAP.pdf) |
| Documento de Tempo (cronograma) | 1.6 | [TP_GPS_Tempo.pdf](docs/TP_GPS_Tempo.pdf) |
| Documento de Riscos | 1.5 | [TP_GPS_Risco.pdf](docs/TP_GPS_Risco.pdf) |
| Plano de Gerenciamento da Qualidade | 1.4 | [TP_GPS_Qualidade.pdf](docs/TP_GPS_Qualidade.pdf) |
| Documento de Custos | 1.4 | [TP_GPS_Custos.pdf](docs/TP_GPS_Custos.pdf) |
| Relatório consolidado | 1.4 | [TP_GPS_Relatorio_Consolidado.pdf](docs/TP_GPS_Relatorio_Consolidado.pdf) |

Também em `docs/`:

- [enunciado do trabalho](docs/enunciado_tp_csi405_2026_2.pdf);
- [rastreabilidade.md](docs/rastreabilidade.md): requisito, onde está no código e qual teste cobre;
- [como-testar.md](docs/como-testar.md): como testar o sistema inteiro na sua máquina;
- [prototipo/](docs/prototipo/README.md): link do protótipo no Figma, imagens das telas e guia de design;
- [modelagem/](docs/modelagem/README.md): modelagem do banco de dados (modelo conceitual, coleções do Firestore, integridade e regras de acesso);
- [apresentacao/](docs/apresentacao): slides da apresentação do trabalho, em PowerPoint e PDF;
- [latex/](docs/latex): fontes dos PDFs (`bash docs/latex/build.sh`, precisa de `pdflatex`).
