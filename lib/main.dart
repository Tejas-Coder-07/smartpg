import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/config/app_mode.dart';
import 'core/demo/demo_backend.dart';
import 'firebase_options.dart';

Future<void> main() async {
  // Anything that goes wrong is shown on screen instead of leaving the
  // phone on a black launch screen with no clue why.
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    // In release builds a widget that throws is drawn as an empty grey or
    // black box. Show the actual error text instead.
    ErrorWidget.builder = (details) => Material(
          color: const Color(0xFFFFF3F3),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Something broke while drawing this screen:\n\n'
              '${details.exceptionAsString()}',
              style: const TextStyle(color: Color(0xFFB00020), fontSize: 13),
            ),
          ),
        );

    try {
      if (kDemoMode) {
        // Sample data in memory; no Firebase project needed.
        await DemoBackend.instance.start();
      } else {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
    } catch (error, stack) {
      debugPrint('Startup failed: $error\n$stack');
      runApp(_StartupErrorApp(error: error, stack: stack));
      return;
    }

    runApp(const ProviderScope(child: SmartPgApp()));
  }, (error, stack) {
    debugPrint('Uncaught error: $error\n$stack');
  });
}

/// Shown when the app can't start, so the reason is visible on the phone.
class _StartupErrorApp extends StatelessWidget {
  const _StartupErrorApp({required this.error, required this.stack});

  final Object error;
  final StackTrace stack;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: SelectableText(
              'SmartPG could not start.\n\n$error\n\n$stack',
              style: const TextStyle(color: Colors.black87, fontSize: 13),
            ),
          ),
        ),
      ),
    );
  }
}
