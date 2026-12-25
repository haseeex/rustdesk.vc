import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_hbb/models/platform_model.dart';

/// Local option key of the saved file paths.
/// Stored in LocalConfig `[ui_flutter]` via getLocalFlutterOption/setLocalFlutterOption.
const String kPathFavoritesOptionKey = 'file-path-favorites';

/// A saved path shown in the file path favorites panel.
class PathFavItem {
  String name;
  String path;

  PathFavItem({required this.name, required this.path});

  Map<String, dynamic> toJson() => {'name': name, 'path': path};

  static PathFavItem? fromJson(Object? json) {
    if (json is! Map) return null;
    final path = json['path'];
    if (path is! String || path.trim().isEmpty) return null;
    return PathFavItem(
      name: (json['name'] ?? '').toString(),
      path: path.trim(),
    );
  }
}

/// File path favorites grouped by scope:
/// `local` for this computer, and one group per remote peer id.
class PathFavoritesModel extends ChangeNotifier {
  static const String localScope = 'local';

  static final PathFavoritesModel instance = PathFavoritesModel._();
  PathFavoritesModel._();

  final Map<String, List<PathFavItem>> _groups = {};
  bool _loaded = false;
  bool get loaded => _loaded;

  static String scopeForPeer(String peerId) {
    final id = peerId.trim();
    return id.isEmpty ? localScope : id;
  }

  /// Returns the direct address when [scope] is a network address
  /// (`ip:port`, `[ipv6]:port` or a bare IPv4) instead of a peer id.
  static String? directAddress(String scope) {
    final s = scope.trim();
    if (s.isEmpty || s == localScope) return null;
    if (s.startsWith('[')) {
      return s.indexOf(']') > 1 ? s : null;
    }
    final colon = s.lastIndexOf(':');
    if (colon >= 0) {
      final port = s.substring(colon + 1);
      if (int.tryParse(port) == null) return null;
      return s.substring(0, colon).isNotEmpty ? s : null;
    }
    final parts = s.split('.');
    if (parts.length != 4) return null;
    for (final part in parts) {
      final value = int.tryParse(part);
      if (value == null || value < 0 || value > 255) return null;
    }
    return s;
  }

  /// Last non-empty segment of [path], used when no display name is given.
  static String defaultName(String path) {
    var trimmed = path.trim();
    while (trimmed.length > 1 &&
        (trimmed.endsWith('/') || trimmed.endsWith('\\'))) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    final parts = trimmed.split(RegExp(r'[\\/]'));
    for (final part in parts.reversed) {
      if (part.isNotEmpty && part != '.' && part != '..') {
        return part;
      }
    }
    return trimmed;
  }

  static Map<String, List<PathFavItem>> decodeGroups(String raw) {
    final groups = <String, List<PathFavItem>>{};
    if (raw.trim().isEmpty) return groups;
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw const FormatException('Invalid path favorites data');
    }
    decoded.forEach((key, value) {
      final scope = key.toString().trim();
      if (scope.isEmpty || value is! List) return;
      final items = <PathFavItem>[];
      for (final e in value) {
        final item = PathFavItem.fromJson(e);
        if (item == null) continue;
        if (items.any((existing) => existing.path == item.path)) continue;
        items.add(item);
      }
      if (items.isNotEmpty) groups[scope] = items;
    });
    return groups;
  }

  static String encodeGroups(Map<String, List<PathFavItem>> groups) {
    final map = <String, dynamic>{};
    groups.forEach((scope, items) {
      if (items.isEmpty) return;
      map[scope] = items.map((e) => e.toJson()).toList();
    });
    return const JsonEncoder.withIndent('  ').convert(map);
  }

  /// Merges [incoming] into [target]; returns the number of newly added items.
  static int mergeGroups(
      Map<String, List<PathFavItem>> target,
      Map<String, List<PathFavItem>> incoming) {
    var added = 0;
    incoming.forEach((scope, items) {
      final existing = target.putIfAbsent(scope, () => <PathFavItem>[]);
      for (final item in items) {
        if (existing.any((e) => e.path == item.path)) continue;
        existing.add(PathFavItem(name: item.name, path: item.path));
        added++;
      }
    });
    return added;
  }

  void ensureLoaded() {
    if (!_loaded) reload();
  }

  void reload() {
    try {
      final raw = bind.getLocalFlutterOption(k: kPathFavoritesOptionKey);
      final groups = decodeGroups(raw);
      _groups
        ..clear()
        ..addAll(groups);
    } catch (e) {
      debugPrint('Failed to load path favorites: $e');
    }
    _loaded = true;
    notifyListeners();
  }

  void _persist() {
    try {
      bind.setLocalFlutterOption(
          k: kPathFavoritesOptionKey, v: encodeGroups(_groups));
    } catch (e) {
      debugPrint('Failed to save path favorites: $e');
    }
    notifyListeners();
  }

  List<String> get scopes {
    final result = <String>[localScope];
    final peers = _groups.keys.where((s) => s != localScope).toList()..sort();
    result.addAll(peers);
    return result;
  }

  List<PathFavItem> items(String scope) =>
      List.unmodifiable(_groups[scope] ?? const <PathFavItem>[]);

  bool contains(String scope, String path) =>
      _groups[scope]?.any((e) => e.path == path) ?? false;

  /// Adds a path; returns false if it already exists.
  bool add(String scope, String path, {String? name}) {
    final p = path.trim();
    if (p.isEmpty) return false;
    final list = _groups.putIfAbsent(scope, () => <PathFavItem>[]);
    if (list.any((e) => e.path == p)) return false;
    final n = (name ?? '').trim();
    list.add(PathFavItem(name: n.isEmpty ? defaultName(p) : n, path: p));
    _persist();
    return true;
  }

  bool remove(String scope, String path) {
    final list = _groups[scope];
    if (list == null) return false;
    final before = list.length;
    list.removeWhere((e) => e.path == path);
    if (list.length == before) return false;
    if (list.isEmpty) _groups.remove(scope);
    _persist();
    return true;
  }

  bool edit(String scope, String oldPath, {required String path, String? name}) {
    final list = _groups[scope];
    if (list == null) return false;
    final index = list.indexWhere((e) => e.path == oldPath);
    if (index < 0) return false;
    final newPath = path.trim();
    if (newPath.isEmpty) return false;
    if (newPath != oldPath && list.any((e) => e.path == newPath)) return false;
    final n = (name ?? '').trim();
    list[index] = PathFavItem(
      name: n.isEmpty ? defaultName(newPath) : n,
      path: newPath,
    );
    _persist();
    return true;
  }

  String exportJson({String? scope}) {
    if (scope == null) return encodeGroups(_groups);
    final items = _groups[scope];
    if (items == null) return encodeGroups(const {});
    return encodeGroups({scope: items});
  }

  /// Imports JSON produced by [exportJson] (or an equivalent object of
  /// `scope -> [{name, path}]`). Returns the number of added items.
  /// Throws [FormatException] if [raw] is not valid favorites data.
  int importJson(String raw, {bool merge = true}) {
    final incoming = decodeGroups(raw);
    if (!merge) _groups.clear();
    final added = mergeGroups(_groups, incoming);
    _persist();
    return added;
  }

  int get totalCount => _groups.values.fold(0, (sum, e) => sum + e.length);
}
