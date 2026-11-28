import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../core/models.dart';
import '../core/native.dart';
import 'widgets.dart';

/// Explorateur de contenu d'APK : arborescence, recherche, visionneuse, extraction.
class ExplorerPage extends StatefulWidget {
  final String title;
  final List<String> paths; // APK de base (+ splits)
  const ExplorerPage({super.key, required this.title, required this.paths});

  @override
  State<ExplorerPage> createState() => _ExplorerPageState();
}

class _ExplorerPageState extends State<ExplorerPage> {
  int _apk = 0;
  String _dir = ''; // ex: "res/layout/"
  String _query = '';
  bool _searching = false;
  Future<List<ApkEntry>>? _future;

  String get _path => widget.paths[_apk];

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = Native.listApk(_path);
    _dir = '';
    _query = '';
  }

  void _up() {
    if (_dir.isEmpty) return;
    final t = _dir.substring(0, _dir.length - 1);
    final i = t.lastIndexOf('/');
    setState(() => _dir = i < 0 ? '' : t.substring(0, i + 1));
  }

  void _open(String entry) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => EntryViewerPage(apkPath: _path, entry: entry),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;

    return PopScope(
      canPop: _dir.isEmpty && !_searching,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_searching) {
          setState(() {
            _searching = false;
            _query = '';
          });
        } else {
          _up();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: _searching
              ? TextField(
                  autofocus: true,
                  decoration: InputDecoration(hintText: s.tr('search_files'), border: InputBorder.none),
                  onChanged: (v) => setState(() => _query = v),
                )
              : Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: [
            IconButton(
              icon: Icon(_searching ? Icons.close_rounded : Icons.search_rounded),
              onPressed: () => setState(() {
                _searching = !_searching;
                _query = '';
              }),
            ),
            IconButton(
              tooltip: s.tr('manifest'),
              icon: const Icon(Icons.description_rounded),
              onPressed: () => _open('AndroidManifest.xml'),
            ),
          ],
        ),
        body: Column(children: [
          if (widget.paths.length > 1)
            SizedBox(
              height: 46,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: widget.paths.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => ChoiceChip(
                  label: Text(i == 0 ? 'base.apk' : widget.paths[i].split('/').last),
                  selected: i == _apk,
                  onSelected: (_) => setState(() {
                    _apk = i;
                    _load();
                  }),
                ),
              ),
            ),
          if (!_searching) _Breadcrumb(dir: _dir, onTap: (d) => setState(() => _dir = d)),
          Expanded(
            child: FutureBuilder<List<ApkEntry>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return Center(child: Text(s.tr('read_error'), style: TextStyle(color: cs.error)));
                }
                final all = snap.data ?? const [];
                final items = _items(all);
                if (items.isEmpty) {
                  return Center(child: Text(s.tr('empty_folder'), style: TextStyle(color: cs.onSurfaceVariant)));
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                  itemCount: items.length,
                  itemBuilder: (context, i) => _tile(context, items[i], cs),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }

  /// Éléments à afficher : recherche à plat, sinon contenu du dossier courant.
  List<_Item> _items(List<ApkEntry> all) {
    if (_query.trim().isNotEmpty) {
      final q = _query.trim().toLowerCase();
      return all
          .where((e) => !e.dir && e.name.toLowerCase().contains(q))
          .take(400)
          .map((e) => _Item(e.name, e.name, false, e.size, 0))
          .toList();
    }
    final folders = <String, int>{};
    final files = <_Item>[];
    for (final e in all) {
      if (e.dir || !e.name.startsWith(_dir)) continue;
      final rest = e.name.substring(_dir.length);
      final slash = rest.indexOf('/');
      if (slash < 0) {
        files.add(_Item(rest, e.name, false, e.size, 0));
      } else {
        final f = rest.substring(0, slash);
        folders[f] = (folders[f] ?? 0) + 1;
      }
    }
    final dirs = folders.entries.map((e) => _Item(e.key, '$_dir${e.key}/', true, 0, e.value)).toList()
      ..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
    files.sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
    return [...dirs, ...files];
  }

  Widget _tile(BuildContext context, _Item it, ColorScheme cs) {
    final s = AppScope.read(context);
    final icon = it.isDir ? Icons.folder_rounded : _iconFor(it.label);
    final color = it.isDir ? Colors.amber.shade700 : cs.primary;
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, color: color),
      ),
      title: Text(it.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(
        it.isDir ? s.tr('files_count', {'n': '${it.count}'}) : formatBytes(it.size),
        style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
      ),
      trailing: it.isDir ? const Icon(Icons.chevron_right_rounded) : null,
      onTap: () {
        if (it.isDir) {
          setState(() => _dir = it.path);
        } else {
          _open(it.path);
        }
      },
    );
  }

  IconData _iconFor(String name) {
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    switch (ext) {
      case 'xml':
        return Icons.code_rounded;
      case 'png':
      case 'jpg':
      case 'jpeg':
      case 'webp':
      case 'gif':
        return Icons.image_rounded;
      case 'dex':
        return Icons.memory_rounded;
      case 'so':
        return Icons.extension_rounded;
      case 'arsc':
        return Icons.table_chart_rounded;
      default:
        return Icons.insert_drive_file_rounded;
    }
  }
}

class _Item {
  final String label;
  final String path;
  final bool isDir;
  final int size;
  final int count;
  _Item(this.label, this.path, this.isDir, this.size, this.count);
}

class _Breadcrumb extends StatelessWidget {
  final String dir;
  final ValueChanged<String> onTap;
  const _Breadcrumb({required this.dir, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final parts = dir.isEmpty ? <String>[] : dir.substring(0, dir.length - 1).split('/');
    return SizedBox(
      height: 42,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          _crumb(context, '/', '', dir.isEmpty),
          for (var i = 0; i < parts.length; i++) ...[
            const Icon(Icons.chevron_right_rounded, size: 18),
            _crumb(context, parts[i], '${parts.sublist(0, i + 1).join('/')}/', i == parts.length - 1),
          ],
        ],
      ),
    );
  }

  Widget _crumb(BuildContext context, String label, String target, bool last) => Center(
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: last ? null : () => onTap(target),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Text(
              label,
              style: TextStyle(
                fontWeight: last ? FontWeight.w800 : FontWeight.w600,
                color: last ? null : Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        ),
      );
}

// ------------------------------------------------------------------ visionneuse

class EntryViewerPage extends StatefulWidget {
  final String apkPath;
  final String entry;
  const EntryViewerPage({super.key, required this.apkPath, required this.entry});

  @override
  State<EntryViewerPage> createState() => _EntryViewerPageState();
}

class _EntryViewerPageState extends State<EntryViewerPage> {
  late final Future<EntryContent> _future = Native.readEntry(widget.apkPath, widget.entry);

  Future<void> _extract() async {
    final s = AppScope.read(context);
    String msg;
    try {
      final p = await Native.extractEntry(widget.apkPath, widget.entry);
      msg = s.tr('extracted', {'p': p ?? ''});
    } on PlatformException catch (_) {
      msg = s.tr('extract_failed');
    }
    if (mounted) showSnack(context, msg);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.entry.split('/').last, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          FutureBuilder<EntryContent>(
            future: _future,
            builder: (context, snap) {
              final t = snap.data?.text;
              if (t == null) return const SizedBox.shrink();
              return IconButton(
                tooltip: s.tr('copy'),
                icon: const Icon(Icons.copy_rounded),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: t));
                  showSnack(context, s.tr('copied_text'));
                },
              );
            },
          ),
          IconButton(tooltip: s.tr('extract'), icon: const Icon(Icons.file_download_rounded), onPressed: _extract),
        ],
      ),
      body: FutureBuilder<EntryContent>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError || snap.data == null) {
            return Center(child: Text(s.tr('read_error'), style: TextStyle(color: cs.error)));
          }
          final c = snap.data!;
          switch (c.kind) {
            case 'image':
              final Uint8List bytes = c.bytes!;
              return InteractiveViewer(
                maxScale: 8,
                child: Center(child: Image.memory(bytes, filterQuality: FilterQuality.none)),
              );
            case 'text':
              return _TextView(text: c.text ?? '', truncated: c.truncated);
            default:
              return ListView(padding: const EdgeInsets.all(16), children: [
                Text('${s.tr('binary_file')} · ${formatBytes(c.size)}', style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SelectableText(
                    c.hex ?? '',
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5, height: 1.4),
                  ),
                ),
              ]);
          }
        },
      ),
    );
  }
}

class _TextView extends StatelessWidget {
  final String text;
  final bool truncated;
  const _TextView({required this.text, required this.truncated});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final lines = text.split('\n');
    final numWidth = '${lines.length}'.length * 9.0 + 12;
    return Column(children: [
      if (truncated)
        Container(
          width: double.infinity,
          color: Colors.orange.withValues(alpha: 0.18),
          padding: const EdgeInsets.all(8),
          child: Text(s.tr('truncated'), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      Expanded(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: 2600,
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: lines.length,
              itemExtent: 19,
              itemBuilder: (context, i) => Row(children: [
                SizedBox(
                  width: numWidth,
                  child: Text(
                    '${i + 1}',
                    textAlign: TextAlign.right,
                    style: TextStyle(fontFamily: 'monospace', fontSize: 11.5, color: cs.onSurfaceVariant.withValues(alpha: 0.7)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    lines[i],
                    maxLines: 1,
                    softWrap: false,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    ]);
  }
}
