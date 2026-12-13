import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:media_kit/media_kit.dart';

import 'core/state.dart';
import 'core/theme.dart';
import 'ui/age_gate.dart';
import 'ui/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  await app.init();
  runApp(const LemexApp());
}

class LemexApp extends StatelessWidget {
  const LemexApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => MaterialApp(
        title: 'Lemex',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(
          accent: accentById(app.accentId).color,
          oled: app.oled,
          light: app.light,
        ),
        locale: Locale(app.lang),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: app.ageOk ? const Shell() : const AgeGate(),
      ),
    );
  }
}
