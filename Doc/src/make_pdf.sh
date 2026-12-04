#!/bin/sh
# make_pdf.sh : the white papers, A4 portrait (mmRISC-2's Doc/src/make_pdf.sh for mmRISC-3)
#   WhitePaper_mmRISC-3.html   -> ../20261204_WhitePaper_mmRISC-3.pdf    (English)
#   WhitePaper_mmRISC-3_J.html -> ../20261204_WhitePaper_mmRISC-3_J.pdf  (Japanese)
# Needs Google Chrome (headless) and the Noto Sans / Noto Sans CJK JP fonts.
# figs.py writes the figures in both languages (figs/*_en.svg, figs/*.svg).
cd "$(dirname "$0")"
python3 figs.py || exit 1
for v in "" _J; do
    [ -f WhitePaper_mmRISC-3$v.html ] || continue
    google-chrome --headless=new --disable-gpu --no-sandbox --no-pdf-header-footer \
        --virtual-time-budget=10000 \
        --print-to-pdf=../20261204_WhitePaper_mmRISC-3$v.pdf "file://$PWD/WhitePaper_mmRISC-3$v.html"
done
