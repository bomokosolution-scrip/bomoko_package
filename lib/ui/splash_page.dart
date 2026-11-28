import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import 'home_shell.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  @override
  void initState() {
    super.initState();
    _c.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final state = AppScope.read(context);
      final minDelay = Future<void>.delayed(const Duration(milliseconds: 1700));
      await Future.wait([state.loadApps(), minDelay]);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, __, ___) => const HomeShell(),
        transitionsBuilder: (_, a, __, child) => FadeTransition(
          opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
          child: child,
        ),
      ));
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final logoScale = CurvedAnimation(parent: _c, curve: const Interval(0, 0.6, curve: Curves.elasticOut));
    final textFade = CurvedAnimation(parent: _c, curve: const Interval(0.45, 1, curve: Curves.easeOut));

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: Brand.gradient),
        width: double.infinity,
        child: SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 3),
              ScaleTransition(
                scale: logoScale,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(44),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.28),
                        blurRadius: 40,
                        offset: const Offset(0, 20),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(44),
                    child: Image.asset('assets/logo.png', width: 156, height: 156),
                  ),
                ),
              ),
              const SizedBox(height: 32),
              FadeTransition(
                opacity: textFade,
                child: SlideTransition(
                  position: Tween<Offset>(begin: const Offset(0, 0.4), end: Offset.zero).animate(textFade),
                  child: Column(children: [
                    const Text(
                      'Bomoko Package',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      state.tr('tagline'),
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 15),
                    ),
                  ]),
                ),
              ),
              const Spacer(flex: 3),
              FadeTransition(
                opacity: textFade,
                child: Column(children: [
                  const SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(strokeWidth: 2.6, color: Colors.white),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Bomoko Solution',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 28),
            ],
          ),
        ),
      ),
    );
  }
}
