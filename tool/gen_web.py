#!/usr/bin/env python3
"""Regénère agent/lib/web_app.dart depuis agent/web/ (page + icône)."""
import base64, pathlib
root = pathlib.Path(__file__).resolve().parent.parent
html = (root / 'agent/web/index.html').read_text(encoding='utf-8')
assert "'''" not in html
icon = base64.b64encode((root / 'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-60x60@3x.png').read_bytes()).decode()
lines = [icon[i:i + 76] for i in range(0, len(icon), 76)]
out = ["// Généré par tool/gen_web.py depuis agent/web/index.html : ne pas modifier.",
       "// Web app pour l'iPhone, servie par l'agent sur http://<ordinateur>:47800/",
       "// ignore_for_file: lines_longer_than_80_chars",
       "",
       "const webAppHtml = r'''" + html + "''';",
       "",
       "const webAppIconBase64 ="]
out += ["    '" + l + "'" for l in lines[:-1]]
out += ["    '" + lines[-1] + "';", ""]
(root / 'agent/lib/web_app.dart').write_text("\n".join(out), encoding='utf-8')

# Web app complète (servie par l'app L House via le pont local).
home = (root / 'web/home.html').read_text(encoding='utf-8')
assert "'''" not in home
(root / 'lib/web_home_html.dart').write_text(
    "// Généré par tool/gen_web.py depuis web/home.html : ne pas modifier.\n"
    "// ignore_for_file: lines_longer_than_80_chars\n\n"
    "const webHomeHtml = r'''" + home + "''';\n", encoding='utf-8')
