import 'dart:convert';

import 'package:api_client/api_client.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import 'action_runner.dart';
import 'file_opener.dart';
import 'paper_window.dart';
import 'print_document.dart';
import 'scope.dart';
import 'spec.dart';

const _printer = MethodChannel('mousumi/print');

/// Prints a PDF that is already on the phone.
Future<void> printPdfFile(String path, String name) => _printer.invokeMethod<void>('pdf', {'path': path, 'name': name});

/// Preview of an official paper with Print, which also offers "Save as PDF".
class PrintScreen extends StatefulWidget {
  const PrintScreen({super.key, required this.scope, required this.title, required this.path, this.query = const {}, this.options = const PrintOptions()});

  final ResourceScope scope;
  final String title;
  final String path;
  final Record query;
  final PrintOptions options;

  @override
  State<PrintScreen> createState() => _PrintScreenState();
}

class _PrintScreenState extends State<PrintScreen> {
  WebViewController? _web;
  Uri? _paper;
  GatewayFile? _file;
  Object? _error;
  bool _ready = false;
  bool _incomplete = false;
  String _language = 'bn';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _ready = false;
      _incomplete = false;
    });
    try {
      final file = await widget.scope.gateway.download(widget.path, query: widget.query);
      if (!mounted) return;
      if (!(file.contentType ?? '').contains('html')) {
        // Already a finished document.
        Navigator.of(context).pop();
        await showDownloadedFile(context, file);
        return;
      }
      _file = file;
      await _show();
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  Future<void> _showInWindow(Uri site) async {
    final server = await PaperServer.start(site);
    if (_paper != null) server.remove(_paper!);
    final html = preparePrintHtml(utf8.decode(_file!.bytes), site: site, bodyClass: widget.options.bodyClass, landscape: widget.options.landscape, language: _language, servedFrom: server.address);
    final paper = server.add(widget.path, html);
    await openPaperWindow(paper);
    if (mounted) {
      setState(() {
        _paper = paper;
        _ready = true;
      });
    }
  }

  Future<void> _show() async {
    final site = widget.scope.gateway.site;
    if (isDesktopApp) return _showInWindow(site);
    final html = preparePrintHtml(utf8.decode(_file!.bytes), site: site, bodyClass: widget.options.bodyClass, landscape: widget.options.landscape, language: _language);
    final web = WebViewController();
    await web.setJavaScriptMode(JavaScriptMode.unrestricted);
    await web.setBackgroundColor(Colors.white);
    await web.addJavaScriptChannel('AppPrint', onMessageReceived: (message) {
      if (!mounted) return;
      if (message.message == 'print') {
        _print();
      } else {
        setState(() {
          _ready = true;
          _incomplete = message.message == 'timeout';
        });
      }
    });
    // A preview is not a browser: links and buttons on the page lead nowhere.
    await web.setNavigationDelegate(NavigationDelegate(onNavigationRequest: (_) => NavigationDecision.prevent));
    final platform = web.platform;
    if (platform is AndroidWebViewController) await platform.setUseWideViewPort(true);
    await web.loadHtmlString(html, baseUrl: site.resolve('/${widget.path}').toString());
    if (mounted) setState(() => _web = web);
  }

  Future<void> _print() async {
    if (_paper != null) return openPaperWindow(_paper!);
    final platform = _web?.platform;
    if (platform is! AndroidWebViewController) return;
    try {
      await _printer.invokeMethod<void>('web', {'id': platform.webViewIdentifier, 'name': widget.title, 'landscape': widget.options.landscape});
    } on PlatformException {
      if (mounted) showMessage(context, 'Printing is not available on this phone.', error: true);
    }
  }

  void _setLanguage(String value) {
    if (value == _language) return;
    setState(() {
      _language = value;
      _ready = false;
      _web = null;
    });
    _show();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(widget.title),
          actions: [
            if (widget.options.languages && _file != null)
              TextButton(onPressed: () => _setLanguage(_language == 'bn' ? 'en' : 'bn'), child: Text(_language == 'bn' ? 'English' : 'বাংলা')),
          ],
        ),
        bottomNavigationBar: _error != null
            ? null
            : ActionBarSurface(children: [
                FilledButton.icon(key: const Key('print'), onPressed: _ready ? _print : null, icon: const Icon(Icons.print_outlined), label: Text(isDesktopApp ? 'Open Paper Again' : 'Print or Save PDF')),
              ]),
        body: _error != null
            ? AppErrorPanel(message: errorText(_error!), onRetry: _load)
            : Stack(
                children: [
                  if (_paper != null) const Center(child: AppEmptyState(icon: Icons.print_outlined, title: 'Paper opened in a new window', message: 'Press Print or Save PDF at the top of that window.')),
                  if (_web != null) Positioned.fill(child: WebViewWidget(controller: _web!)),
                  if (!_ready) const Positioned.fill(child: ColoredBox(color: Colors.white, child: Center(child: CircularProgressIndicator()))),
                  if (_incomplete) const Align(alignment: Alignment.topCenter, child: Padding(padding: EdgeInsets.all(12), child: NoticeBanner(message: 'Some parts are still loading. Check the page before printing.', tone: StatusTone.warning))),
                ],
              ),
      );
}

/// Open or print a file that the server already finished, such as a PDF.
Future<void> showDownloadedFile(BuildContext context, GatewayFile file) async {
  final path = await saveGatewayFile(file);
  if (!context.mounted) return;
  if (!isDesktopApp && !file.name.toLowerCase().endsWith('.pdf') && !(file.contentType ?? '').contains('pdf')) {
    final problem = await openSavedFile(path);
    if (problem != null && context.mounted) showMessage(context, problem, error: true);
    return;
  }
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(leading: const Icon(Icons.description_outlined), title: Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.open_in_new),
            title: const Text('Open'),
            onTap: () async {
              Navigator.pop(sheet);
              final problem = await openSavedFile(path);
              if (problem != null && context.mounted) showMessage(context, problem, error: true);
            },
          ),
          if (isDesktopApp)
            ListTile(
              leading: const Icon(Icons.folder_open_outlined),
              title: const Text('Show in Folder'),
              onTap: () {
                Navigator.pop(sheet);
                showInFolder(path);
              },
            )
          else
            ListTile(
              leading: const Icon(Icons.print_outlined),
              title: const Text('Print'),
              onTap: () async {
                Navigator.pop(sheet);
                try {
                  await printPdfFile(path, file.name);
                } on PlatformException {
                  if (context.mounted) showMessage(context, 'Printing is not available on this phone.', error: true);
                }
              },
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
