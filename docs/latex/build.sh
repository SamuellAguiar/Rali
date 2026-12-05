#!/usr/bin/env bash
# Gera os PDFs de docs/ e os diagramas de docs/modelagem/ a partir dos fontes
# LaTeX desta pasta.
# Uso: bash docs/latex/build.sh  (precisa do pdflatex)
set -euo pipefail

cd "$(dirname "$0")"
mkdir -p build

compilar() {
  for _ in 1 2; do
    pdflatex -interaction=nonstopmode -halt-on-error --enable-installer \
      -output-directory=build -jobname="$2" "$1.tex" > "build/$2.log.txt" 2>&1 \
      || { echo "Erro ao compilar $1 (veja build/$2.log.txt)"; tail -30 "build/$2.log.txt"; exit 1; }
  done
  cp "build/$2.pdf" "../$2.pdf"
  echo "ok  ../$2.pdf"
}

compilar visao TP_GPS_Visao
compilar eap TP_GPS_EAP
compilar tempo TP_GPS_Tempo
compilar risco TP_GPS_Risco
compilar qualidade TP_GPS_Qualidade
compilar custos TP_GPS_Custos
compilar consolidado TP_GPS_Relatorio_Consolidado

# Diagramas da modelagem do banco de dados (docs/modelagem/). O pdftoppm vem
# com o MiKTeX e com o poppler-utils.
pdflatex -interaction=nonstopmode -halt-on-error --enable-installer \
  -output-directory=build modelagem-diagramas.tex > build/modelagem-diagramas.log.txt 2>&1 \
  || { echo "Erro ao compilar modelagem-diagramas (veja build/modelagem-diagramas.log.txt)"; exit 1; }
mkdir -p ../modelagem
cp build/modelagem-diagramas.pdf ../modelagem/diagramas.pdf
pdftoppm -png -r 150 build/modelagem-diagramas.pdf build/diagrama
cp build/diagrama-1.png ../modelagem/modelo-conceitual.png
cp build/diagrama-2.png ../modelagem/modelo-firestore.png
echo "ok  ../modelagem/ (diagramas.pdf, modelo-conceitual.png, modelo-firestore.png)"

rm -rf build
