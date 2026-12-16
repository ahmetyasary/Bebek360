import 'package:flutter/material.dart';

/// Açılışta oturum ve aile bilgisi yüklenirken gösterilir.
/// Yönlendirmeyi RootGate yapar; bu ekran yalnızca görseldir.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.primary,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.child_care_outlined, size: 96, color: scheme.onPrimary),
            const SizedBox(height: 24),
            CircularProgressIndicator(color: scheme.onPrimary),
            const SizedBox(height: 16),
            Text(
              'Bebek360',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: scheme.onPrimary,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
