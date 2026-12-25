import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/widgets/path_favorites.dart';
import 'package:flutter_hbb/common/widgets/peers_view.dart';
import 'package:flutter_hbb/generated_bridge.dart';
import 'package:flutter_hbb/models/path_favorites_model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_test/flutter_test.dart';

class _Binding extends Fake implements RustdeskImpl {
  final Map<String, String> options = {};

  @override
  String translate(
          {required String name, required String locale, dynamic hint}) =>
      name;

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

  @override
  bool isOutgoingOnly({dynamic hint}) => false;

  @override
  bool isDisableAb({dynamic hint}) => true;

  @override
  bool isDisableGroupPanel({dynamic hint}) => true;

  @override
  bool mainIsOptionFixed({required String key, dynamic hint}) => false;

  @override
  String mainGetLocalOption({required String key, dynamic hint}) => '';

  @override
  Future<String> mainGetLastRemoteId({dynamic hint}) async => '';

  @override
  Future<void> mainLoadRecentPeers({dynamic hint}) async {}

  @override
  Future<void> mainLoadLanPeers({dynamic hint}) async {}
}

void main() {
  late _Binding binding;

  setUpAll(() async {
    isTest = true;
    platformFFI.setBindingForTesting(_Binding());
    await initGlobalFFI();
  });

  setUp(() async {
    binding = _Binding();
    platformFFI.setBindingForTesting(binding);
    binding.options[kPathFavoritesOptionKey] =
        r'{"local": [{"name": "docs", "path": "C:\\docs"}], "254841196": [{"name": "root", "path": "/root"}], "10.126.126.1:31287": [{"name": "shared", "path": "/shared"}]}';
    await platformFFI.tryHandle({'name': LoadEvent.recent, 'peers': '[]'});
  });

  Future<void> pumpPanel(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 700,
          height: 500,
          child: const PathFavoritesView(),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> openScopeMenu(WidgetTester tester) async {
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
  }

  testWidgets('shows favorites of the selected scope', (tester) async {
    await pumpPanel(tester);
    expect(find.text('docs'), findsOneWidget);
    expect(find.text(r'C:\docs'), findsOneWidget);

    await openScopeMenu(tester);
    await tester.tap(find.text('ID 254 841 196'));
    await tester.pumpAndSettle();
    expect(find.text('root'), findsOneWidget);
    expect(find.text('/root'), findsOneWidget);
    expect(find.text('docs'), findsNothing);
  });

  testWidgets('shows device name with id or ip for each scope',
      (tester) async {
    await platformFFI.tryHandle({
      'name': LoadEvent.recent,
      'peers': jsonEncode([
        {
          'id': '254841196',
          'username': 'vanca',
          'hostname': 'vancat',
          'alias': 'My Desk',
          'platform': 'Windows',
        },
        {
          'id': '10.126.126.1:31287',
          'username': 'Administrator',
          'hostname': 'win-nhe8fv1imqf',
          'platform': 'Windows',
        },
      ]),
    });
    await pumpPanel(tester);

    await openScopeMenu(tester);
    expect(find.text('My Desk'), findsOneWidget);
    expect(find.text('ID 254 841 196'), findsOneWidget);
    expect(find.text('win-nhe8fv1imqf'), findsOneWidget);
    expect(find.text('IP 10.126.126.1:31287'), findsOneWidget);

    await tester.tap(find.text('My Desk'));
    await tester.pumpAndSettle();
    expect(find.text('My Desk · ID 254 841 196 (1)'), findsOneWidget);
    expect(find.text('root'), findsOneWidget);

    await openScopeMenu(tester);
    await tester.tap(find.text('win-nhe8fv1imqf'));
    await tester.pumpAndSettle();
    expect(
        find.text('win-nhe8fv1imqf · IP 10.126.126.1:31287 (1)'), findsOneWidget);
    expect(find.text('shared'), findsOneWidget);
  });

  testWidgets('lists every device in the scope dropdown', (tester) async {
    final groups = <String, dynamic>{
      PathFavoritesModel.localScope: [
        {'name': 'docs', 'path': r'C:\docs'}
      ],
    };
    for (var i = 0; i < 24; i++) {
      groups['20000000$i'] = [
        {'name': 'p$i', 'path': '/p$i'}
      ];
    }
    binding.options[kPathFavoritesOptionKey] = jsonEncode(groups);
    await pumpPanel(tester);

    await openScopeMenu(tester);
    final last = find.text('ID 2 000 000 023');
    expect(last, findsOneWidget);
    await tester.ensureVisible(last);
    await tester.pumpAndSettle();
    await tester.tap(last);
    await tester.pumpAndSettle();
    expect(find.text('p23'), findsOneWidget);
    expect(find.text('/p23'), findsOneWidget);
  });

  testWidgets('deletes a favorite', (tester) async {
    await pumpPanel(tester);
    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    expect(find.text('docs'), findsNothing);
    expect(find.text('No saved paths'), findsOneWidget);
    final saved = binding.options[kPathFavoritesOptionKey] ?? '';
    expect(saved.contains('docs'), isFalse);
  });

  testWidgets('adds a path with the default name', (tester) async {
    await pumpPanel(tester);
    await tester.tap(find.text('Add path'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '/data');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('data'), findsOneWidget);
    expect(find.text('/data'), findsOneWidget);
  });
}
