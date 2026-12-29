import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';

/// A published app version, as listed by the server.
class AppRelease {
  const AppRelease({required this.platform, required this.version, required this.minimum, required this.path, required this.size, required this.sha256, required this.signature, this.notes = const []});

  factory AppRelease.fromJson(String platform, Map<String, dynamic> json) => AppRelease(
        platform: platform,
        version: '${json['version']}',
        minimum: '${json['minimum']}',
        path: '${json['path']}',
        size: json['size'] as int,
        sha256: '${json['sha256']}',
        signature: '${json['signature']}',
        notes: [for (final note in json['notes'] as List? ?? const []) '$note'],
      );

  /// Pair of the private key that signs releases; see mobile/tools/publish_release.php.
  static const _publicKey = 'Rv1cGNrEU8Tau0+t7ljKxG5C1jEjte3MXs2B/VZiXk4=';

  final String platform;
  final String version;
  final String minimum;
  final String path;
  final int size;
  final String sha256;
  final String signature;
  final List<String> notes;

  /// True only for the very file that was signed, so a changed or broken download never runs.
  Future<bool> matches(File file, {String publicKey = _publicKey}) async {
    if (!file.existsSync() || await file.length() != size) return false;
    if ('${await crypto.sha256.bind(file.openRead()).first}' != sha256) return false;
    try {
      return await DartEd25519().verify(
        utf8.encode(['mousumi-hrm-update', platform, version, size, sha256].join('\n')),
        signature: Signature(base64Decode(signature), publicKey: SimplePublicKey(base64Decode(publicKey), type: KeyPairType.ed25519)),
      );
    } on FormatException {
      return false;
    }
  }
}

/// Whether [version] comes after [current]. False when either is not a plain x.y.z version.
bool isNewer(String version, String current) {
  List<int>? parts(String text) => RegExp(r'^\d+(\.\d+){0,2}$').hasMatch(text) ? [...text.split('.').map(int.parse), 0, 0].take(3).toList() : null;
  final a = parts(version), b = parts(current);
  if (a == null || b == null) return false;
  for (var i = 0; i < 3; i++) {
    if (a[i] != b[i]) return a[i] > b[i];
  }
  return false;
}
