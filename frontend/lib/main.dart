import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/login_screen.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding_screen.dart';
import 'services/settings_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Never crash on unexpected errors: log them and keep the app running.
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
  };
  WidgetsBinding.instance.platformDispatcher.onError = (Object error, StackTrace stack) {
    debugPrint('Uncaught async error: $error\n$stack');
    return true;
  };
  if (kReleaseMode) {
    ErrorWidget.builder = (FlutterErrorDetails details) => const _FriendlyErrorWidget();
  }

  await SettingsService.init();
  try {
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  } catch (_) {
    // Orientation lock is optional (not supported on every platform).
  }

  runApp(const SkinAssistantApp());
}

class SkinAssistantApp extends StatelessWidget {
  const SkinAssistantApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AI Skin Image Assistant',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: !SettingsService.disclaimerAccepted
          ? const OnboardingScreen()
          : (SettingsService.isLoggedIn ? const MainShell() : const LoginScreen()),
    );
  }
}

class _FriendlyErrorWidget extends StatelessWidget {
  const _FriendlyErrorWidget();

  @override
  Widget build(BuildContext context) {
    return const Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: AppColors.slate50,
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Something went wrong displaying this section.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.slate500, fontSize: 12),
            ),
          ),
        ),
      ),
    );
  }
}
