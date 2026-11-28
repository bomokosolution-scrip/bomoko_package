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

enum _Phase { idle, picked, installing, done }

class InstallerPage extends StatefulWidget {
  const InstallerPage({super.key});

  @override
  State<InstallerPage> createState() => _InstallerPageState();
}

class _InstallerPageState extends State<InstallerPage> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);

  _Phase _phase = _Phase.idle;
  PickedFile? _file;
  InstallResult? _result;
  ApkInspect? _info;
  bool _inspecting = false;
  bool _inspectFailed = false;

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    try {
      final f = await Native.pickFile();
      if (f == null || !mounted) return;
      setState(() {
        _file = f;
        _result = null;
        _info = null;
        _inspectFailed = false;
        _inspecting = true;
        _phase = _Phase.picked;
      });
      try {
        final info = await Native.inspect(f.path);
        if (mounted) setState(() => _info = info);
      } catch (_) {
        if (mounted) setState(() => _inspectFailed = true);
      }
      if (mounted) setState(() => _inspecting = false);
    } on PlatformException catch (_) {
      // sélection annulée ou en cours : rien à faire
    }
  }

  Future<void> _install() async {
    final s = AppScope.read(context);
    final f = _file;
    if (f == null) return;

    if (!await Native.canInstall()) {
      if (!mounted) return;
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(s.tr('allow_sources_title')),
          content: Text(s.tr('allow_sources_body')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.tr('cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.tr('open_settings'))),
          ],
        ),
      );
      if (go == true) await Native.openInstallSettings();
      return;
    }

    setState(() => _phase = _Phase.installing);
    InstallResult r;
    try {
      r = s.rootEnabled && f.name.toLowerCase().endsWith('.apk')
          ? await Native.rootInstall(f.path)
          : await Native.install(f.path);
    } on PlatformException catch (e) {
      r = InstallResult(1, e.message ?? '');
    }
    if (!mounted) return;
    setState(() {
      _result = r;
      _phase = _Phase.done;
    });
    if (r.success) AppScope.read(context).loadApps();
  }

  String _message(AppState s, InstallResult r) {
    switch (r.code) {
      case 0:
        return s.tr('install_ok');
      case 3:
        return s.tr('install_cancelled');
      case 2:
        return s.tr('install_blocked');
      case 4:
        return s.tr('install_invalid');
      case 5:
        return s.tr('install_conflict');
      case 6:
        return s.tr('install_storage');
      case 7:
        return s.tr('install_incompatible');
      default:
        return s.tr('install_failed');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverAppBar.large(pinned: true, title: Text(s.tr('tab_installer'))),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              FadeSlideIn(
                child: GradientCard(
                  padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
                  child: Column(children: [
                    AnimatedBuilder(
                      animation: _pulse,
                      builder: (context, child) {
                        final t = Curves.easeInOut.transform(_pulse.value);
                        return Stack(alignment: Alignment.center, children: [
                          Container(
                            width: 104 + 22 * t,
                            height: 104 + 22 * t,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.10 + 0.08 * (1 - t)),
                            ),
                          ),
                          child!,
                        ]);
                      },
                      child: Container(
                        width: 84,
                        height: 84,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.22),
                        ),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 350),
                          transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                          child: Icon(
                            switch (_phase) {
                              _Phase.idle => Icons.file_download_rounded,
                              _Phase.picked => Icons.inventory_2_rounded,
                              _Phase.installing => Icons.downloading_rounded,
                              _Phase.done => (_result?.success ?? false)
                                  ? Icons.check_circle_rounded
                                  : Icons.error_outline_rounded,
                            },
                            key: ValueKey('${_phase.name}${_result?.code}'),
                            size: 44,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: Column(
                        key: ValueKey('${_phase.name}${_file?.name}'),
                        children: [
                          Text(
                            switch (_phase) {
                              _Phase.idle => s.tr('installer_title'),
                              _Phase.picked => _file?.name ?? '',
                              _Phase.installing => s.tr('installing'),
                              _Phase.done => _result == null ? '' : _message(s, _result!),
                            },
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _phase == _Phase.idle
                                ? s.tr('installer_sub')
                                : (_file == null ? '' : formatBytes(_file!.size)),
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.85)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    if (_phase == _Phase.installing)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: const LinearProgressIndicator(
                          minHeight: 6,
                          backgroundColor: Colors.white24,
                          color: Colors.white,
                        ),
                      )
                    else
                      Row(children: [
                        if (_phase == _Phase.picked) ...[
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: Brand.violet,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                              ),
                              onPressed: _install,
                              icon: const Icon(Icons.rocket_launch_rounded),
                              label: Text(s.tr('install_now')),
                            ),
                          ),
                          const SizedBox(width: 10),
                          IconButton.filledTonal(
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.white24,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: _pick,
                            icon: const Icon(Icons.folder_open_rounded),
                          ),
                        ] else
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: Brand.violet,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                              ),
                              onPressed: _pick,
                              icon: const Icon(Icons.folder_open_rounded),
                              label: Text(_phase == _Phase.done ? s.tr('another_file') : s.tr('pick_file')),
                            ),
                          ),
                      ]),
                  ]),
                ),
              ),
              if (_phase != _Phase.idle) ...[
                const SizedBox(height: 18),
                _inspectSection(s, cs),
              ],
              const SizedBox(height: 18),
              FadeSlideIn(
                delayMs: 150,
                child: SectionCard(
                  child: Column(children: [
                    _format(cs, '.apk', 'APK', Icons.android_rounded),
                    const Divider(height: 20),
                    _format(cs, '.apks / .xapk / .apkm', 'Bundles (split APK)', Icons.layers_rounded),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ],
    );
  }

  Widget _inspectSection(AppState s, ColorScheme cs) {
    if (_inspecting) {
      return SectionCard(
        child: Row(children: [
          const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4)),
          const SizedBox(width: 14),
          Text(s.tr('inspecting')),
        ]),
      );
    }
    final i = _info;
    if (i == null) {
      return _inspectFailed
          ? SectionCard(child: Text(s.tr('install_invalid'), style: TextStyle(color: cs.error)))
          : const SizedBox.shrink();
    }
    return Column(children: [
      FadeSlideIn(
        dy: 10,
        child: SectionCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(i.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(i.package, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: [
              Pill('v${i.version.isEmpty ? i.code : i.version}', color: cs.secondary),
              Pill('SDK ${i.minSdk} → ${i.targetSdk}'),
              Pill(
                i.installed ? s.tr('installed_already') : s.tr('new_app'),
                color: i.installed ? Colors.orange : Colors.green,
              ),
            ]),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.folder_zip_rounded),
                label: Text(s.tr('explorer')),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => ExplorerPage(title: i.name, paths: [i.apkPath]),
                )),
              ),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      FadeSlideIn(
        delayMs: 100,
        dy: 10,
        child: SignatureCard(signed: i.signed, cert: i.cert, schemes: i.schemes),
      ),
    ]);
  }

  Widget _format(ColorScheme cs, String ext, String label, IconData icon) => Row(children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: cs.primary.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: cs.primary),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
            Text(ext, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
          ]),
        ),
      ]);
}
