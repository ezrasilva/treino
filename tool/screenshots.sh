#!/usr/bin/env bash
# Captura a tela de um aparelho por adb e prepara a imagem para o README:
#   celular: corta a barra de status (hora e notificações), reduz para 540 px e arredonda os cantos;
#   relógio: recorte circular de 360 px.
#
# Uso:  tool/screenshots.sh celular <serial-adb> <nome>
#       tool/screenshots.sh relogio <serial-adb> <nome>
# A imagem sai em docs/screenshots/<nome>.png. Requer adb e ImageMagick (comando `magick`).
#
# Antes de publicar uma captura, confira se ela não mostra dados que você não queira expor
# (peso, refeições, URLs do servidor, chaves).
set -euo pipefail

if [ "$#" -ne 3 ]; then
  sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'
  exit 1
fi
tipo=$1; serial=$2; nome=$3
out="$(cd "$(dirname "$0")/.." && pwd)/docs/screenshots"
mkdir -p "$out"
raw="$(mktemp --suffix=.png)"
trap 'rm -f "$raw"' EXIT

adb -s "$serial" exec-out screencap -p > "$raw"

case "$tipo" in
  celular)
    w=$(magick identify -format %w "$raw"); h=$(magick identify -format %h "$raw")
    magick "$raw" -crop "${w}x$((h - 120))+0+120" +repage -resize 540x -strip PNG32:"$raw.tmp.png"
    rw=$(magick identify -format %w "$raw.tmp.png"); rh=$(magick identify -format %h "$raw.tmp.png")
    magick -size "${rw}x${rh}" xc:none -fill white \
      -draw "roundrectangle 0,0 $((rw - 1)),$((rh - 1)) 30,30" "$raw.mask.png"
    magick "$raw.tmp.png" "$raw.mask.png" -alpha off -compose CopyOpacity -composite -strip \
      PNG32:"$out/$nome.png"
    rm -f "$raw.tmp.png" "$raw.mask.png"
    ;;
  relogio)
    magick "$raw" -resize 360x360 \
      \( -size 360x360 xc:none -fill white -draw "circle 180,180 180,0" \) \
      -alpha off -compose CopyOpacity -composite -strip PNG32:"$out/$nome.png"
    ;;
  *)
    echo "tipo deve ser 'celular' ou 'relogio'" >&2; exit 1 ;;
esac
echo "Salvo em $out/$nome.png"
