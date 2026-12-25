import 'package:flutter_hbb/generated_bridge.dart';
import 'package:flutter_hbb/models/path_favorites_model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_test/flutter_test.dart';

class _Binding extends Fake implements RustdeskImpl {
  final Map<String, String> options = {};

  @override
  String getLocalFlutterOption({required String k, dynamic hint}) =>
      options[k] ?? '';

  @override
  Future<void> setLocalFlutterOption(
      {required String k, required String v, dynamic hint}) async {
    if (v.isEmpty) {
      options.remove(k);
    } else {
      options[k] = v;
    }
  }
}

void main() {
  test('defaultName uses the last path segment', () {
    expect(PathFavoritesModel.defaultName(r'C:\Users\vanca'), 'vanca');
    expect(PathFavoritesModel.defaultName(r'C:\Users\vanca\\'), 'vanca');
    expect(PathFavoritesModel.defaultName('/home/vancat/'), 'vancat');
    expect(PathFavoritesModel.defaultName(r'C:\'), 'C:');
    expect(PathFavoritesModel.defaultName('/'), '/');
  });

  test('directAddress detects network addresses, not peer ids', () {
    expect(PathFavoritesModel.directAddress('10.126.126.1:31287'),
        '10.126.126.1:31287');
    expect(PathFavoritesModel.directAddress('[fe80::1]:21118'),
        '[fe80::1]:21118');
    expect(PathFavoritesModel.directAddress('192.168.1.20'), '192.168.1.20');
    expect(PathFavoritesModel.directAddress('1618946036'), isNull);
    expect(PathFavoritesModel.directAddress('my-device'), isNull);
    expect(PathFavoritesModel.directAddress('local'), isNull);
    expect(PathFavoritesModel.directAddress('999.1.1.1'), isNull);
  });

  test('decodeGroups skips invalid entries and duplicates', () {
    final groups = PathFavoritesModel.decodeGroups('''
    {
      "local": [
        {"name": "docs", "path": "C:\\\\docs"},
        {"name": "dup", "path": "C:\\\\docs"},
        {"name": "empty path", "path": "  "}
      ],
      "254841196": [{"path": "/root"}]
    }
    ''');
    expect(groups.keys.toSet(), {'local', '254841196'});
    expect(groups['local']!.length, 1);
    expect(groups['local']!.first.name, 'docs');
    expect(groups['254841196']!.first.path, '/root');
  });

  test('decodeGroups rejects invalid data', () {
    expect(() => PathFavoritesModel.decodeGroups('not json'),
        throwsFormatException);
    expect(() => PathFavoritesModel.decodeGroups('[]'), throwsFormatException);
    expect(PathFavoritesModel.decodeGroups('').isEmpty, isTrue);
  });

  test('encodeGroups round-trips and drops empty groups', () {
    final raw = PathFavoritesModel.encodeGroups({
      'local': [
        PathFavItem(name: 'docs', path: r'C:\docs'),
      ],
      '999': [],
    });
    expect(raw.contains('"999"'), isFalse);
    final restored = PathFavoritesModel.decodeGroups(raw);
    expect(restored['local']!.single.name, 'docs');
    expect(restored['local']!.single.path, r'C:\docs');
  });

  test('mergeGroups only adds new paths', () {
    final target = {
      'local': [PathFavItem(name: 'docs', path: r'C:\docs')],
    };
    final incoming = {
      'local': [
        PathFavItem(name: 'docs again', path: r'C:\docs'),
        PathFavItem(name: 'pics', path: r'C:\pics'),
      ],
      '123': [PathFavItem(name: 'root', path: '/root')],
    };
    expect(PathFavoritesModel.mergeGroups(target, incoming), 2);
    expect(target['local']!.length, 2);
    expect(target['123']!.single.path, '/root');
  });

  group('PathFavoritesModel', () {
    late _Binding binding;
    final model = PathFavoritesModel.instance;

    setUp(() {
      binding = _Binding();
      platformFFI.setBindingForTesting(binding);
      model.reload();
    });

    test('saves and reloads favorites per scope', () {
      expect(model.add(PathFavoritesModel.localScope, r'C:\Users\vanca'), isTrue);
      expect(model.add(PathFavoritesModel.localScope, r'C:\Users\vanca'),
          isFalse);
      expect(model.add('254841196', '/etc/nginx'), isTrue);
      expect(model.add('other-peer', '/opt'), isTrue);

      expect(model.items(PathFavoritesModel.localScope).single.name, 'vanca');
      expect(binding.options.containsKey(kPathFavoritesOptionKey), isTrue);

      model.reload();
      expect(model.items(PathFavoritesModel.localScope).length, 1);
      expect(model.items('254841196').single.path, '/etc/nginx');
      expect(model.items('other-peer').single.path, '/opt');
      expect(model.scopes,
          [PathFavoritesModel.localScope, '254841196', 'other-peer']);
      expect(model.totalCount, 3);
    });

    test('edits and removes items', () {
      model.add('123', '/data', name: 'data');
      expect(model.edit('123', '/data', path: '/data2', name: 'data2'), isTrue);
      expect(model.items('123').single.path, '/data2');
      expect(model.items('123').single.name, 'data2');
      expect(model.contains('123', '/data'), isFalse);
      expect(model.contains('123', '/data2'), isTrue);
      expect(model.remove('123', '/data2'), isTrue);
      expect(model.items('123'), isEmpty);
      expect(model.scopes, [PathFavoritesModel.localScope]);
    });

    test('exports and imports json, merging with existing paths', () {
      model.add(PathFavoritesModel.localScope, r'C:\docs');
      model.add('123', '/root');
      final exported = model.exportJson();
      expect(exported.contains('123'), isTrue);

      // Fresh state, import exported data
      binding.options.clear();
      model.reload();
      expect(model.totalCount, 0);
      expect(model.importJson(exported), 2);
      expect(model.items(PathFavoritesModel.localScope).single.path, r'C:\docs');
      expect(model.items('123').single.path, '/root');

      // Import again merges without duplicates
      expect(model.importJson(exported), 0);

      // Import without merge replaces everything
      expect(
          model.importJson(
              '{"local": [{"name": "n", "path": "C:\\\\new"}]}',
              merge: false),
          1);
      expect(model.totalCount, 1);
      expect(model.items(PathFavoritesModel.localScope).single.path, r'C:\new');
    });
  });
}
