// Web app pour l'iPhone (en attendant l'app) : page servie par l'agent,
// à ajouter à l'écran d'accueil depuis Safari. Le code de l'agent reste
// demandé pour toute action.
import 'dart:convert';
import 'dart:io';

import 'web_app.dart';

final _icon = base64Decode(webAppIconBase64);

const _manifest = {
  'name': 'L House',
  'short_name': 'L House',
  'start_url': '/app',
  'display': 'standalone',
  'background_color': '#0d0d10',
  'theme_color': '#0d0d10',
  'icons': [
    {'src': '/app/icon.png', 'sizes': '180x180', 'type': 'image/png'},
  ],
};

/// GET /, /app, /app/icon.png, /app/manifest.json (sans code).
Future<void> serveWebApp(HttpRequest req, List<String> path) async {
  final res = req.response;
  switch (path) {
    case []:
      res.statusCode = HttpStatus.found;
      res.headers.set('location', '/app');
    case ['app']:
      res.headers
        ..contentType = ContentType.html
        ..set('cache-control', 'no-cache');
      res.write(webAppHtml);
    case ['app', 'icon.png']:
      res.headers
        ..contentType = ContentType('image', 'png')
        ..set('cache-control', 'max-age=86400');
      res.add(_icon);
    case ['app', 'manifest.json']:
      res.headers.contentType = ContentType(
        'application',
        'manifest+json',
        charset: 'utf-8',
      );
      res.write(jsonEncode(_manifest));
    default:
      res.statusCode = HttpStatus.notFound;
  }
  await res.close();
}
