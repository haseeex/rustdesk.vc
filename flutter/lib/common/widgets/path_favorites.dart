import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart';
import 'package:flutter_hbb/models/path_favorites_model.dart';
import 'package:flutter_hbb/models/peer_model.dart';
import 'package:flutter_hbb/models/platform_model.dart';

/// Panel listing saved file paths, grouped by scope (this computer / each peer).
class PathFavoritesView extends StatefulWidget {
  const PathFavoritesView({Key? key}) : super(key: key);

  @override
  State<PathFavoritesView> createState() => _PathFavoritesViewState();
}

class _PathFavoritesViewState extends State<PathFavoritesView> {
  final _model = PathFavoritesModel.instance;
  String _scope = PathFavoritesModel.localScope;

  @override
  void initState() {
    super.initState();
    _model.reload();
    _model.addListener(_onModelChanged);
    gFFI.recentPeersModel.addListener(_onModelChanged);
    bind.mainLoadRecentPeers();
  }

  @override
  void dispose() {
    _model.removeListener(_onModelChanged);
    gFFI.recentPeersModel.removeListener(_onModelChanged);
    super.dispose();
  }

  void _onModelChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final scopes = _model.scopes;
    if (!scopes.contains(_scope)) {
      _scope = PathFavoritesModel.localScope;
    }
    final items = _model.items(_scope);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildScopeBar(context, scopes),
        const SizedBox(height: 8),
        _buildActionBar(context),
        const SizedBox(height: 8),
        Expanded(child: _buildList(context, items)),
      ],
    );
  }

  Widget _buildScopeBar(BuildContext context, List<String> scopes) {
    final textColor = Theme.of(context).textTheme.titleLarge?.color;
    final knownPeers = _knownPeers();
    final selected = _scopeLabel(scope: _scope, knownPeers: knownPeers);
    final selectedText = selected.detail == null
        ? selected.title
        : '${selected.title} · ${selected.detail}';
    return Row(
      children: [
        Expanded(
          child: PopupMenuButton<String>(
            tooltip: '',
            position: PopupMenuPosition.under,
            constraints: const BoxConstraints(
              minWidth: 220,
              maxWidth: 420,
              maxHeight: 360,
            ),
            onSelected: (scope) => setState(() => _scope = scope),
            itemBuilder: (context) => [
              for (final scope in scopes)
                _buildScopeMenuItem(context, scope, knownPeers),
            ],
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Theme.of(context).hoverColor),
              ),
              child: Row(
                children: [
                  Icon(Icons.devices_outlined, size: 16, color: textColor),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      selected.count > 0
                          ? '$selectedText (${selected.count})'
                          : selectedText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                  Icon(Icons.arrow_drop_down, size: 20, color: textColor),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        IconButton(
          tooltip: translate('Add peer'),
          visualDensity: VisualDensity.compact,
          icon: Icon(Icons.add, size: 20, color: textColor),
          onPressed: _addPeerScope,
        ),
      ],
    );
  }

  PopupMenuItem<String> _buildScopeMenuItem(
      BuildContext context, String scope, List<Peer> knownPeers) {
    final textColor = Theme.of(context).textTheme.titleLarge?.color;
    final label = _scopeLabel(scope: scope, knownPeers: knownPeers);
    final selected = scope == _scope;
    return PopupMenuItem<String>(
      value: scope,
      height: label.detail == null ? 40 : 56,
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: selected
                ? Icon(Icons.check, size: 16, color: MyTheme.accent)
                : null,
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: selected
                      ? const TextStyle(fontWeight: FontWeight.w600)
                      : null,
                ),
                if (label.detail != null)
                  Text(
                    label.detail!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 11, color: textColor?.withOpacity(0.6)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '(${label.count})',
            style: TextStyle(fontSize: 12, color: textColor?.withOpacity(0.6)),
          ),
        ],
      ),
    );
  }

  List<Peer> _knownPeers() {
    return [
      ...gFFI.recentPeersModel.peers,
      ...gFFI.favoritePeersModel.peers,
      ...gFFI.lanPeersModel.peers,
      ...gFFI.abModel.allPeers(),
    ];
  }

  /// Device name plus its peer id or direct address for [scope].
  ({String title, String? detail, int count}) _scopeLabel({
    required String scope,
    required List<Peer> knownPeers,
  }) {
    final count = _model.items(scope).length;
    if (scope == PathFavoritesModel.localScope) {
      return (title: translate('Local Computer'), detail: null, count: count);
    }
    Peer? peer;
    for (final p in knownPeers) {
      if (p.id == scope) {
        peer = p;
        break;
      }
    }
    final name = peer == null
        ? ''
        : peer.alias.isNotEmpty
            ? peer.alias
            : peer.hostname.isNotEmpty
                ? peer.hostname
                : peer.username;
    final direct = PathFavoritesModel.directAddress(scope);
    final detail = direct != null
        ? 'IP $direct'
        : '${translate('ID')} ${formatID(scope)}';
    if (name.isEmpty || name == scope) {
      return (title: detail, detail: null, count: count);
    }
    return (title: name, detail: detail, count: count);
  }

  Widget _buildActionBar(BuildContext context) {
    final compact = ButtonStyle(
      visualDensity: VisualDensity.compact,
      padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 10, vertical: 4)),
    );
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ElevatedButton.icon(
          style: compact,
          onPressed: () => _showAddEditDialog(),
          icon: const Icon(Icons.add, size: 16),
          label: Text(translate('Add path')),
        ),
        OutlinedButton.icon(
          style: compact,
          onPressed: _showImportDialog,
          icon: const Icon(Icons.file_download_outlined, size: 16),
          label: Text(translate('Import')),
        ),
        OutlinedButton.icon(
          style: compact,
          onPressed: _showExportDialog,
          icon: const Icon(Icons.file_upload_outlined, size: 16),
          label: Text(translate('Export')),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: translate('Refresh'),
          icon: const Icon(Icons.refresh, size: 20),
          onPressed: () => _model.reload(),
        ),
      ],
    );
  }

  Widget _buildList(BuildContext context, List<PathFavItem> items) {
    if (items.isEmpty) {
      return Center(
        child: Text(
          translate('No saved paths'),
          style: TextStyle(color: Theme.of(context).hintColor),
        ),
      );
    }
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, index) => _buildItem(context, items[index]),
    );
  }

  Widget _buildItem(BuildContext context, PathFavItem item) {
    final textColor = Theme.of(context).textTheme.titleLarge?.color;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.only(left: 12, right: 4),
        leading: Icon(Icons.bookmark, color: MyTheme.accent),
        title: Text(
          item.name.isEmpty ? item.path : item.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          item.path,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: textColor?.withOpacity(0.6)),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: translate('Copy path'),
              icon: Icon(Icons.copy, size: 18, color: textColor),
              onPressed: () => _copyPath(item.path),
            ),
            IconButton(
              tooltip: translate('Edit'),
              icon: Icon(Icons.edit_outlined, size: 18, color: textColor),
              onPressed: () => _showAddEditDialog(item: item),
            ),
            IconButton(
              tooltip: translate('Delete'),
              icon: Icon(Icons.delete_outline, size: 18, color: textColor),
              onPressed: () => _removeFavorite(item),
            ),
          ],
        ),
        onTap: () => _copyPath(item.path),
      ),
    );
  }

  void _copyPath(String path) {
    Clipboard.setData(ClipboardData(text: path));
    showToast(translate('Copied'));
  }

  void _removeFavorite(PathFavItem item) {
    if (_model.remove(_scope, item.path)) {
      showToast(translate('Removed from favorites'));
    }
  }

  Future<void> _addPeerScope() async {
    final id = await showDialog<String>(
      context: context,
      builder: (_) => const _PeerIdDialog(),
    );
    if (id != null && mounted) {
      setState(() => _scope = id);
    }
  }

  Future<void> _showAddEditDialog({PathFavItem? item}) async {
    final result = await showDialog<PathFavItem>(
      context: context,
      builder: (_) => _FavoritePathDialog(
        initialPath: item?.path,
        initialName: item?.name,
        isEdit: item != null,
      ),
    );
    if (result == null) return;
    if (item == null) {
      final added = _model.add(_scope, result.path, name: result.name);
      showToast(translate(added ? 'Successful' : 'Already in favorites'));
    } else {
      final edited =
          _model.edit(_scope, item.path, path: result.path, name: result.name);
      showToast(translate(edited ? 'Successful' : 'Failed'));
    }
  }

  Future<void> _showImportDialog() async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => const _ImportFavoritesDialog(),
    );
    if (result == null || result.trim().isEmpty) return;
    try {
      final added = _model.importJson(result);
      showToast('${translate('Imported paths')}: $added');
    } catch (e) {
      debugPrint('Failed to import path favorites: $e');
      showToast(translate('Invalid path favorites data'));
    }
  }

  Future<void> _showExportDialog() async {
    final copied = await showDialog<bool>(
      context: context,
      builder: (_) => _ExportFavoritesDialog(json: _model.exportJson()),
    );
    if (copied == true) showToast(translate('Copied'));
  }
}

class _PeerIdDialog extends StatefulWidget {
  const _PeerIdDialog();

  @override
  State<_PeerIdDialog> createState() => _PeerIdDialogState();
}

class _PeerIdDialogState extends State<_PeerIdDialog> {
  final _idCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _idCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final id = _idCtrl.text.trim();
    if (id.isEmpty || id == PathFavoritesModel.localScope) {
      setState(() => _error = translate('Invalid peer ID'));
      return;
    }
    Navigator.of(context).pop(id);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(translate('Add peer')),
      content: SizedBox(
        width: 360,
        child: TextField(
          controller: _idCtrl,
          autofocus: true,
          decoration: InputDecoration(
            labelText: translate('Peer ID'),
            errorText: _error,
          ),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(translate('Cancel')),
        ),
        ElevatedButton(
          onPressed: _submit,
          child: Text(translate('OK')),
        ),
      ],
    );
  }
}

class _FavoritePathDialog extends StatefulWidget {
  final String? initialPath;
  final String? initialName;
  final bool isEdit;

  const _FavoritePathDialog({
    this.initialPath,
    this.initialName,
    this.isEdit = false,
  });

  @override
  State<_FavoritePathDialog> createState() => _FavoritePathDialogState();
}

class _FavoritePathDialogState extends State<_FavoritePathDialog> {
  late final TextEditingController _pathCtrl;
  late final TextEditingController _nameCtrl;
  String? _pathError;

  @override
  void initState() {
    super.initState();
    _pathCtrl = TextEditingController(text: widget.initialPath ?? '');
    _nameCtrl = TextEditingController(text: widget.initialName ?? '');
  }

  @override
  void dispose() {
    _pathCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final path = _pathCtrl.text.trim();
    if (path.isEmpty) {
      setState(() => _pathError = translate('Enter path'));
      return;
    }
    Navigator.of(context)
        .pop(PathFavItem(name: _nameCtrl.text.trim(), path: path));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(translate(widget.isEdit ? 'Edit favorite path' : 'Add path')),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _pathCtrl,
              autofocus: true,
              decoration: InputDecoration(
                labelText: translate('Path'),
                hintText: translate('Enter path'),
                errorText: _pathError,
              ),
              onChanged: (_) {
                if (_pathError != null) setState(() => _pathError = null);
              },
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: translate('Name'),
                hintText:
                    translate('Optional, defaults to the last folder name'),
              ),
              onSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(translate('Cancel')),
        ),
        ElevatedButton(
          onPressed: _submit,
          child: Text(translate('OK')),
        ),
      ],
    );
  }
}

class _ImportFavoritesDialog extends StatefulWidget {
  const _ImportFavoritesDialog();

  @override
  State<_ImportFavoritesDialog> createState() =>
      _ImportFavoritesDialogState();
}

class _ImportFavoritesDialogState extends State<_ImportFavoritesDialog> {
  final _textCtrl = TextEditingController();

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        dialogTitle: translate('Import from file'),
        type: FileType.custom,
        allowedExtensions: ['json'],
        withData: true,
      );
      if (!mounted || result == null || result.files.isEmpty) return;
      final file = result.files.first;
      String? content;
      if (file.bytes != null) {
        content = utf8.decode(file.bytes!);
      } else if (file.path != null) {
        content = await File(file.path!).readAsString();
      }
      if (!mounted || content == null) return;
      setState(() => _textCtrl.text = content!);
    } catch (e) {
      debugPrint('Failed to import path favorites file: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(translate('Import')),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _textCtrl,
              maxLines: 8,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: '{"local": [{"name": "...", "path": "..."}]}',
              ),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _pickFile,
              icon: const Icon(Icons.folder_open, size: 18),
              label: Text(translate('Import from file')),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(translate('Cancel')),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(_textCtrl.text),
          child: Text(translate('Import')),
        ),
      ],
    );
  }
}

class _ExportFavoritesDialog extends StatefulWidget {
  final String json;

  const _ExportFavoritesDialog({required this.json});

  @override
  State<_ExportFavoritesDialog> createState() =>
      _ExportFavoritesDialogState();
}

class _ExportFavoritesDialogState extends State<_ExportFavoritesDialog> {
  late final TextEditingController _textCtrl;

  @override
  void initState() {
    super.initState();
    _textCtrl = TextEditingController(text: widget.json);
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveToFile() async {
    try {
      final path = await FilePicker.platform.saveFile(
        dialogTitle: translate('Export to file'),
        fileName: 'rustdesk-path-favorites.json',
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (path == null || path.isEmpty) return;
      final file = path.toLowerCase().endsWith('.json') ? path : '$path.json';
      await File(file).writeAsString(widget.json, flush: true);
      showToast(translate('Successful'));
    } catch (e) {
      debugPrint('Failed to export path favorites: $e');
      showToast(translate('Failed'));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(translate('Export')),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 200,
              child: TextField(
                controller: _textCtrl,
                readOnly: true,
                maxLines: null,
                expands: true,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _saveToFile,
              icon: const Icon(Icons.save_alt, size: 18),
              label: Text(translate('Export to file')),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(translate('Close')),
        ),
        ElevatedButton(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: widget.json));
            Navigator.of(context).pop(true);
          },
          child: Text(translate('Copy to clipboard')),
        ),
      ],
    );
  }
}
