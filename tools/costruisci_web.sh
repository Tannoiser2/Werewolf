#!/bin/bash
# Esporta il tavolo (Godot web) in build/web e ci copia accanto la pagina dei telefoni con carte e dati.
# Uso: tools/costruisci_web.sh [comando godot]
set -e
cd "$(dirname "$0")/.."
GODOT=${1:-godot}
rm -rf build/web
mkdir -p build/web/img/carte build/web/img/artefatti build/web/data
$GODOT --headless --path . --import >/dev/null 2>&1 || true
$GODOT --headless --path . --export-release "Web" build/web/index.html
test -f build/web/index.pck
cp -r web/telefono.html web/js web/css web/font build/web/
cp assets/carte/*.webp build/web/img/carte/
cp assets/artefatti/*.webp build/web/img/artefatti/
mkdir -p build/web/3d build/web/fondali build/web/2d
cp assets/2d/*.webp build/web/2d/
cp assets/3d/*.glb build/web/3d/
cp assets/fondali/*.webp build/web/fondali/
cp data/ruoli.json data/aiuto.json data/classico.json build/web/data/
V=$(date -u +%Y%m%d%H%M)
sed -i "s/__VERSIONE__/$V/g" build/web/index.html
sed -i "s#js/telefono.js#js/telefono.js?v=$V#; s#css/telefono.css#css/telefono.css?v=$V#" build/web/telefono.html
touch build/web/.nojekyll
echo "Pronto in build/web"
