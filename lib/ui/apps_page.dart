import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../core/models.dart';
import '../core/native.dart';
import 'detail_page.dart';
import 'widgets.dart';

class AppsPage extends StatefulWidget {
  const AppsPage({super.key});

  @override
  State<AppsPage> createState() => _AppsPageState();
}

class _AppsPageState extends State<AppsPage> {
  final _search = TextEditingController();
  bool _exporting = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _exportSelected() async {
    final s = AppScope.read(context);
    final pkgs = s.selection.toList();
    setState(() => _exporting = true);
    var ok = 0;
    String? permissionMsg;
    for (final p in pkgs) {
      try {
        await Native.export(p);
        ok++;
      } on PlatformException catch (e) {
        if (e.code == 'permission') {
          permissionMsg = s.tr('export_permission');
          break;
        }
      }
    }
    if (!mounted) return;
    setState(() => _exporting = false);
    s.clearSelection();
    showSnack(context, permissionMsg ?? s.tr('export_batch_done', {'n': '$ok'}));
  }

  Future<void> _uninstallSelected() async {
    final s = AppScope.read(context);
    final pkgs = s.selection.toList();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(s.tr('uninstall_batch_q', {'n': '${pkgs.length}'})),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.tr('cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.tr('uninstall')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _exporting = true);
    var done = 0;
    for (final p in pkgs) {
      try {
        final success = s.rootEnabled ? await Native.rootAction(p, 'uninstall') : await Native.uninstallForResult(p);
        if (success) done++;
      } on PlatformException catch (_) {
        break;
      }
    }
    if (!mounted) return;
    setState(() => _exporting = false);
    s.clearSelection();
    await s.loadApps();
    if (mounted) showSnack(context, s.tr('uninstall_batch_done', {'n': '$done'}));
  }

  void _openDetails(AppInfo app) {
    Navigator.of(context).push(PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 380),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (_, __, ___) => DetailPage(app: app),
      transitionsBuilder: (_, a, __, child) {
        final curved = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero).animate(curved),
            child: child,
          ),
        );
      },
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final apps = s.apps;

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: s.loadApps,
          edgeOffset: 120,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            slivers: [
              SliverAppBar.large(
                pinned: true,
                title: Text(s.tr('tab_apps')),
                actions: [
                  PopupMenuButton<AppSort>(
                    icon: const Icon(Icons.sort_rounded),
                    initialValue: s.sort,
                    onSelected: s.setSort,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    itemBuilder: (_) => [
                      PopupMenuItem(value: AppSort.name, child: Text(s.tr('sort_name'))),
                      PopupMenuItem(value: AppSort.size, child: Text(s.tr('sort_size'))),
                      PopupMenuItem(value: AppSort.installed, child: Text(s.tr('sort_installed'))),
                      PopupMenuItem(value: AppSort.updated, child: Text(s.tr('sort_updated'))),
                    ],
                  ),
                  const SizedBox(width: 4),
                ],
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _SearchField(controller: _search, hint: s.tr('search_hint'), onChanged: s.setQuery),
                      const SizedBox(height: 12),
                      Row(children: [
                        for (final f in AppFilter.values) ...[
                          ChoiceChip(
                            label: Text(s.tr(switch (f) {
                              AppFilter.user => 'filter_user',
                              AppFilter.system => 'filter_system',
                              AppFilter.all => 'filter_all',
                            })),
                            selected: s.filter == f,
                            onSelected: (_) => s.setFilter(f),
                            showCheckmark: false,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          ),
                          const SizedBox(width: 8),
                        ],
                        const Spacer(),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: Text(
                            s.tr('apps_count', {'n': '${apps.length}'}),
                            key: ValueKey(apps.length),
                            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ]),
                    ],
                  ),
                ),
              ),
              if (s.loading && apps.isEmpty)
                const SliverFillRemaining(hasScrollBody: false, child: Center(child: CircularProgressIndicator()))
              else if (apps.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.search_off_rounded, size: 56, color: cs.onSurfaceVariant.withValues(alpha: 0.6)),
                      const SizedBox(height: 12),
                      Text(s.tr('no_results'), style: TextStyle(color: cs.onSurfaceVariant)),
                    ]),
                  ),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(12, 4, 12, s.selecting ? 110 : 24),
                  sliver: SliverList.builder(
                    itemCount: apps.length,
                    findChildIndexCallback: (key) {
                      if (key is ValueKey<String>) {
                        final i = apps.indexWhere((a) => a.package == key.value);
                        return i < 0 ? null : i;
                      }
                      return null;
                    },
                    itemBuilder: (context, i) {
                      final app = apps[i];
                      final tile = AppTile(
                        key: ValueKey(app.package),
                        app: app,
                        selected: s.selection.contains(app.package),
                        selecting: s.selecting,
                        onTap: () => s.selecting ? s.toggleSelect(app.package) : _openDetails(app),
                        onLongPress: () {
                          HapticFeedback.mediumImpact();
                          s.toggleSelect(app.package);
                        },
                      );
                      // animation d'entrée seulement pour les premiers éléments
                      return i < 12 ? FadeSlideIn(key: ValueKey('a${app.package}'), delayMs: i * 35, child: tile) : tile;
                    },
                  ),
                ),
            ],
          ),
        ),
        // barre de sélection animée
        Positioned(
          left: 16,
          right: 16,
          bottom: 14,
          child: AnimatedSlide(
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            offset: s.selecting ? Offset.zero : const Offset(0, 2),
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 220),
              opacity: s.selecting ? 1 : 0,
              child: IgnorePointer(
                ignoring: !s.selecting,
                child: _SelectionBar(exporting: _exporting, onExport: _exportSelected, onUninstall: _uninstallSelected),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  const _SearchField({required this.controller, required this.hint, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (_, v, __) => AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: v.text.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      controller.clear();
                      onChanged('');
                    },
                  ),
          ),
        ),
        filled: true,
        fillColor: dark ? const Color(0xFF181830) : Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.5)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.5)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: cs.primary, width: 1.6),
        ),
      ),
    );
  }
}

class _SelectionBar extends StatelessWidget {
  final bool exporting;
  final VoidCallback onExport;
  final VoidCallback onUninstall;
  const _SelectionBar({required this.exporting, required this.onExport, required this.onUninstall});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return Material(
      color: const Color(0xFF1F1B3A),
      elevation: 10,
      borderRadius: BorderRadius.circular(22),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(children: [
          IconButton(
            icon: const Icon(Icons.close_rounded, color: Colors.white),
            onPressed: s.clearSelection,
          ),
          Expanded(
            child: Text(
              s.tr('selected', {'n': '${s.selection.length}'}),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            tooltip: s.tr('select_all'),
            icon: const Icon(Icons.select_all_rounded, color: Colors.white),
            onPressed: s.selectAllVisible,
          ),
          IconButton(
            tooltip: s.tr('uninstall'),
            icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
            onPressed: exporting ? null : onUninstall,
          ),
          const SizedBox(width: 4),
          FilledButton.icon(
            onPressed: exporting ? null : onExport,
            icon: exporting
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.ios_share_rounded, size: 18),
            label: Text(s.tr('export')),
          ),
        ]),
      ),
    );
  }
}

class AppTile extends StatelessWidget {
  final AppInfo app;
  final bool selected;
  final bool selecting;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const AppTile({
    super.key,
    required this.app,
    required this.selected,
    required this.selecting,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = AppScope.read(context);
    return RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            color: selected ? cs.primary.withValues(alpha: 0.16) : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: selected ? cs.primary.withValues(alpha: 0.6) : Colors.transparent),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            onLongPress: onLongPress,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              child: Row(children: [
                Stack(clipBehavior: Clip.none, children: [
                  Hero(
                    tag: 'icon_${app.package}',
                    child: Opacity(
                      opacity: app.enabled ? 1 : 0.45,
                      child: AppIcon(package: app.package, name: app.name, size: 50),
                    ),
                  ),
                  Positioned(
                    right: -4,
                    bottom: -4,
                    child: AnimatedScale(
                      scale: selected ? 1 : 0,
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutBack,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(color: cs.primary, shape: BoxShape.circle),
                        child: Icon(Icons.check_rounded, size: 14, color: cs.onPrimary),
                      ),
                    ),
                  ),
                ]),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      app.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      app.package,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 5),
                    Wrap(spacing: 6, runSpacing: 4, children: [
                      Pill('v${app.version.isEmpty ? app.code : app.version}', color: cs.secondary),
                      Pill(formatBytes(app.size)),
                      if (app.system) Pill(s.tr('system_badge'), color: Colors.orange),
                      if (!app.enabled) Pill(s.tr('disabled_badge'), color: Colors.redAccent),
                    ]),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant.withValues(alpha: 0.6)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
