#!/bin/zsh
# Double-clic dans le Finder : compile L House et l'installe dans Applications.
cd "$(dirname "$0")" || exit 1
export PATH="$HOME/flutter/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
echo "Mise à jour du code…"
git pull --ff-only || true
flutter pub get || exit 1
echo "Compilation de L House pour le Mac (quelques minutes)…"
flutter build macos --release || exit 1
osascript -e 'quit app "L House"' 2>/dev/null
rm -rf "/Applications/L House.app"
cp -R "build/macos/Build/Products/Release/L House.app" /Applications/ || exit 1
echo "✅ L House est installée dans Applications."
open "/Applications/L House.app"
