#!/bin/zsh
# Double-clic dans le Finder : installe l'agent L House sur ce Mac pour le
# piloter depuis les autres appareils (image en direct, souris/clavier,
# résolution, veille, extinction). Démarre tout seul à chaque session.
cd "$(dirname "$0")" || exit 1
export PATH="$HOME/flutter/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
git pull --ff-only || true
DEST="$HOME/Library/Application Support/L House"
mkdir -p "$DEST"
# Bluetooth (AirPods, manette) : petit outil blueutil via Homebrew.
if command -v brew >/dev/null && ! command -v blueutil >/dev/null; then
  brew install blueutil
fi
echo "Compilation de l'agent…"
(cd agent && dart pub get >/dev/null && dart compile exe bin/maison_agent.dart -o "$DEST/L House Agent") || exit 1
"$DEST/L House Agent" --install || exit 1
echo ""
echo "Dernière étape (une seule fois) : dans Réglages Système › Confidentialité et sécurité,"
echo "autorise « L House Agent » dans « Enregistrement de l'écran » et dans « Accessibilité »"
echo "(bouton + puis choisis le fichier dans le dossier qui va s'ouvrir)."
open "$DEST"
open "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
