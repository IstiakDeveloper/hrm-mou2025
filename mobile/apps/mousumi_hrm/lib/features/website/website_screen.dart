import 'dart:async';
import 'dart:io';

import 'package:app_core/app_core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_win_floating/webview_win_floating.dart';

/// Browser files of the app, kept apart from Edge.
Directory _profile() => Directory('${Platform.environment['LOCALAPPDATA']}\\MousumiHRM\\web');

/// Removes stored pages once nobody is signed in. Windows may still hold the files right
/// after sign-out, so this also runs at the next start.
Future<void> clearWebsiteData() async {
  if (!isDesktopApp) return;
  try {
    if (_profile().existsSync()) await _profile().delete(recursive: true);
  } on FileSystemException catch (error) {
    debugPrint('Website data still in use: $error');
  }
}

/// A website page inside the Windows app, signed in as the app's user.
class WebsiteScreen extends StatefulWidget {
  const WebsiteScreen({super.key, required this.title, required this.path, this.fullMenu = false});

  final String title;
  final String path;

  /// Keeps the website's own menu, for a whole module.
  final bool fullMenu;

  /// Wide pages take the whole window while one is open.
  static final open = ValueNotifier(0);

  @override
  State<WebsiteScreen> createState() => _WebsiteScreenState();
}

class _WebsiteScreenState extends State<WebsiteScreen> {
  WebViewController? _web;
  Object? _error;
  bool _loading = true;
  bool _missingRuntime = false;
  int _signIns = 0;
  Timer? _startCheck;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => WebsiteScreen.open.value++);
    _start();
  }

  @override
  void dispose() {
    _startCheck?.cancel();
    WidgetsBinding.instance.addPostFrameCallback((_) => WebsiteScreen.open.value--);
    final platform = _web?.platform;
    if (platform is WindowsPlatformWebViewController) platform.controller.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _error = null;
      _missingRuntime = false;
      _loading = true;
    });
    try {
      final link = await ServiceLocator.api.webLink(widget.path, embedded: !widget.fullMenu);
      if (!mounted) return;
      final web = _web ?? await _create();
      if (!mounted) return;
      if (_web == null) setState(() => _web = web);
      _startCheck?.cancel();
      _startCheck = Timer(const Duration(seconds: 20), () {
        if (mounted && _loading) setState(() => _missingRuntime = true);
      });
      await web.loadRequest(link);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  Future<WebViewController> _create() async {
    final web = WebViewController.fromPlatformCreationParams(WindowsWebViewControllerCreationParams(userDataFolder: _profile().path));
    await web.setJavaScriptMode(JavaScriptMode.unrestricted);
    // No onNavigationRequest here: the plugin would resend posted forms as plain page loads.
    await web.setNavigationDelegate(NavigationDelegate(onPageStarted: _started, onPageFinished: (_) => _finished()));
    return web;
  }

  void _started(String url) {
    _startCheck?.cancel();
    if (!mounted) return;
    // The website session ended while the app is still signed in: sign in again, but never in a loop.
    if (Uri.tryParse(url)?.path == '/login' && _signIns < 2) {
      _signIns++;
      _start();
      return;
    }
    setState(() {
      _loading = true;
      _missingRuntime = false;
    });
  }

  void _finished() {
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _back() async {
    final web = _web;
    if (web != null && await web.canGoBack()) {
      await web.goBack();
    } else if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: IconButton(tooltip: 'Close', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close)),
          title: Text(widget.title),
          actions: [
            IconButton(tooltip: 'Previous page', onPressed: _web == null ? null : _back, icon: const Icon(Icons.arrow_back)),
            IconButton(tooltip: 'Next page', onPressed: _web == null ? null : () => _web!.goForward(), icon: const Icon(Icons.arrow_forward)),
            IconButton(tooltip: 'Refresh', onPressed: _web == null ? null : () => _web!.reload(), icon: const Icon(Icons.refresh)),
            IconButton(tooltip: 'Start again', onPressed: _start, icon: const Icon(Icons.home_outlined)),
            const SizedBox(width: 8),
          ],
          bottom: PreferredSize(preferredSize: const Size.fromHeight(2), child: _loading && _error == null ? const LinearProgressIndicator(minHeight: 2) : const SizedBox(height: 2)),
        ),
        body: _error != null
            ? AppErrorPanel(message: errorText(_error!), onRetry: _start)
            : _missingRuntime
                ? AppEmptyState(
                    icon: Icons.web_asset_off_outlined,
                    title: 'This page could not start',
                    message: 'It needs Microsoft Edge WebView2. Install it once, then try again.',
                    action: Wrap(spacing: 12, children: [
                      FilledButton(onPressed: () => launchUrl(Uri.parse('https://go.microsoft.com/fwlink/p/?LinkId=2124703')), child: const Text('Get WebView2')),
                      OutlinedButton(onPressed: _start, child: const Text('Try Again')),
                    ]),
                  )
                : _web == null
                    ? const SizedBox.expand()
                    : WebViewWidget(controller: _web!),
      );
}
