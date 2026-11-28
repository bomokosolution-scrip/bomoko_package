import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_state.dart';
import '../core/native.dart';
import '../core/theme.dart';
import 'widgets.dart';

const _whatsapp = '243891989036';
const _whatsappDisplay = '+243 89 198 90 36';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Future<void> _openWhatsApp(BuildContext context) async {
    final s = AppScope.read(context);
    final uri = Uri.parse('https://wa.me/$_whatsapp');
    bool ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok && context.mounted) showSnack(context, s.tr('whatsapp_failed'));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverAppBar.large(pinned: true, title: Text(s.tr('tab_settings'))),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              // ---- apparence
              FadeSlideIn(
                child: SectionCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _title(cs, Icons.palette_rounded, s.tr('appearance')),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<ThemeMode>(
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(value: ThemeMode.system, label: Text(s.tr('theme_auto')), icon: const Icon(Icons.brightness_auto_rounded)),
                          ButtonSegment(value: ThemeMode.light, label: Text(s.tr('theme_light')), icon: const Icon(Icons.light_mode_rounded)),
                          ButtonSegment(value: ThemeMode.dark, label: Text(s.tr('theme_dark')), icon: const Icon(Icons.dark_mode_rounded)),
                        ],
                        selected: {s.themeMode},
                        onSelectionChanged: (v) => s.setTheme(v.first),
                      ),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              // ---- langue
              FadeSlideIn(
                delayMs: 80,
                child: SectionCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _title(cs, Icons.language_rounded, s.tr('language')),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<String>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: 'fr', label: Text('Français')),
                          ButtonSegment(value: 'en', label: Text('English')),
                        ],
                        selected: {s.lang},
                        onSelectionChanged: (v) => s.setLang(v.first),
                      ),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              // ---- mode root
              FadeSlideIn(
                delayMs: 130,
                child: SectionCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: Icon(Icons.security_rounded, color: cs.primary),
                    title: Text(s.tr('root_mode'), style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text(s.tr('root_mode_sub'), style: const TextStyle(fontSize: 12.5)),
                    value: s.rootEnabled,
                    onChanged: (v) async {
                      if (!v) {
                        s.setRoot(false);
                        return;
                      }
                      final ok = await Native.rootAvailable();
                      if (!context.mounted) return;
                      if (ok) {
                        s.setRoot(true);
                      } else {
                        showSnack(context, s.tr('root_unavailable'));
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // ---- dossier d'export
              FadeSlideIn(
                delayMs: 160,
                child: SectionCard(
                  child: Row(children: [
                    Icon(Icons.folder_special_rounded, color: cs.primary),
                    const SizedBox(width: 12),
                    Expanded(child: Text(s.tr('export_folder'), style: const TextStyle(fontWeight: FontWeight.w600))),
                  ]),
                ),
              ),
              const SizedBox(height: 18),
              // ---- développeur
              FadeSlideIn(
                delayMs: 240,
                child: GradientCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Image.asset('assets/logo.png', width: 58, height: 58),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(
                            s.tr('developed_by'),
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 12.5),
                          ),
                          const Text(
                            'Bomoko Solution',
                            style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800),
                          ),
                        ]),
                      ),
                    ]),
                    const SizedBox(height: 16),
                    Row(children: [
                      const Icon(Icons.phone_rounded, color: Colors.white, size: 18),
                      const SizedBox(width: 8),
                      const Text(
                        _whatsappDisplay,
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                    ]),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF25D366),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: () => _openWhatsApp(context),
                        icon: const Icon(Icons.chat_rounded),
                        label: Text(s.tr('contact_whatsapp')),
                      ),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 22),
              Center(
                child: Text(
                  'Bomoko Package  •  v1.0.0\ncom.bomoko.package',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5, height: 1.5),
                ),
              ),
            ]),
          ),
        ),
      ],
    );
  }

  Widget _title(ColorScheme cs, IconData icon, String text) => Row(children: [
        Icon(icon, color: cs.primary, size: 20),
        const SizedBox(width: 10),
        Text(text, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
      ]);
}
