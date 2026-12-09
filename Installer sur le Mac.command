#!/bin/zsh
# Double-clic dans le Finder : compile L House et l'installe dans Applications.
cd "$(dirname "$0")" || exit 1
export PATH="$HOME/flutter/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
echo "Mise à jour du code…"
git pull --ff-only || true
flutter pub get || exit 1
# Numéro de version = nombre de commits (le même que les versions GitHub).
BUILD=$(git rev-list --count HEAD)
mkdir -p "$HOME/Library/Application Support/L House"
pwd > "$HOME/Library/Application Support/L House/source.txt"
echo "Compilation de L House 1.0.$BUILD pour le Mac (quelques minutes)…"
flutter build macos --release --build-number="$BUILD" --build-name="1.0.$BUILD" --dart-define=LH_BUILD="$BUILD" || exit 1
osascript -e 'quit app "L House"' 2>/dev/null
rm -rf "/Applications/L House.app"
cp -R "build/macos/Build/Products/Release/L House.app" /Applications/ || exit 1
echo "✅ L House est installée dans Applications."
open "/Applications/L House.app"
