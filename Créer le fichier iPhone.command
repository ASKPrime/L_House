#!/bin/zsh
# Double-clic dans le Finder : crée « L House.ipa » sur le Bureau,
# à envoyer par AirDrop sur l'iPhone puis à ouvrir avec AltStore/SideStore
# (qui signe l'app avec ton Apple ID gratuit).
cd "$(dirname "$0")" || exit 1
export PATH="$HOME/flutter/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
echo "Mise à jour du code…"
git pull --ff-only || true
flutter pub get || exit 1
echo "Compilation de L House pour l'iPhone (quelques minutes)…"
flutter build ios --release --no-codesign || exit 1
TMP=$(mktemp -d)
mkdir -p "$TMP/Payload"
cp -R build/ios/iphoneos/Runner.app "$TMP/Payload/"
(cd "$TMP" && zip -qry "$HOME/Desktop/L House.ipa" Payload) || exit 1
rm -rf "$TMP"
echo "✅ « L House.ipa » est sur le Bureau : envoie-le par AirDrop sur l'iPhone et ouvre-le avec AltStore."
open -R "$HOME/Desktop/L House.ipa"
