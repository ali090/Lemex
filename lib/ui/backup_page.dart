import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/i18n.dart';
import '../core/state.dart';

/// Backup / restore of accounts, favorites, watch history, repositories and settings.
/// The backup is plain JSON: copied to the clipboard and saved as a file.
class BackupPage extends StatefulWidget {
  const BackupPage({super.key});

  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  final _paste = TextEditingController();
  List<File> _files = [];
  String? _dirPath;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _scan();
  }

  @override
  void dispose() {
    _paste.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    try {
      final d = await app.backupDir();
      final files = d
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => b.path.compareTo(a.path));
      if (mounted) {
        setState(() {
          _files = files;
          _dirPath = d.path;
        });
      }
    } catch (_) {}
  }

  void _toast(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _create() async {
    setState(() => _busy = true);
    try {
      final text = const JsonEncoder.withIndent(' ').convert(app.exportBackup());
      final d = await app.backupDir();
      final n = DateTime.now();
      String two(int v) => v.toString().padLeft(2, '0');
      final f = File(
          '${d.path}/Lemex-backup-${n.year}${two(n.month)}${two(n.day)}-${two(n.hour)}${two(n.minute)}.json');
      await f.writeAsString(text);
      await Clipboard.setData(ClipboardData(text: text));
      await _scan();
      _toast('${tr('backupCopied')}\n${f.path}');
    } catch (e) {
      _toast('$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore(String text) async {
    setState(() => _busy = true);
    try {
      final n = await app.restoreBackup(text);
      _toast('${tr('restoreOk')} ($n)');
      _paste.clear();
    } catch (_) {
      _toast(tr('restoreBad'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmRestore(String text) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('restore')),
        content: Text(tr('restoreWarn')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('restore'))),
        ],
      ),
    );
    if (ok == true) await _restore(text);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('backup'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(tr('backupInfo')),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _busy ? null : _create,
            icon: const Icon(Icons.backup_outlined),
            label: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(tr('backupCreate')),
            ),
          ),
          const SizedBox(height: 26),
          Text(tr('restore'),
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy
                ? null
                : () async {
                    final d = await Clipboard.getData('text/plain');
                    final t = d?.text ?? '';
                    if (t.trim().isEmpty) {
                      _toast(tr('restoreBad'));
                    } else {
                      await _confirmRestore(t);
                    }
                  },
            icon: const Icon(Icons.content_paste),
            label: Text(tr('restoreClipboard')),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _paste,
            minLines: 2,
            maxLines: 5,
            decoration: InputDecoration(hintText: tr('restorePaste')),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton.tonal(
              onPressed: _busy ? null : () => _confirmRestore(_paste.text),
              child: Text(tr('restore')),
            ),
          ),
          if (_files.isNotEmpty) ...[
            const SizedBox(height: 22),
            Text(tr('savedBackups'),
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            if (_dirPath != null)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 6),
                child: SelectableText(_dirPath!,
                    style: Theme.of(context).textTheme.bodySmall),
              ),
            for (final f in _files)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.description_outlined),
                title: Text(f.path.split('/').last),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: tr('restore'),
                      icon: const Icon(Icons.restore),
                      onPressed: _busy
                          ? null
                          : () async => _confirmRestore(await f.readAsString()),
                    ),
                    IconButton(
                      tooltip: tr('delete'),
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        await f.delete();
                        _scan();
                      },
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
