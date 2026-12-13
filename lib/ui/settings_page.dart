import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/state.dart';
import '../core/theme.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('settings'))),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final cs = Theme.of(context).colorScheme;
          return ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              _title(context, tr('appearance')),
              ListTile(
                title: Text(tr('language')),
                trailing: SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 'ar', label: Text('العربية')),
                    ButtonSegment(value: 'en', label: Text('English')),
                  ],
                  selected: {app.lang},
                  onSelectionChanged: (s) => app.setLang(s.first),
                ),
              ),
              ListTile(title: Text(tr('accent'))),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final a in accents)
                      GestureDetector(
                        onTap: () => app.setAccent(a.id),
                        child: Tooltip(
                          message: app.lang == 'ar' ? a.ar : a.en,
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: a.color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: app.accentId == a.id
                                    ? cs.onSurface
                                    : Colors.transparent,
                                width: 3,
                              ),
                            ),
                            child: app.accentId == a.id
                                ? const Icon(Icons.check, color: Colors.white)
                                : null,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              SwitchListTile(
                title: Text(tr('lightTheme')),
                value: app.light,
                onChanged: app.setLight,
              ),
              SwitchListTile(
                title: Text(tr('oled')),
                value: app.oled,
                onChanged: app.light ? null : app.setOled,
              ),
              _title(context, '18+'),
              ListTile(
                leading: const Icon(Icons.verified_user_outlined),
                title: Text(tr('resetAge')),
                onTap: app.resetAge,
              ),
              _title(context, tr('about')),
              const ListTile(title: Text('Lemex 1.0.0')),
              ListTile(
                title: Text(tr('libs')),
                subtitle: const Text(
                  'Flutter · media_kit · cached_network_image · http · '
                  'shared_preferences · path_provider · scrollable_positioned_list · '
                  'quickjs-kt · Jsoup · OkHttp · CloudStream library (optional)',
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _title(BuildContext context, String s) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 4),
        child: Text(s,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w700)),
      );
}
