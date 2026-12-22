import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common/widgets/sidebar_background.dart';
import 'package:flutter_hbb/generated_bridge.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

class _Binding extends Fake implements RustdeskImpl {
  @override
  String translate(
          {required String name, required String locale, dynamic hint}) =>
      name;
}

void main() {
  setUpAll(() {
    platformFFI.setBindingForTesting(_Binding());
  });

  Uint8List pngBytes(int width, int height) {
    final image = img.Image(width: width, height: height);
    return Uint8List.fromList(img.encodePng(image));
  }

  testWidgets('confirming without dragging returns the full image',
      (tester) async {
    Rect? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Center(
          child: ElevatedButton(
            onPressed: () async {
              result = await showDialog<Rect>(
                context: context,
                builder: (_) => SidebarBgCropDialog(
                  imageBytes: pngBytes(100, 100),
                  imageWidth: 100,
                  imageHeight: 100,
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Crop image'), findsOneWidget);

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(result, const Rect.fromLTWH(0, 0, 1, 1));
  });

  testWidgets('dragging on the preview selects a crop area', (tester) async {
    Rect? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Center(
          child: ElevatedButton(
            onPressed: () async {
              result = await showDialog<Rect>(
                context: context,
                builder: (_) => SidebarBgCropDialog(
                  imageBytes: pngBytes(100, 100),
                  imageWidth: 100,
                  imageHeight: 100,
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final area = find.byKey(const ValueKey('sidebar_bg_crop_area'));
    expect(area, findsOneWidget);
    final areaRect = tester.getRect(area);
    // The 100x100 source image is drawn as 400x400 (contain) centered in the
    // 560x400 preview: image starts at x = (560 - 400) / 2 = 80.
    final start = areaRect.topLeft + const Offset(80 + 100, 50);
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(const Offset(20, 20));
    await tester.pump();
    await gesture.moveBy(const Offset(80, 80));
    await tester.pump();
    await gesture.up();
    await tester.pump();

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(result, isNotNull);
    expect(result!.left, closeTo(0.25, 0.02));
    expect(result!.top, closeTo(0.125, 0.02));
    expect(result!.right, closeTo(0.50, 0.02));
    expect(result!.bottom, closeTo(0.375, 0.02));
  });

  testWidgets('reset restores the full image after a selection', (tester) async {
    Rect? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Center(
          child: ElevatedButton(
            onPressed: () async {
              result = await showDialog<Rect>(
                context: context,
                builder: (_) => SidebarBgCropDialog(
                  imageBytes: pngBytes(100, 100),
                  imageWidth: 100,
                  imageHeight: 100,
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final areaRect =
        tester.getRect(find.byKey(const ValueKey('sidebar_bg_crop_area')));
    await tester.dragFrom(
        areaRect.topLeft + const Offset(180, 50), const Offset(100, 100));
    await tester.pump();

    await tester.tap(find.text('Reset'));
    await tester.pump();

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(result, const Rect.fromLTWH(0, 0, 1, 1));
  });
}
