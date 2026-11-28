import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/theme.dart';

/// Icône d'application chargée à la demande (avec cache et fondu).
class AppIcon extends StatelessWidget {
  final String package;
  final String name;
  final double size;
  const AppIcon({super.key, required this.package, required this.name, this.size = 48});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.read(context);
    final radius = BorderRadius.circular(size * 0.26);
    return SizedBox(
      width: size,
      height: size,
      child: FutureBuilder<Uint8List?>(
        future: state.iconFor(package),
        builder: (context, snap) {
          final bytes = snap.data;
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: bytes != null
                ? ClipRRect(
                    key: const ValueKey('img'),
                    borderRadius: radius,
                    child: Image.memory(
                      bytes,
                      width: size,
                      height: size,
                      gaplessPlayback: true,
                      filterQuality: FilterQuality.medium,
                    ),
                  )
                : Container(
                    key: const ValueKey('ph'),
                    decoration: BoxDecoration(
                      borderRadius: radius,
                      color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.14),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                      style: TextStyle(
                        fontSize: size * 0.42,
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
          );
        },
      ),
    );
  }
}

/// Apparition en fondu + glissement vertical, avec délai.
class FadeSlideIn extends StatelessWidget {
  final Widget child;
  final int delayMs;
  final int durationMs;
  final double dy;
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delayMs = 0,
    this.durationMs = 420,
    this.dy = 18,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: durationMs + delayMs),
      curve: Interval(delayMs / (durationMs + delayMs), 1, curve: Curves.easeOutCubic),
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(0, (1 - t) * dy), child: child),
      ),
      child: child,
    );
  }
}

/// Petite pastille d'information.
class Pill extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color? color;
  const Pill(this.text, {super.key, this.icon, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: c), const SizedBox(width: 4)],
        Text(text, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c)),
      ]),
    );
  }
}

/// Carte à fond dégradé de la marque.
class GradientCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  const GradientCard({super.key, required this.child, this.padding = const EdgeInsets.all(20), this.radius = 28});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: Brand.gradient,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: Brand.violet.withValues(alpha: 0.35),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Conteneur de section avec fond de surface arrondi.
class SectionCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const SectionCard({super.key, required this.child, this.padding = const EdgeInsets.all(16)});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF16162A) : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: dark ? 0.35 : 0.5),
        ),
      ),
      child: child,
    );
  }
}

void showSnack(BuildContext context, String msg) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(content: Text(msg)));
}
