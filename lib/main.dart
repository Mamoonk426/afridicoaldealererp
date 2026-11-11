import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/theme/app_theme.dart';
import 'core/security/security_log_sanitizer.dart';
import 'core/widgets/widget_gallery_screen.dart';
import 'core/supabase_client/client/supabase_environment.dart';
import 'core/supabase_client/providers/supabase_providers.dart';
import 'core/supabase_client/services/supabase_service.dart';
import 'app/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Attach global secret redaction and log sanitization (CT-019 / SEC §6)
  FlutterError.onError = (FlutterErrorDetails details) {
    final sanitizedMessage = SecurityLogSanitizer.sanitize(
      details.exceptionAsString(),
    );
    final sanitizedStack = details.stack != null
        ? SecurityLogSanitizer.sanitize(details.stack.toString())
        : null;
    developer.log(
      sanitizedMessage,
      name: 'FlutterError',
      error: sanitizedMessage,
      stackTrace: sanitizedStack != null
          ? StackTrace.fromString(sanitizedStack)
          : null,
    );
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    final sanitized = SecurityLogSanitizer.sanitize(error.toString());
    developer.log(
      sanitized,
      name: 'PlatformDispatcher',
      error: sanitized,
      stackTrace: stack,
    );
    return true;
  };

  await SupabaseEnvironment.load();
  final supabaseService = SupabaseService();
  await supabaseService.initialize();
  runApp(
    ProviderScope(
      overrides: [supabaseServiceProvider.overrideWithValue(supabaseService)],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ACD ERP',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const SplashScreen(),
      routes: kDebugMode
          ? {WidgetGalleryScreen.routeName: (_) => const WidgetGalleryScreen()}
          : const {},
    );
  }
}
