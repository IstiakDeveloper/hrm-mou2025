import 'dart:io';
import 'dart:math';

/// Shows official papers in an Edge window on a PC.
///
/// The paper is handed over from memory through a loopback address that only this
/// computer can reach. Styles and pictures are passed on from the website without
/// the user's sign-in, so the browser never receives the access token.
class PaperServer {
  PaperServer._(this._server, this._site) {
    _server.listen(_answer);
  }

  static PaperServer? _running;

  static Future<PaperServer> start(Uri site) async {
    final current = _running;
    if (current != null && current._site == site) return current;
    return _running = PaperServer._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0), site);
  }

  final HttpServer _server;
  final Uri _site;
  final HttpClient _client = HttpClient();
  final Map<String, String> _papers = {};

  Uri get address => Uri.parse('http://127.0.0.1:${_server.port}/');

  /// The secret in the address keeps other programs and web pages from reading the paper.
  Uri add(String path, String html) {
    final random = Random.secure();
    final secret = List.generate(24, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    _papers[secret] = html;
    return address.resolve('/$path').replace(queryParameters: {'paper': secret});
  }

  void remove(Uri paper) => _papers.remove(paper.queryParameters['paper']);

  Future<void> _answer(HttpRequest request) async {
    final response = request.response;
    try {
      // Another website must not reach this address under its own host name.
      if (request.method != 'GET' || request.headers.host != '127.0.0.1') {
        response.statusCode = HttpStatus.forbidden;
        return;
      }
      final secret = request.uri.queryParameters['paper'];
      if (secret != null) {
        final html = _papers[secret];
        response.statusCode = html == null ? HttpStatus.notFound : HttpStatus.ok;
        response.headers
          ..contentType = ContentType.html
          ..set('Cache-Control', 'no-store')
          ..set('Referrer-Policy', 'no-referrer');
        response.write(html ?? 'This paper is closed. Open it again from Mousumi HRM.');
        return;
      }
      final upstream = await (await _client.getUrl(_site.resolve(request.uri.toString()))).close();
      response.statusCode = upstream.statusCode;
      if (upstream.headers.contentType != null) response.headers.contentType = upstream.headers.contentType;
      await response.addStream(upstream);
    } on Exception {
      try {
        response.statusCode = HttpStatus.badGateway;
      } on StateError {
        // The answer had already started.
      }
    } finally {
      await response.close().catchError((_) {});
    }
  }
}

/// Opens [paper] in an Edge window without tabs, or in the default browser.
Future<void> openPaperWindow(Uri paper) async {
  for (final root in [Platform.environment['ProgramFiles(x86)'], Platform.environment['ProgramFiles']]) {
    final edge = '$root\\Microsoft\\Edge\\Application\\msedge.exe';
    if (root != null && File(edge).existsSync()) {
      await Process.start(edge, ['--app=$paper', '--window-size=1000,900'], mode: ProcessStartMode.detached);
      return;
    }
  }
  await Process.start('rundll32.exe', ['url.dll,FileProtocolHandler', '$paper'], mode: ProcessStartMode.detached);
}
