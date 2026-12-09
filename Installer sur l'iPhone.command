#!/bin/zsh
# Double-clic dans le Finder avec l'iPhone branché en USB :
# compile L House et l'installe sur l'iPhone.
cd "$(dirname "$0")" || exit 1
export PATH="$HOME/flutter/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
echo "Mise à jour du code…"
git pull --ff-only || true
flutter pub get || exit 1
IPHONE=$(flutter devices --machine | python3 -c '
import json, sys
for d in json.load(sys.stdin):
    if d.get("targetPlatform") == "ios" and not d.get("emulator"):
        print(d["id"]); break')
if [ -z "$IPHONE" ]; then
  echo "❌ Aucun iPhone trouvé : branche-le en USB, déverrouille-le et accepte « Faire confiance »."
  exit 1
fi
echo "Compilation de L House pour l'iPhone (quelques minutes)…"
flutter build ios --release || exit 1
flutter install --release -d "$IPHONE" || exit 1
echo "✅ L House est installée sur l'iPhone."
echo "Première fois : Réglages › Général › VPN et gestion de l'appareil › faire confiance à ton Apple ID."
