#!/usr/bin/env bash
# Genera las carpetas de plataformas que falten y aplica los ajustes que
# necesita Firebase. Uso: bash tool/preparar_plataformas.sh [plataformas]
set -e
PLATAFORMAS="${1:-android,ios,windows,macos,web}"
flutter create --org ec.lupita --project-name planta_lupita --platforms="$PLATAFORMAS" .
rm -f test/widget_test.dart
# Android: Firebase pide minSdk 23 o más.
for f in android/app/build.gradle.kts android/app/build.gradle; do
  if [ -f "$f" ]; then
    perl -pi -e 's/minSdk( = |Version )flutter\.minSdkVersion/minSdk${1}23/' "$f"
  fi
done
# Android: el lint de la compilación final falla con el plugin de Firebase
# (error interno de la herramienta); se omite solo ese chequeo.
if [ -f android/app/build.gradle.kts ] && ! grep -q checkReleaseBuilds android/app/build.gradle.kts; then
  perl -0pi -e 's/\nandroid \{/\nandroid {\n    lint {\n        checkReleaseBuilds = false\n    }/' android/app/build.gradle.kts
fi
# macOS: permiso de red para conectarse a Firebase.
for f in macos/Runner/Release.entitlements macos/Runner/DebugProfile.entitlements; do
  if [ -f "$f" ] && ! grep -q network.client "$f"; then
    perl -0pi -e 's#<dict>#<dict>\n\t<key>com.apple.security.network.client</key>\n\t<true/>#' "$f"
  fi
done
echo "Plataformas listas: $PLATAFORMAS"
