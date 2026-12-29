# Local copy of webview_win_floating 3.0.4

Shows website pages inside the Windows app. Licence: BSD-3-Clause, see LICENSE.

Changed from the published package:

- `windows/CMakeLists.txt` downloads the WebView2 and WIL packages with a pinned hash and links them directly, so it builds with Ninja as well as Visual Studio.
- Linux support, tests and the example are left out.
