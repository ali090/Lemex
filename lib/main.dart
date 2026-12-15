import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:media_kit/media_kit.dart';

import 'core/engine.dart';
import 'core/state.dart';
import 'core/theme.dart';
import 'ui/accounts.dart';
import 'ui/shell.dart';
import 'ui/splash.dart';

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
        home: const Root(),
      ),
    );
  }
}

/// Splash, then profile creation / selection, then the app.
class Root extends StatefulWidget {
  const Root({super.key});

  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> {
  bool _splash = true;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 3), _showCrash);
  }

  Future<void> _showCrash() async {
    final c = await Engine.lastCrash();
    if (c == null || c.isEmpty || !mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Crash report'),
        content: SingleChildScrollView(
          child: SelectableText(c, style: const TextStyle(fontSize: 11)),
        ),
        actions: [
          TextButton(
            onPressed: () => Clipboard.setData(ClipboardData(text: c)),
            child: const Text('Copy'),
          ),
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final Widget child;
        if (_splash) {
          child = SplashPage(
              key: const ValueKey('splash'),
              onDone: () => setState(() => _splash = false));
        } else if (app.accounts.isEmpty) {
          child = const WelcomePage(key: ValueKey('welcome'));
        } else if (!app.signedIn) {
          child = const AccountPicker(key: ValueKey('picker'));
        } else {
          child = Shell(key: ValueKey('shell-${app.current?.id}'));
        }
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 450),
          child: child,
        );
      },
    );
  }
}
