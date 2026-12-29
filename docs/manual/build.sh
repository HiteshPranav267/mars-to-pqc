#!/usr/bin/env bash
# Builds docs/Mars_to_PQC_Manual.pdf. Works in Git Bash on Windows and in Linux.
#   bash docs/manual/build.sh          the book only
#   bash docs/manual/build.sh all      take the screenshots again first
# Needs Typst 0.15, Rust, and the fonts Latin Modern and TeX Gyre as .otf files. They come with
# every TeX system. FONTS is the folder that has lm/ and tex-gyre/ in it.
set -euo pipefail
cd "$(dirname "$0")"
FONTS=${FONTS:-${LOCALAPPDATA:-}/Programs/MiKTeX/fonts/opentype/public}

(cd ../../model && cargo run -q --release --bin manual_pictures)
if [[ ${1:-} == all ]]; then
    (cd ../../model && cargo run -q --bin build_ui)
    PYTHONUTF8=1 python screenshots.py
fi
typst compile --root .. --font-path "$FONTS/lm" --font-path "$FONTS/tex-gyre" manual.typ ../Mars_to_PQC_Manual.pdf
typst compile --root .. --font-path "$FONTS/lm" --font-path "$FONTS/tex-gyre" --pages 1 --ppi 110 manual.typ cover.png
echo "wrote docs/Mars_to_PQC_Manual.pdf"
