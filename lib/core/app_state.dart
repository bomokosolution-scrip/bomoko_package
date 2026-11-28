import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'i18n.dart';
import 'models.dart';
import 'native.dart';

enum AppFilter { user, system, all }

enum AppSort { name, size, installed, updated }

class AppState extends ChangeNotifier {
  SharedPreferences? _prefs;

  ThemeMode themeMode = ThemeMode.system;
  String lang = 'fr';
  bool rootEnabled = false;

  List<AppInfo> _apps = const [];
  List<AppInfo> _visible = const [];
  bool loading = false;
  String _query = '';
  AppFilter _filter = AppFilter.user;
  AppSort _sort = AppSort.name;
  final Set<String> selection = {};

  final Map<String, Future<Uint8List?>> _icons = {};

  // ---------------------------------------------------------------- init / prefs

  Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final t = _prefs?.getString('theme');
      themeMode = ThemeMode.values.firstWhere((m) => m.name == t, orElse: () => ThemeMode.system);
      lang = _prefs?.getString('lang') ?? 'fr';
      rootEnabled = _prefs?.getBool('root') ?? false;
    } catch (_) {}
  }

  String tr(String key, [Map<String, String> args = const {}]) => translate(lang, key, args);

  void setTheme(ThemeMode m) {
    themeMode = m;
    _prefs?.setString('theme', m.name);
    notifyListeners();
  }

  void setRoot(bool v) {
    rootEnabled = v;
    _prefs?.setBool('root', v);
    notifyListeners();
  }

  void setLang(String l) {
    lang = l;
    _prefs?.setString('lang', l);
    notifyListeners();
  }

  // ---------------------------------------------------------------- apps

  List<AppInfo> get apps => _visible;
  int get totalCount => _apps.length;
  String get query => _query;
  AppFilter get filter => _filter;
  AppSort get sort => _sort;

  Future<void> loadApps() async {
    if (loading) return;
    loading = true;
    notifyListeners();
    try {
      _apps = await Native.getApps();
      selection.removeWhere((p) => !_apps.any((a) => a.package == p));
    } catch (_) {
      _apps = const [];
    }
    _recompute();
    loading = false;
    notifyListeners();
  }

  void setQuery(String q) {
    _query = q;
    _recompute();
    notifyListeners();
  }

  void setFilter(AppFilter f) {
    _filter = f;
    _recompute();
    notifyListeners();
  }

  void setSort(AppSort s) {
    _sort = s;
    _recompute();
    notifyListeners();
  }

  void _recompute() {
    final q = _query.trim().toLowerCase();
    final list = _apps.where((a) {
      if (_filter == AppFilter.user && a.system) return false;
      if (_filter == AppFilter.system && !a.system) return false;
      if (q.isEmpty) return true;
      return a.name.toLowerCase().contains(q) || a.package.toLowerCase().contains(q);
    }).toList();

    int cmp(AppInfo a, AppInfo b) {
      switch (_sort) {
        case AppSort.name:
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case AppSort.size:
          return b.size.compareTo(a.size);
        case AppSort.installed:
          return b.first.compareTo(a.first);
        case AppSort.updated:
          return b.last.compareTo(a.last);
      }
    }

    list.sort(cmp);
    _visible = list;
  }

  AppInfo? byPackage(String pkg) {
    for (final a in _apps) {
      if (a.package == pkg) return a;
    }
    return null;
  }

  // ---------------------------------------------------------------- sélection

  bool get selecting => selection.isNotEmpty;

  void toggleSelect(String pkg) {
    if (!selection.remove(pkg)) selection.add(pkg);
    notifyListeners();
  }

  void clearSelection() {
    selection.clear();
    notifyListeners();
  }

  void selectAllVisible() {
    selection.addAll(_visible.map((a) => a.package));
    notifyListeners();
  }

  // ---------------------------------------------------------------- icônes

  Future<Uint8List?> iconFor(String pkg) => _icons.putIfAbsent(pkg, () => Native.getIcon(pkg));
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope manquant');
    return scope!.notifier!;
  }

  /// Lecture sans abonnement aux changements.
  static AppState read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    return scope!.notifier!;
  }
}
