import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common/widgets/sidebar_background.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  group('SidebarBgConfig', () {
    test('defaults to the bundled image with half opacity cover fit', () {
      final config = SidebarBgConfig.fromOptions(const {});
      expect(config.enabled, isTrue);
      expect(config.kind, kSidebarBgKindDefault);
      expect(config.imagePath, isEmpty);
      expect(config.fit, kSidebarBgFitCover);
      expect(config.align, kSidebarBgAlignCenter);
      expect(config.opacity, kSidebarBgOpacityDefault);
      expect(config.opacity, 50);
      expect(config.blur, kSidebarBgBlurMin);
    });

    test('round-trips through options', () {
      const config = SidebarBgConfig(
        enabled: false,
        kind: kSidebarBgKindCustom,
        imagePath: '/tmp/custom.png',
        sourcePath: '/tmp/source.img',
        opacity: 60,
        blur: 12,
        fit: kSidebarBgFitContain,
        align: 'bottomRight',
      );
      final restored = SidebarBgConfig.fromOptions(config.toOptions());
      expect(restored.enabled, isFalse);
      expect(restored.kind, kSidebarBgKindCustom);
      expect(restored.imagePath, '/tmp/custom.png');
      expect(restored.sourcePath, '/tmp/source.img');
      expect(restored.opacity, 60);
      expect(restored.blur, 12);
      expect(restored.fit, kSidebarBgFitContain);
      expect(restored.align, 'bottomRight');
    });

    test('falls back for invalid values', () {
      final config = SidebarBgConfig.fromOptions(const {
        kSidebarBgFitKey: 'unknown',
        kSidebarBgAlignKey: 'nowhere',
        kSidebarBgOpacityKey: 'abc',
        kSidebarBgBlurKey: '999',
      });
      expect(config.fit, kSidebarBgFitCover);
      expect(config.align, kSidebarBgAlignCenter);
      expect(config.opacity, kSidebarBgOpacityDefault);
      expect(config.blur, kSidebarBgBlurMax);
    });
  });

  group('sidebarBgCropRect', () {
    test('full selection maps to the whole image', () {
      expect(sidebarBgCropRect(const Rect.fromLTWH(0, 0, 1, 1), 768, 987),
          (0, 0, 768, 987));
    });

    test('selection maps to pixels and is clamped to the image', () {
      expect(
          sidebarBgCropRect(
              const Rect.fromLTRB(0.25, 0.5, 0.75, 1.0), 400, 200),
          (100, 100, 200, 100));
      expect(
          sidebarBgCropRect(
              const Rect.fromLTRB(-0.2, -0.5, 1.5, 2.0), 100, 80),
          (0, 0, 100, 80));
    });

    test('returns null for empty image sizes', () {
      expect(
          sidebarBgCropRect(const Rect.fromLTWH(0, 0, 1, 1), 0, 100), isNull);
    });
  });

  group('sidebarBgContainRect', () {
    test('centers wide images in a square box', () {
      final rect = sidebarBgContainRect(const Size(200, 200), 400, 200);
      expect(rect, const Rect.fromLTWH(0, 50, 200, 100));
    });

    test('centers tall images in a square box', () {
      final rect = sidebarBgContainRect(const Size(200, 200), 100, 200);
      expect(rect, const Rect.fromLTWH(50, 0, 100, 200));
    });
  });

  test('cropSidebarBgBytes crops the encoded image', () {
    final source = img.Image(width: 40, height: 20);
    for (var y = 0; y < 20; y++) {
      for (var x = 0; x < 40; x++) {
        source.setPixelRgba(x, y, x * 5, y * 10, 0, 255);
      }
    }
    final bytes = Uint8List.fromList(img.encodePng(source));
    final croppedBytes =
        cropSidebarBgBytes(bytes, const Rect.fromLTRB(0.25, 0.0, 0.75, 1.0));
    expect(croppedBytes, isNotNull);
    final cropped = img.decodeImage(croppedBytes!);
    expect(cropped, isNotNull);
    expect(cropped!.width, 20);
    expect(cropped.height, 20);
  });

  test('sidebarBgAlignment maps all anchor keys', () {
    expect(sidebarBgAlignment('topLeft'), Alignment.topLeft);
    expect(sidebarBgAlignment('topCenter'), Alignment.topCenter);
    expect(sidebarBgAlignment('topRight'), Alignment.topRight);
    expect(sidebarBgAlignment('centerLeft'), Alignment.centerLeft);
    expect(sidebarBgAlignment('center'), Alignment.center);
    expect(sidebarBgAlignment('centerRight'), Alignment.centerRight);
    expect(sidebarBgAlignment('bottomLeft'), Alignment.bottomLeft);
    expect(sidebarBgAlignment('bottomCenter'), Alignment.bottomCenter);
    expect(sidebarBgAlignment('bottomRight'), Alignment.bottomRight);
    expect(sidebarBgAlignment('invalid'), Alignment.center);
  });
}
