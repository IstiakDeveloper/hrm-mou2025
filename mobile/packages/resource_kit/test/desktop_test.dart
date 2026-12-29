import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:resource_kit/resource_kit.dart';

void main() {
  late HttpServer site;
  late PaperServer papers;
  final seen = <HttpHeaders>[];

  setUpAll(() async {
    site = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    site.listen((request) {
      seen.add(request.headers);
      request.response
        ..headers.contentType = ContentType('text', 'css')
        ..write('body{}')
        ..close();
    });
    papers = await PaperServer.start(Uri.parse('http://127.0.0.1:${site.port}/'));
  });
  tearDownAll(() => site.close(force: true));

  Future<(int, String)> get(Uri uri, {String? host, String method = 'GET'}) async {
    final client = HttpClient();
    final request = await client.openUrl(method, uri);
    if (host != null) request.headers.set('host', host);
    final response = await request.close();
    final body = await utf8.decodeStream(response);
    client.close();
    return (response.statusCode, body);
  }

  test('a paper opens only with its own secret and stops after it is closed', () async {
    final paper = papers.add('leave/applications/1/pdf', '<p>বাংলা</p>');
    expect(await get(paper), (200, '<p>বাংলা</p>'));
    expect((await get(paper.replace(queryParameters: {'paper': 'guess'}))).$1, 404);
    papers.remove(paper);
    expect((await get(paper)).$1, 404);
  });

  test('another host name or method is refused', () async {
    final paper = papers.add('x', '<p>secret</p>');
    expect((await get(paper, host: 'evil.example')).$1, 403);
    expect((await get(paper, method: 'POST')).$1, 403);
  });

  test('styles come from the site without the sign-in', () async {
    seen.clear();
    expect(await get(papers.address.resolve('/build/app.css')), (200, 'body{}'));
    expect(seen.single['authorization'], isNull);
    expect(seen.single['cookie'], isNull);
  });

  test('the PC page points at the local address and has a print button', () {
    final site = Uri.parse('https://hrm.example/');
    final local = Uri.parse('http://127.0.0.1:5000/');
    const page = '<html><head><script src="https://hrm.example/a.js"></script></head><body>{"u":"https:\\/\\/hrm.example\\/b"}</body></html>';
    final pc = preparePrintHtml(page, site: site, servedFrom: local);
    expect(pc, isNot(contains('hrm.example')));
    expect(pc, contains('Print or Save PDF'));
    expect(preparePrintHtml(page, site: site), isNot(contains('Print or Save PDF')));
  });

  test('uploaded programs never open and names cannot leave the folder', () {
    expect(opensSafely('C:/x/letter.PDF'), isTrue);
    for (final name in ['a.exe', 'a.pdf.bat', 'a.html', 'a.lnk', 'a']) {
      expect(opensSafely(name), isFalse, reason: name);
    }
    expect(safeFileName(r'..\..\a:b.pdf'), r'.._.._a_b.pdf');
    expect(safeFileName('a.exe. '), 'a.exe');
  });
}
