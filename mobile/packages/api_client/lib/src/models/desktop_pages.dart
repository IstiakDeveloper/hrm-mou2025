/// A website page the Windows app opens inside a module.
class DesktopPage {
  const DesktopPage({required this.title, required this.path});

  final String title;
  final String path;
}

class DesktopPages {
  const DesktopPages({this.reports = const [], this.tools = const []});

  factory DesktopPages.fromJson(Map<String, dynamic> json) {
    List<DesktopPage> read(String key) => [
          for (final row in json[key] as List? ?? const [])
            if (row is Map) DesktopPage(title: '${row['title']}', path: '${row['path']}'),
        ];
    return DesktopPages(reports: read('reports'), tools: read('tools'));
  }

  final List<DesktopPage> reports;
  final List<DesktopPage> tools;

  bool get isEmpty => reports.isEmpty && tools.isEmpty;
}
