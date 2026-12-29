import 'dart:typed_data';

import 'package:dio/dio.dart';

typedef Json = Map<String, dynamic>;

/// Props of one web page, served as JSON by the mobile gateway.
class GatewayPage {
  const GatewayPage({required this.path, required this.props, this.component});

  final String path;
  final String? component;
  final Json props;
}

/// Outcome of a write.
class GatewayResult {
  const GatewayResult({this.message, this.warning, this.location, this.body = const {}});

  final String? message;

  /// The request was accepted but something was skipped, e.g. salary already processed.
  final String? warning;
  final String? location;
  final Json body;
}

class GatewayFile {
  const GatewayFile({required this.name, required this.bytes, this.contentType});

  final String name;
  final Uint8List bytes;
  final String? contentType;
}

/// A file chosen for upload. Kept free of plugin types so modules stay testable.
class UploadFile {
  const UploadFile({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}

/// Calls website actions through `/api/v1/app/{path}`.
class GatewayClient {
  const GatewayClient(this._dio);

  final Dio _dio;

  /// Website root, where print pages load their styles from.
  Uri get site => Uri.parse(_dio.options.baseUrl).replace(path: '/');

  Future<GatewayPage> page(String path, {Json query = const {}}) async {
    final response = await _dio.get<dynamic>(_url(path), queryParameters: _clean(query));
    final body = _map(response.data);
    return GatewayPage(path: path, component: body['component']?.toString(), props: _map(body['props'] ?? body['data']));
  }

  /// Lookup endpoints that answer with plain JSON.
  Future<dynamic> data(String path, {Json query = const {}}) async {
    final response = await _dio.get<dynamic>(
      _url(path),
      queryParameters: _clean(query),
      options: Options(headers: const {'X-Gateway-Accept': 'json'}),
    );
    final body = response.data;
    if (body is Map && body['type'] == 'data') return body['data'];
    if (body is Map && body['type'] == 'page') return body['props'];
    return body;
  }

  /// Who pending records wait for: record id to a line such as "Rahim Uddin, Branch Manager".
  Future<Map<String, String>> holders(String type, Iterable<Object?> ids) async {
    if (ids.isEmpty) return const {};
    final response = await _dio.get<dynamic>('approvals/holders', queryParameters: {'type': type, 'ids': ids.take(60).join(',')});
    final data = _map(_map(response.data)['data']);
    return {
      for (final entry in data.entries)
        if (_holderLine(_map(entry.value)) case final line when line.isNotEmpty) entry.key: line,
    };
  }

  static String _holderLine(Json holder) {
    final names = (holder['names'] as List? ?? const []).join('; ');
    final more = holder['more'] is int && holder['more'] as int > 0 ? ' +${holder['more']}' : '';
    final role = '${holder['role'] ?? ''}';
    if (names.isEmpty) return role;
    return '$names$more${role.isEmpty || names.contains(role) ? '' : ' ($role)'}';
  }

  Future<GatewayResult> send(String method, String path, {Json body = const {}, Json query = const {}, String? idempotencyKey}) async {
    final hasFiles = _hasFiles(body);
    final verb = method.toUpperCase();
    final response = await _dio.request<dynamic>(
      _url(path),
      queryParameters: _clean(query),
      data: hasFiles ? FormData.fromMap(_formData({...body, if (verb != 'POST') '_method': verb}), ListFormat.multiCompatible) : body,
      options: Options(
        // PHP only reads multipart bodies on POST.
        method: hasFiles ? 'POST' : verb,
        contentType: hasFiles ? Headers.multipartFormDataContentType : Headers.jsonContentType,
        headers: {'Idempotency-Key': ?idempotencyKey},
      ),
    );
    final data = _map(response.data);
    return GatewayResult(message: data['message']?.toString(), warning: data['warning']?.toString(), location: data['location']?.toString(), body: data);
  }

  Future<GatewayFile> download(String path, {String method = 'GET', Json query = const {}, Json? body}) async {
    final response = await _dio.request<List<int>>(
      _url(path),
      queryParameters: _clean(query),
      data: body,
      options: Options(method: method, responseType: ResponseType.bytes, headers: const {'X-Gateway-File': '1'}, receiveTimeout: const Duration(minutes: 2)),
    );
    final type = response.headers.value(Headers.contentTypeHeader);
    return GatewayFile(name: _fileName(response.headers.value('content-disposition'), path, type), bytes: Uint8List.fromList(response.data ?? const []), contentType: type);
  }

  static String _url(String path) => 'app/${path.startsWith('/') ? path.substring(1) : path}';

  static Json _map(dynamic value) => value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{if (value is List) 'items': value};

  static Json _clean(Json query) => {
        for (final entry in query.entries)
          if (entry.value != null && '${entry.value}'.isNotEmpty) entry.key: entry.value is bool ? (entry.value as bool ? 1 : 0) : entry.value,
      };

  static bool _hasFiles(dynamic value) => switch (value) {
        UploadFile() => true,
        Map() => value.values.any(_hasFiles),
        Iterable() => value.any(_hasFiles),
        _ => false,
      };

  static Json _formData(Map<dynamic, dynamic> body) => {
        for (final entry in body.entries)
          if (entry.value != null) '${entry.key}': _formValue(entry.value),
      };

  static dynamic _formValue(dynamic value) => switch (value) {
        UploadFile() => MultipartFile.fromBytes(value.bytes, filename: value.name),
        bool() => value ? '1' : '0',
        Map() => _formData(value),
        List() => value.map(_formValue).toList(),
        _ => value,
      };

  static String _fileName(String? disposition, String path, String? type) {
    final match = RegExp(r'''filename\*?=(?:UTF-8'')?"?([^";]+)"?''', caseSensitive: false).firstMatch(disposition ?? '');
    if (match != null) return Uri.decodeComponent(match.group(1)!.trim()).replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final base = path.split('?').first.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-');
    final extension = switch (type?.split(';').first) {
      'application/pdf' => '.pdf',
      'text/html' => '.html',
      'text/csv' => '.csv',
      'image/png' => '.png',
      'image/jpeg' => '.jpg',
      _ => '',
    };
    return '$base$extension';
  }
}
