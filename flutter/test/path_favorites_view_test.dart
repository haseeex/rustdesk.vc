import 'package:flutter/material.dart';
import 'package:flutter_hbb/common/widgets/path_favorites.dart';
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
}

void main() {
  late _Binding binding;

  setUp(() {
    binding = _Binding();
    platformFFI.setBindingForTesting(binding);
    binding.options[kPathFavoritesOptionKey] =
        r'{"local": [{"name": "docs", "path": "C:\\docs"}], "254841196": [{"name": "root", "path": "/root"}]}';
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

  testWidgets('shows favorites of the selected scope', (tester) async {
    await pumpPanel(tester);
    expect(find.text('docs'), findsOneWidget);
    expect(find.text(r'C:\docs'), findsOneWidget);

    await tester.tap(find.text('Peer ID 254841196 (1)'));
    await tester.pumpAndSettle();
    expect(find.text('root'), findsOneWidget);
    expect(find.text('/root'), findsOneWidget);
    expect(find.text('docs'), findsNothing);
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
