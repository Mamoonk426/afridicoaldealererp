import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/theme/app_theme.dart';
import 'core/supabase_client/client/supabase_environment.dart';
import 'core/supabase_client/providers/supabase_providers.dart';
import 'core/supabase_client/services/supabase_service.dart';
import 'features/authentication/ui/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
      title: 'Coal Trading ERP',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const LoginScreen(),
    );
  }
}
