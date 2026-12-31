#!/usr/bin/env bash
# Traz do motor-editor o que o editor do celular usa igual ao do PC: a ponte com o nucleo Rust, o desenho do mapa,
# os objetos prontos e os modelos. Uso: nucleo.sh PASTA_DO_MOTOR_EDITOR. Nao editar lib/nucleo a mao: muda-se la e copia-se.
set -euo pipefail
E="${1:?uso: nucleo.sh PASTA_DO_MOTOR_EDITOR}/app"
N=lib/nucleo; A=assets/editor
rm -rf "$N" "$A"; mkdir -p "$N" "$A/fontes"
for f in aparencia blocos camadas contorno cor exemplo ffi fundo hitbox interface luz mapa modelos_projeto nivel prontos rankings tema ui_modelo ui_pintor viewport vista; do cp "$E/lib/$f.dart" "$N/"; done
cp -r "$E/exemplo" "$E/motor" "$A/"; cp "$E/fonts/LiberationSans-Bold.ttf" "$E/fonts/LICENCA-LiberationSans.txt" "$A/fontes/"
# O mapa do celular e cinza medio, para se verem objetos claros e escuros.
sed -i "0,/viewport: Color(0xFF111112)/s//viewport: Color(0xFF2B2D31)/; 0,/grade: Color(0xFF19191B), gradeForte: Color(0xFF242427)/s//grade: Color(0xFF33353A), gradeForte: Color(0xFF3F4247)/" "$N/tema.dart"
sed -i "s/const Color(0xFF131518)/const Color(0xFF26282C)/" "$N/viewport.dart"
# As luzes sem desenho tem sempre uma marca, mesmo sem o rotulo da cena.
sed -i 's/if (previa || !rotulo) return;/if (previa) return;/' "$N/viewport.dart"
grep -q 'if (previa) return;' "$N/viewport.dart"
grep -q 0xFF2B2D31 "$N/tema.dart"; grep -q 0xFF3F4247 "$N/tema.dart"; grep -q 0xFF26282C "$N/viewport.dart"
