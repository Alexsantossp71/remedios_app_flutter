#!/usr/bin/env python3
"""Subsetting das fontes Inter do app (achado F4 da avaliação de 25/12/2026).

O primeiro carregamento web transferia 792 KB de 4 pesos da Inter porque os
TTF completos (~411-421 KB cada) cobrem centenas de glifos que o app nunca
usa. Este script:

1. Coleta TODOS os caracteres que aparecem nas strings do app (lib/**/*.dart,
   web/index.html, web/manifest.json) — nada é chutado;
2. Adiciona margem de segurança: Latin-1 completo (acentos pt-BR + símbolos
   como × ÷ ° ·), pontuação Unicode comum (– — ‘ ’ “ ” • …), sinal de menos
   (− U+2212) e ASCII completo;
3. Roda pyftsubset (fonttools) sobre cada peso Inter, gravando em um
   temp e trocando o arquivo só no fim (nunca deixa TTF parcial).

Uso: python3 scripts/subset_fonts.py
"""

import pathlib
import re
import subprocess
import sys
import tempfile

REPO = pathlib.Path(__file__).resolve().parent.parent
FONTS_DIR = REPO / "assets" / "fonts"
WEIGHTS = [
    "Inter-Regular.ttf",
    "Inter-SemiBold.ttf",
    "Inter-Bold.ttf",
    "Inter-ExtraBold.ttf",
]

# Raízes que contêm TODO texto exibido ao usuário (strings Dart, HTML do
# shell web, manifesto PWA).
SCAN_DIRS = [REPO / "lib", REPO / "web"]
SCAN_FILES = [REPO / "web" / "index.html", REPO / "web" / "manifest.json"]


def collect_used_chars() -> set[str]:
    chars: set[str] = set()
    for path in SCAN_DIRS[0].rglob("*.dart"):
        text = path.read_text(encoding="utf-8", errors="ignore")
        # Remove comentários (// e /* */) para focar em strings e evita
        # qualquer artefato estranho, mantendo todo o resto do arquivo.
        text = re.sub(r"(?m)//[^\n]*", "", text)
        text = re.sub(r"/\*.*?\*/", "", text, flags=re.DOTALL)
        chars.update(text)
    for extra in SCAN_DIRS[1:]:
        if extra.is_file():
            chars.update(extra.read_text(encoding="utf-8", errors="ignore"))
        elif extra.is_dir():
            for path in extra.rglob("*.json"):
                chars.update(path.read_text(encoding="utf-8", errors="ignore"))
    for path in SCAN_FILES:
        if path.exists():
            chars.update(path.read_text(encoding="utf-8", errors="ignore"))
    return chars


def safety_ranges() -> set[str]:
    chars: set[str] = set()
    # ASCII imprimível completo.
    chars.update(chr(c) for c in range(0x20, 0x7F))
    # Latin-1 Supplement (á à â ã ç é ê í ó ô õ ú ü + × ÷ ° · ¿ ¡ ½ ¾ €).
    chars.update(chr(c) for c in range(0xA0, 0x100))
    # Pontuação/geral: travessão, aspas curvas, bullet, elipses, primos.
    chars.update(chr(c) for c in range(0x2010, 0x205F))
    # Menos matemático e a seta → (usada em rótulos de navegação).
    chars.update(chr(c) for c in (0x2212, 0x2192))
    return chars


def main() -> int:
    used = collect_used_chars() | safety_ranges()
    unicodes = ",".join(f"U+{ord(c):04X}" for c in sorted(used))
    print(f"Caracteres cobertos: {len(used)}")

    failed = []
    for name in WEIGHTS:
        src = FONTS_DIR / name
        before = src.stat().st_size
        with tempfile.NamedTemporaryFile(suffix=".ttf", delete=False) as tmp:
            tmp_path = pathlib.Path(tmp.name)
        cmd = [
            sys.executable, "-m", "fontTools.subset",
            str(src),
            f"--unicodes={unicodes}",
            f"--output-file={tmp_path}",
            "--layout-features=*",
            "--glyph-names",
            "--flavor=",
        ]
        result = subprocess.run(cmd, capture_output=True, text=True)
        if result.returncode != 0:
            failed.append(name)
            print(f"[ERRO] {name}: {result.stderr[:400]}")
            tmp_path.unlink(missing_ok=True)
            continue
        after = tmp_path.stat().st_size
        # Sanidade: o subconjunto deve ter de 8% a 60% do original —
        # algo fora disso indica coleção de caracteres errada.
        ratio = after / before
        if not (0.08 <= ratio <= 0.60):
            print(f"[AVISO] {name}: subconjunto {after} = {ratio:.0%} do original")
        tmp_path.replace(src)
        print(f"[OK] {name}: {before} → {after} bytes ({ratio:.0%})")

    if failed:
        print(f"FALHAS: {failed}")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
