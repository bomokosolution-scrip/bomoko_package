import 'dart:typed_data';

import 'package:flutter/services.dart';

import 'models.dart';

/// Pont vers le code natif Kotlin (MainActivity).
class Native {
  Native._();

  static const MethodChannel _ch = MethodChannel('com.bomoko.package/native');

  static Future<List<AppInfo>> getApps() async {
    final list = await _ch.invokeListMethod<Map<dynamic, dynamic>>('getApps') ?? const [];
    return list.map(AppInfo.fromMap).toList();
  }

  static Future<Uint8List?> getIcon(String pkg) =>
      _ch.invokeMethod<Uint8List>('getIcon', {'package': pkg});

  static Future<AppDetails> getDetails(String pkg) async {
    final m = await _ch.invokeMapMethod<dynamic, dynamic>('getDetails', {'package': pkg});
    return AppDetails.fromMap(m ?? const {});
  }

  /// Retourne le chemin lisible du fichier exporté.
  static Future<String?> export(String pkg) => _ch.invokeMethod<String>('export', {'package': pkg});

  static Future<bool> launch(String pkg) async =>
      (await _ch.invokeMethod<bool>('launch', {'package': pkg})) ?? false;

  static Future<void> openSettings(String pkg) => _ch.invokeMethod('openSettings', {'package': pkg});

  static Future<void> uninstall(String pkg) => _ch.invokeMethod('uninstall', {'package': pkg});

  static Future<bool> canInstall() async => (await _ch.invokeMethod<bool>('canInstall')) ?? false;

  static Future<void> openInstallSettings() => _ch.invokeMethod('openInstallSettings');

  static Future<PickedFile?> pickFile() async {
    final m = await _ch.invokeMapMethod<dynamic, dynamic>('pickFile');
    if (m == null) return null;
    return PickedFile(m['path'] as String, m['name'] as String, (m['size'] as num).toInt());
  }

  static Future<InstallResult> install(String path) async {
    final m = await _ch.invokeMapMethod<dynamic, dynamic>('install', {'path': path});
    return InstallResult((m?['code'] as num?)?.toInt() ?? 1, (m?['message'] as String?) ?? '');
  }

  // ---------------------------------------------------------------- inspection / explorateur

  static Future<ApkInspect> inspect(String path) async {
    final m = await _ch.invokeMapMethod<dynamic, dynamic>('inspect', {'path': path});
    return ApkInspect.fromMap(m ?? const {});
  }

  static Future<List<ApkEntry>> listApk(String path) async {
    final list = await _ch.invokeListMethod<Map<dynamic, dynamic>>('listApk', {'path': path}) ?? const [];
    return list
        .map((e) => ApkEntry(
              e['name'] as String,
              (e['size'] as num).toInt(),
              (e['csize'] as num).toInt(),
              e['dir'] as bool,
            ))
        .toList();
  }

  static Future<EntryContent> readEntry(String path, String name) async {
    final m = await _ch.invokeMapMethod<dynamic, dynamic>('readEntry', {'path': path, 'name': name});
    return EntryContent(
      kind: (m?['kind'] as String?) ?? 'binary',
      size: (m?['size'] as num?)?.toInt() ?? 0,
      text: m?['text'] as String?,
      bytes: m?['bytes'] as Uint8List?,
      hex: m?['hex'] as String?,
      truncated: (m?['truncated'] as bool?) ?? false,
    );
  }

  static Future<String?> extractEntry(String path, String name) =>
      _ch.invokeMethod<String>('extractEntry', {'path': path, 'name': name});

  // ---------------------------------------------------------------- root & désinstallation

  static Future<bool> rootAvailable() async => (await _ch.invokeMethod<bool>('rootAvailable')) ?? false;

  /// action : uninstall | disable | enable | clear | stop
  static Future<bool> rootAction(String pkg, String action) async {
    final m = await _ch.invokeMapMethod<dynamic, dynamic>('rootAction', {'package': pkg, 'action': action});
    return (m?['ok'] as bool?) ?? false;
  }

  static Future<InstallResult> rootInstall(String path) async {
    final m = await _ch.invokeMapMethod<dynamic, dynamic>('rootInstall', {'path': path});
    return InstallResult((m?['code'] as num?)?.toInt() ?? 1, (m?['message'] as String?) ?? '');
  }

  /// Désinstallation avec retour : true si l'utilisateur a confirmé et que l'app a été supprimée.
  static Future<bool> uninstallForResult(String pkg) async =>
      (await _ch.invokeMethod<bool>('uninstallForResult', {'package': pkg})) ?? false;
}
