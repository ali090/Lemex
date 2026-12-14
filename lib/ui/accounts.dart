import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/state.dart';
import 'splash.dart';

class AccountAvatar extends StatelessWidget {
  final Account account;
  final double size;
  const AccountAvatar({super.key, required this.account, this.size = 56});

  @override
  Widget build(BuildContext context) {
    final color = Color(accountColors[account.color % accountColors.length]);
    final letter = account.name.isEmpty ? '?' : account.name.characters.first.toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color, color.withAlpha(170)],
        ),
      ),
      child: Text(letter,
          style: TextStyle(
              color: Colors.white,
              fontSize: size * 0.42,
              fontWeight: FontWeight.w800)),
    );
  }
}

class _ColorRow extends StatelessWidget {
  final int selected;
  final ValueChanged<int> onPick;
  const _ColorRow({required this.selected, required this.onPick});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      alignment: WrapAlignment.center,
      children: [
        for (var i = 0; i < accountColors.length; i++)
          GestureDetector(
            onTap: () => onPick(i),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Color(accountColors[i]),
                shape: BoxShape.circle,
                border: Border.all(
                    color: selected == i
                        ? Theme.of(context).colorScheme.onSurface
                        : Colors.transparent,
                    width: 3),
              ),
            ),
          ),
      ],
    );
  }
}

/// First launch (or "add account"): creates a profile that lives only on this device.
class WelcomePage extends StatefulWidget {
  /// True when shown from inside the app (adds a back button, no intro text).
  final bool inApp;
  const WelcomePage({super.key, this.inApp = false});

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  final _name = TextEditingController();
  int _color = 0;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    await app.createAccount(_name.text, _color);
    if (mounted && widget.inApp) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final preview = Account('x', _name.text, _color);
    return Scaffold(
      appBar: widget.inApp ? AppBar(title: Text(tr('addAccount'))) : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!widget.inApp) ...[
                    const LemexMark(size: 84),
                    const SizedBox(height: 18),
                    Text(tr('welcomeTitle'),
                        textAlign: TextAlign.center,
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 10),
                    Text(tr('welcomeBody'),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 28),
                  ],
                  AccountAvatar(account: preview, size: 84),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _name,
                    textAlign: TextAlign.center,
                    maxLength: 20,
                    decoration: InputDecoration(
                      hintText: tr('accountName'),
                      counterText: '',
                    ),
                    onSubmitted: (_) => _create(),
                  ),
                  const SizedBox(height: 14),
                  _ColorRow(selected: _color, onPick: (i) => setState(() => _color = i)),
                  const SizedBox(height: 26),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _name.text.trim().isEmpty ? null : _create,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(tr('create')),
                      ),
                    ),
                  ),
                  if (!widget.inApp) ...[
                    const SizedBox(height: 14),
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: 'ar', label: Text('العربية')),
                        ButtonSegment(value: 'en', label: Text('English')),
                      ],
                      selected: {app.lang},
                      onSelectionChanged: (s) => app.setLang(s.first),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Who is watching?" shown when the device has more than one profile.
class AccountPicker extends StatelessWidget {
  const AccountPicker({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const LemexMark(size: 64),
                const SizedBox(height: 16),
                Text(tr('whoWatches'),
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 28),
                Wrap(
                  spacing: 22,
                  runSpacing: 22,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final a in app.accounts)
                      InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => app.signIn(a),
                        child: SizedBox(
                          width: 92,
                          child: Column(
                            children: [
                              AccountAvatar(account: a, size: 80),
                              const SizedBox(height: 8),
                              Text(a.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center),
                            ],
                          ),
                        ),
                      ),
                    InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const WelcomePage(inApp: true))),
                      child: SizedBox(
                        width: 92,
                        child: Column(
                          children: [
                            Container(
                              width: 80,
                              height: 80,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: Theme.of(context).colorScheme.outline),
                              ),
                              child: const Icon(Icons.add, size: 34),
                            ),
                            const SizedBox(height: 8),
                            Text(tr('addAccount'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Rename / recolor / delete profiles.
class ManageAccountsPage extends StatelessWidget {
  const ManageAccountsPage({super.key});

  Future<void> _edit(BuildContext context, Account a) async {
    final name = TextEditingController(text: a.name);
    var color = a.color;
    await showDialog<void>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setS) => AlertDialog(
          title: Text(tr('rename')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: name, maxLength: 20, autofocus: true),
              const SizedBox(height: 8),
              _ColorRow(selected: color, onPick: (i) => setS(() => color = i)),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text(tr('cancel'))),
            FilledButton(
              onPressed: () {
                app.updateAccount(a, name: name.text, color: color);
                Navigator.pop(c);
              },
              child: Text(tr('save')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _delete(BuildContext context, Account a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('deleteAccount')),
        content: Text('${a.name}\n\n${tr('deleteAccountBody')}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('delete'))),
        ],
      ),
    );
    if (ok == true) {
      await app.deleteAccount(a);
      if (context.mounted && !app.signedIn) {
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('accounts'))),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) => ListView(
          children: [
            for (final a in app.accounts)
              ListTile(
                leading: AccountAvatar(account: a, size: 42),
                title: Text(a.name),
                subtitle: a.id == app.current?.id ? Text(tr('currentAccount')) : null,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                        onPressed: () => _edit(context, a),
                        icon: const Icon(Icons.edit_outlined)),
                    IconButton(
                        onPressed: () => _delete(context, a),
                        icon: const Icon(Icons.delete_outline)),
                  ],
                ),
              ),
            ListTile(
              leading: const CircleAvatar(child: Icon(Icons.add)),
              title: Text(tr('addAccount')),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const WelcomePage(inApp: true))),
            ),
          ],
        ),
      ),
    );
  }
}
