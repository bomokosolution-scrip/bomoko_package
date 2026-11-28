import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../core/models.dart';
import '../core/native.dart';
import '../core/theme.dart';
import 'explorer_page.dart';
import 'signature_card.dart';
import 'widgets.dart';

class DetailPage extends StatefulWidget {
  final AppInfo app;
  const DetailPage({super.key, required this.app});

  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> {
  late final Future<AppDetails> _details = Native.getDetails(widget.app.package).then((d) {
    if (mounted) setState(() => _loaded = d);
    return d;
  });
  bool _exporting = false;
  late bool _enabled = widget.app.enabled;
  AppDetails? _loaded;

  Future<void> _export() async {
    final s = AppScope.read(context);
    setState(() => _exporting = true);
    String msg;
    try {
      final path = await Native.export(widget.app.package);
      msg = s.tr('export_done', {'p': path ?? ''});
    } on PlatformException catch (e) {
      msg = e.code == 'permission' ? s.tr('export_permission') : s.tr('export_failed');
    }
    if (!mounted) return;
    setState(() => _exporting = false);
    showSnack(context, msg);
  }

  void _openExplorer() {
    final d = _loaded;
    final paths = d == null ? <String>[] : [d.sourceDir, ...d.splits];
    if (paths.isEmpty) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ExplorerPage(title: widget.app.name, paths: paths),
    ));
  }

  Future<void> _root(String action) async {
    final s = AppScope.read(context);
    final ok = await Native.rootAction(widget.app.package, action);
    if (!mounted) return;
    showSnack(context, ok ? s.tr('root_done') : s.tr('root_failed'));
    if (!ok) return;
    if (action == 'disable') setState(() => _enabled = false);
    if (action == 'enable') setState(() => _enabled = true);
    if (action == 'uninstall') {
      await s.loadApps();
      if (mounted) Navigator.of(context).pop();
    } else {
      s.loadApps();
    }
  }

  Future<void> _uninstall() async {
    final s = AppScope.read(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(s.tr('uninstall_q', {'n': widget.app.name})),
        content: Text(widget.app.package),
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
    if (s.rootEnabled) {
      await _root('uninstall');
    } else {
      await Native.uninstall(widget.app.package);
    }
  }

  Future<void> _launch() async {
    final s = AppScope.read(context);
    final ok = await Native.launch(widget.app.package);
    if (!ok && mounted) showSnack(context, s.tr('cannot_open'));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final app = widget.app;
    final cs = Theme.of(context).colorScheme;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        body: Column(children: [
          // ---- en-tête dégradé
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: Brand.gradient,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(34)),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 20, 20),
                child: Column(children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  Hero(
                    tag: 'icon_${app.package}',
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(26),
                        boxShadow: [
                          BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 24, offset: const Offset(0, 10)),
                        ],
                      ),
                      child: AppIcon(package: app.package, name: app.name, size: 92),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    app.name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(app.package, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13)),
                  const SizedBox(height: 14),
                  Wrap(spacing: 8, runSpacing: 6, alignment: WrapAlignment.center, children: [
                    _headerChip('v${app.version.isEmpty ? '${app.code}' : app.version}'),
                    _headerChip(formatBytes(app.size)),
                    if (app.system) _headerChip(s.tr('system_badge')),
                  ]),
                ]),
              ),
            ),
          ),
          // ---- actions
          FadeSlideIn(
            delayMs: 120,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
              child: Row(children: [
                Expanded(child: _action(Icons.play_arrow_rounded, s.tr('open'), _launch)),
                const SizedBox(width: 8),
                Expanded(
                  child: _action(
                    Icons.ios_share_rounded,
                    s.tr('export'),
                    _exporting ? null : _export,
                    busy: _exporting,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: _action(Icons.settings_rounded, s.tr('app_settings'), () => Native.openSettings(app.package))),
                const SizedBox(width: 8),
                Expanded(child: _action(Icons.delete_outline_rounded, s.tr('uninstall'), _uninstall, danger: true)),
              ]),
            ),
          ),
          FadeSlideIn(
            delayMs: 180,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Row(children: [
                Expanded(child: _action(Icons.folder_zip_rounded, s.tr('explorer'), _loaded == null ? null : _openExplorer)),
                if (s.rootEnabled) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: _action(
                      _enabled ? Icons.toggle_on_rounded : Icons.toggle_off_rounded,
                      _enabled ? s.tr('disable') : s.tr('enable'),
                      () => _root(_enabled ? 'disable' : 'enable'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: _action(Icons.cleaning_services_rounded, s.tr('clear_data'), () => _root('clear'), danger: true)),
                  const SizedBox(width: 8),
                  Expanded(child: _action(Icons.stop_circle_rounded, s.tr('force_stop'), () => _root('stop'))),
                ] else
                  const Spacer(flex: 3),
              ]),
            ),
          ),
          // ---- onglets
          TabBar(
            dividerColor: Colors.transparent,
            indicatorSize: TabBarIndicatorSize.label,
            labelStyle: const TextStyle(fontWeight: FontWeight.w800),
            tabs: [
              Tab(text: s.tr('tab_info')),
              Tab(text: s.tr('tab_permissions')),
              Tab(text: s.tr('tab_components')),
            ],
          ),
          Expanded(
            child: FutureBuilder<AppDetails>(
              future: _details,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError || snap.data == null) {
                  return Center(child: Text('${snap.error}', style: TextStyle(color: cs.error)));
                }
                final d = snap.data!;
                return TabBarView(children: [
                  _InfoTab(app: app, d: d),
                  _PermissionsTab(d: d),
                  _ComponentsTab(d: d),
                ]);
              },
            ),
          ),
        ]),
      ),
    );
  }

  Widget _headerChip(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(t, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5)),
      );

  Widget _action(IconData icon, String label, VoidCallback? onTap, {bool danger = false, bool busy = false}) {
    final cs = Theme.of(context).colorScheme;
    final color = danger ? Colors.redAccent : cs.primary;
    return Material(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(children: [
            busy
                ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: color))
                : Icon(icon, color: color),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w700),
            ),
          ]),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ onglet Infos

class _InfoTab extends StatelessWidget {
  final AppInfo app;
  final AppDetails d;
  const _InfoTab({required this.app, required this.d});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final rows = <(String, String)>[
      (s.tr('package_id'), app.package),
      (s.tr('version'), '${app.version} (${app.code})'),
      (s.tr('sdk'), '${d.minSdk} / ${d.targetSdk}'),
      (s.tr('size'), formatBytes(app.size)),
      (s.tr('installed_on'), formatDate(app.first)),
      (s.tr('updated_on'), formatDate(app.last)),
      (s.tr('installer_src'), d.installer ?? s.tr('unknown')),
      (s.tr('apk_path'), d.sourceDir),
      if (d.splits.isNotEmpty) (s.tr('splits'), d.splits.join('\n')),
      (s.tr('data_dir'), d.dataDir),
      (s.tr('native_lib'), d.nativeLibDir),
    ];
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      itemCount: rows.length + 1,
      itemBuilder: (context, idx) {
        if (idx == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: FadeSlideIn(
              dy: 10,
              child: SignatureCard(signed: d.signed, cert: d.cert, schemes: d.schemes),
            ),
          );
        }
        final i = idx - 1;
        final (label, value) = rows[i];
        return FadeSlideIn(
          delayMs: i * 30,
          dy: 10,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SectionCard(
              padding: EdgeInsets.zero,
              child: InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: value));
                  showSnack(context, s.tr('copied'));
                },
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(value, style: const TextStyle(fontSize: 14)),
                  ]),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ------------------------------------------------------------------ onglet Permissions

class _PermissionsTab extends StatelessWidget {
  final AppDetails d;
  const _PermissionsTab({required this.d});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    if (d.permissions.isEmpty) {
      return Center(child: Text(s.tr('permissions_none'), style: TextStyle(color: cs.onSurfaceVariant)));
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      itemCount: d.permissions.length,
      itemBuilder: (context, i) {
        final p = d.permissions[i];
        final color = p.granted ? Colors.green : Colors.redAccent;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: SectionCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              Icon(p.granted ? Icons.verified_user_rounded : Icons.block_rounded, color: color, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.shortName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                  Text(p.name, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                ]),
              ),
              Pill(p.granted ? s.tr('granted') : s.tr('denied'), color: color),
            ]),
          ),
        );
      },
    );
  }
}

// ------------------------------------------------------------------ onglet Composants

class _ComponentsTab extends StatelessWidget {
  final AppDetails d;
  const _ComponentsTab({required this.d});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final groups = <(String, IconData, List<String>)>[
      (s.tr('activities'), Icons.web_asset_rounded, d.activities),
      (s.tr('services'), Icons.miscellaneous_services_rounded, d.services),
      (s.tr('receivers'), Icons.sensors_rounded, d.receivers),
      (s.tr('providers'), Icons.storage_rounded, d.providers),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        for (final (title, icon, items) in groups)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SectionCard(
              padding: EdgeInsets.zero,
              child: Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
                  title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  trailing: Pill('${items.length}'),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                  collapsedShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final n in items)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: SelectableText(n, style: const TextStyle(fontSize: 12.5)),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
