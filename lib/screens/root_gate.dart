import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/family_provider.dart';
import 'family_setup_screen.dart';
import 'home_screen.dart';
import 'login_screen.dart';
import 'splash_screen.dart';

/// Uygulamanın kök ekranı: oturum ve aile durumuna göre doğru ekranı seçer.
/// Giriş / aile kurma sonrası yönlendirme yapmaya gerek yok; FamilyProvider
/// durumu değişince bu widget kendiliğinden yeni ekrana geçer.
class RootGate extends StatelessWidget {
  const RootGate({super.key});

  @override
  Widget build(BuildContext context) {
    final family = context.watch<FamilyProvider>();

    final Widget child;
    if (family.error != null) {
      child = _ErrorView(onRetry: family.retry);
    } else {
      switch (family.status) {
        case FamilyStatus.loading:
          child = const SplashScreen();
        case FamilyStatus.signedOut:
          child = const LoginScreen();
        case FamilyStatus.noFamily:
          child = const FamilySetupScreen();
        case FamilyStatus.ready:
          child = const HomeScreen();
      }
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      switchInCurve: Curves.easeOutCubic,
      child: KeyedSubtree(
        key: ValueKey(family.error != null ? 'error' : family.status),
        child: child,
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final Future<void> Function() onRetry;
  const _ErrorView({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_outlined, size: 48, color: scheme.primary),
              const SizedBox(height: 16),
              Text(
                'Aile bilgileri yüklenemedi.\nİnternet bağlantını kontrol et.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: onRetry,
                child: const Text('Tekrar dene'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
