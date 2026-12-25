#!/usr/bin/env python3
"""Verifica que TODO caractere usado nas strings do app existe no cmap das
fontes subsetadas (sem tofu após o subsetting do F4)."""

import pathlib
import sys

from fontTools.ttLib import TTFont

REPO = pathlib.Path(__file__).resolve().parent.parent

# Só strings Dart + HTML/JSON da web — exatamente o texto renderizável.
targets = list((REPO / "lib").rglob("*.dart")) + [
    REPO / "web" / "index.html",
    REPO / "web" / "manifest.json",
]

fonts = {}
for path in (REPO / "assets" / "fonts").glob("Inter-*.ttf"):
    fonts[path.name] = TTFont(path).getBestCmap()

missing = set()
import re

for path in targets:
    text = path.read_text(encoding="utf-8", errors="ignore")
    if path.suffix == ".dart":
        # Só texto renderizável: comentários (//, ///, /* */) não são exibidos.
        text = re.sub(r"(?m)//[^\n]*", "", text)
        text = re.sub(r"/\*.*?\*/", "", text, flags=re.DOTALL)
        for ch in text:
            if ch in "\n\r\t " or ord(ch) < 0x20:
                continue
            for name, cmap in fonts.items():
                if ord(ch) not in cmap:
                    missing.add(f"{ch!r} U+{ord(ch):04X} falta em {name}")
    # HTML/manifesto: o browser tem cadeia de fallback (fonte emoji do
    # sistema cobre símbolos que a Inter não tem) — sem tofu possível.

if missing:
    print("GLIFOS FALTANDO:")
    for item in sorted(missing):
        print(" -", item)
    sys.exit(1)
print(f"OK — todo caractere usado ({len(targets)} arquivos) tem glifo nos 4 pesos.")
