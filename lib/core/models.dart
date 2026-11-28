import 'dart:typed_data';

class AppInfo {
  final String name;
  final String package;
  final String version;
  final int code;
  final bool system;
  final bool enabled;
  final int size;
  final int first;
  final int last;

  const AppInfo({
    required this.name,
    required this.package,
    required this.version,
    required this.code,
    required this.system,
    required this.enabled,
    required this.size,
    required this.first,
    required this.last,
  });

  factory AppInfo.fromMap(Map<dynamic, dynamic> m) => AppInfo(
        name: (m['name'] as String?) ?? '',
        package: (m['package'] as String?) ?? '',
        version: (m['version'] as String?) ?? '',
        code: (m['code'] as num?)?.toInt() ?? 0,
        system: (m['system'] as bool?) ?? false,
        enabled: (m['enabled'] as bool?) ?? true,
        size: (m['size'] as num?)?.toInt() ?? 0,
        first: (m['first'] as num?)?.toInt() ?? 0,
        last: (m['last'] as num?)?.toInt() ?? 0,
      );
}

class PermissionInfo {
  final String name;
  final bool granted;
  const PermissionInfo(this.name, this.granted);

  String get shortName => name.contains('.') ? name.split('.').last : name;
}

class AppDetails {
  final List<PermissionInfo> permissions;
  final List<String> activities;
  final List<String> services;
  final List<String> receivers;
  final List<String> providers;
  final String sourceDir;
  final String dataDir;
  final String nativeLibDir;
  final List<String> splits;
  final int minSdk;
  final int targetSdk;
  final int uid;
  final String? installer;
  final bool signed;
  final int signerCount;
  final CertInfo? cert;
  final List<String> schemes;

  const AppDetails({
    required this.permissions,
    required this.activities,
    required this.services,
    required this.receivers,
    required this.providers,
    required this.sourceDir,
    required this.dataDir,
    required this.nativeLibDir,
    required this.splits,
    required this.minSdk,
    required this.targetSdk,
    required this.uid,
    required this.installer,
    required this.signed,
    required this.signerCount,
    required this.cert,
    required this.schemes,
  });

  static List<String> _strings(dynamic v) =>
      (v as List?)?.map((e) => e.toString()).toList() ?? const [];

  factory AppDetails.fromMap(Map<dynamic, dynamic> m) => AppDetails(
        permissions: ((m['permissions'] as List?) ?? const [])
            .map((e) => PermissionInfo(
                  (e as Map)['name'] as String,
                  (e['granted'] as bool?) ?? false,
                ))
            .toList(),
        activities: _strings(m['activities']),
        services: _strings(m['services']),
        receivers: _strings(m['receivers']),
        providers: _strings(m['providers']),
        sourceDir: (m['sourceDir'] as String?) ?? '',
        dataDir: (m['dataDir'] as String?) ?? '',
        nativeLibDir: (m['nativeLibDir'] as String?) ?? '',
        splits: _strings(m['splits']),
        minSdk: (m['minSdk'] as num?)?.toInt() ?? 0,
        targetSdk: (m['targetSdk'] as num?)?.toInt() ?? 0,
        uid: (m['uid'] as num?)?.toInt() ?? 0,
        installer: m['installer'] as String?,
        signed: (m['signed'] as bool?) ?? false,
        signerCount: (m['signerCount'] as num?)?.toInt() ?? 0,
        cert: m['cert'] is Map ? CertInfo.fromMap(m['cert'] as Map) : null,
        schemes: _strings(m['schemes']),
      );
}

class PickedFile {
  final String path;
  final String name;
  final int size;
  const PickedFile(this.path, this.name, this.size);
}

class InstallResult {
  final int code;
  final String message;
  const InstallResult(this.code, this.message);

  bool get success => code == 0;
  bool get cancelled => code == 3;
}

class CertInfo {
  final Map<String, String> subject;
  final Map<String, String> issuer;
  final bool selfSigned;
  final int notBefore;
  final int notAfter;
  final bool expired;
  final bool notYetValid;
  final String serial;
  final String algorithm;
  final int version;
  final String sha1;
  final String sha256;
  final String md5;

  const CertInfo({
    required this.subject,
    required this.issuer,
    required this.selfSigned,
    required this.notBefore,
    required this.notAfter,
    required this.expired,
    required this.notYetValid,
    required this.serial,
    required this.algorithm,
    required this.version,
    required this.sha1,
    required this.sha256,
    required this.md5,
  });

  static Map<String, String> _map(dynamic v) =>
      (v as Map?)?.map((k, e) => MapEntry(k.toString(), e.toString())) ?? const {};

  factory CertInfo.fromMap(Map<dynamic, dynamic> m) => CertInfo(
        subject: _map(m['subject']),
        issuer: _map(m['issuer']),
        selfSigned: (m['selfSigned'] as bool?) ?? false,
        notBefore: (m['notBefore'] as num?)?.toInt() ?? 0,
        notAfter: (m['notAfter'] as num?)?.toInt() ?? 0,
        expired: (m['expired'] as bool?) ?? false,
        notYetValid: (m['notYetValid'] as bool?) ?? false,
        serial: (m['serial'] as String?) ?? '',
        algorithm: (m['algorithm'] as String?) ?? '',
        version: (m['version'] as num?)?.toInt() ?? 0,
        sha1: (m['sha1'] as String?) ?? '',
        sha256: (m['sha256'] as String?) ?? '',
        md5: (m['md5'] as String?) ?? '',
      );

  /// Alias affiché : le CN du sujet (le vrai alias du keystore n'est pas stocké dans l'APK).
  String get alias => subject['CN'] ?? '';
  String get organization => subject['O'] ?? '';
  String get unit => subject['OU'] ?? '';
  String get city => subject['L'] ?? '';
  String get state => subject['ST'] ?? '';
  String get country => subject['C'] ?? '';
}

/// Résultat de l'inspection d'un fichier APK / bundle avant installation.
class ApkInspect {
  final String name;
  final String package;
  final String version;
  final int code;
  final int minSdk;
  final int targetSdk;
  final bool installed;
  final bool signed;
  final CertInfo? cert;
  final List<String> schemes;
  final String apkPath;

  const ApkInspect({
    required this.name,
    required this.package,
    required this.version,
    required this.code,
    required this.minSdk,
    required this.targetSdk,
    required this.installed,
    required this.signed,
    required this.cert,
    required this.schemes,
    required this.apkPath,
  });

  factory ApkInspect.fromMap(Map<dynamic, dynamic> m) => ApkInspect(
        name: (m['name'] as String?) ?? '',
        package: (m['package'] as String?) ?? '',
        version: (m['version'] as String?) ?? '',
        code: (m['code'] as num?)?.toInt() ?? 0,
        minSdk: (m['minSdk'] as num?)?.toInt() ?? 0,
        targetSdk: (m['targetSdk'] as num?)?.toInt() ?? 0,
        installed: (m['installed'] as bool?) ?? false,
        signed: (m['signed'] as bool?) ?? false,
        cert: m['cert'] is Map ? CertInfo.fromMap(m['cert'] as Map) : null,
        schemes: ((m['schemes'] as List?) ?? const []).map((e) => e.toString()).toList(),
        apkPath: (m['apkPath'] as String?) ?? '',
      );
}

class ApkEntry {
  final String name;
  final int size;
  final int csize;
  final bool dir;
  const ApkEntry(this.name, this.size, this.csize, this.dir);
}

class EntryContent {
  final String kind; // text | image | binary
  final int size;
  final String? text;
  final Uint8List? bytes;
  final String? hex;
  final bool truncated;
  const EntryContent({
    required this.kind,
    required this.size,
    this.text,
    this.bytes,
    this.hex,
    this.truncated = false,
  });
}
