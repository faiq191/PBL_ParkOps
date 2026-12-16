// Minimal static file server for build/web (no external packages).
// Run: dart run tool/serve_web.dart
import 'dart:io';

const _port = 5555;
const _root = 'build/web';

const _mime = {
  '.html': 'text/html',
  '.js': 'application/javascript',
  '.mjs': 'application/javascript',
  '.css': 'text/css',
  '.json': 'application/json',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.gif': 'image/gif',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.wasm': 'application/wasm',
  '.ttf': 'font/ttf',
  '.otf': 'font/otf',
  '.woff': 'font/woff',
  '.woff2': 'font/woff2',
  '.map': 'application/json',
  '.bin': 'application/octet-stream',
};

Future<void> main() async {
  final dir = Directory(_root);
  if (!dir.existsSync()) {
    stderr.writeln('Missing $_root — run: flutter build web');
    exit(1);
  }
  final server = await HttpServer.bind(InternetAddress.anyIPv4, _port);
  stdout.writeln('Serving $_root at http://localhost:$_port');
  await for (final req in server) {
    var path = Uri.decodeComponent(req.uri.path);
    if (path == '/' || path.isEmpty) path = '/index.html';
    var file = File('$_root$path');
    if (!file.existsSync()) {
      // SPA fallback: unknown routes go to index.html
      file = File('$_root/index.html');
    }
    final ext = file.path.contains('.')
        ? file.path.substring(file.path.lastIndexOf('.')).toLowerCase()
        : '';
    req.response.headers.contentType =
        ContentType.parse(_mime[ext] ?? 'application/octet-stream');
    req.response.headers.set('Cache-Control', 'no-store');
    try {
      await req.response.addStream(file.openRead());
    } catch (_) {
      req.response.statusCode = 404;
    }
    await req.response.close();
  }
}
