#!/usr/bin/env bash
# Compila el APK de release firmado y lo copia a dist/.
# Uso (desde la raíz del repo): bash scripts/build_release.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT/app"

if [[ ! -f android/key.properties ]]; then
  echo "⚠  Falta app/android/key.properties: el APK se firmará con la llave de DEBUG."
  echo "   Genera la llave con: bash scripts/generar_keystore.sh"
  read -r -p "¿Continuar de todos modos? [s/N] " ok
  [[ "$ok" == "s" || "$ok" == "S" ]] || exit 1
fi

VERSION="$(grep -E '^version:' pubspec.yaml | awk '{print $2}')"

flutter pub get
flutter analyze
flutter test
flutter build apk --release --obfuscate --split-debug-info=build/symbols

# El escáner (ML Kit) necesita que R8 conserve el constructor de su registrador
# (android/app/proguard-rules.pro); sin él la cámara no abre en release.
if ! grep -q "BarcodeRegistrar: BarcodeRegistrar()" build/app/outputs/mapping/release/seeds.txt; then
  echo "✘ R8 eliminó el registrador de ML Kit: el escáner fallará. Revisa android/app/proguard-rules.pro"
  exit 1
fi

mkdir -p "$ROOT/dist"
cp build/app/outputs/flutter-apk/app-release.apk "$ROOT/dist/elpiolin-pos-${VERSION}.apk"
echo "✔ APK listo: dist/elpiolin-pos-${VERSION}.apk"
echo "  Guarda también app/build/symbols/ para depurar fallos de esta versión."
