import 'dart:ui' show Size;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:afridicoaldealererp/features/authentication/ui/login_screen.dart';

void main() {
  testWidgets('first Stitch screen renders the desktop login UI', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: LoginScreen())));

    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('Sign in to access your business workspace.'), findsOneWidget);
    expect(find.textContaining('Every Trade. Every Transaction.'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Unlock with PIN'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));
  });
}
