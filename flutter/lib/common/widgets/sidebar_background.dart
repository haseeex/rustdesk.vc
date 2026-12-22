import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:get/get.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

/// Local option keys for the home page sidebar background.
/// Stored in LocalConfig `[ui_flutter]` via getLocalFlutterOption/setLocalFlutterOption.
const String kSidebarBgEnableKey = 'sidebar-bg-enable';
const String kSidebarBgKindKey = 'sidebar-bg-kind';
const String kSidebarBgImageKey = 'sidebar-bg-image';
const String kSidebarBgSourceKey = 'sidebar-bg-source';
const String kSidebarBgOpacityKey = 'sidebar-bg-opacity';
const String kSidebarBgBlurKey = 'sidebar-bg-blur';
const String kSidebarBgFitKey = 'sidebar-bg-fit';
const String kSidebarBgAlignKey = 'sidebar-bg-align';

const List<String> kSidebarBgKeys = [
  kSidebarBgEnableKey,
  kSidebarBgKindKey,
  kSidebarBgImageKey,
  kSidebarBgSourceKey,
  kSidebarBgOpacityKey,
  kSidebarBgBlurKey,
  kSidebarBgFitKey,
  kSidebarBgAlignKey,
];

const String kSidebarBgKindDefault = 'default';
const String kSidebarBgKindCustom = 'custom';

const String kSidebarBgFitCover = 'cover';
const String kSidebarBgFitContain = 'contain';
const String kSidebarBgFitFill = 'fill';
const String kSidebarBgFitTile = 'tile';

const List<String> kSidebarBgFits = [
  kSidebarBgFitCover,
  kSidebarBgFitContain,
  kSidebarBgFitFill,
  kSidebarBgFitTile,
];

const String kSidebarBgAlignCenter = 'center';
const List<String> kSidebarBgAlignKeys = [
  'topLeft',
  'topCenter',
  'topRight',
  'centerLeft',
  'center',
  'centerRight',
  'bottomLeft',
  'bottomCenter',
  'bottomRight',
];

const String kSidebarBgDefaultAsset = 'assets/sidebar_bg_default.png';

const double kSidebarBgOpacityMin = 0;
const double kSidebarBgOpacityMax = 100;
const double kSidebarBgOpacityDefault = 50;
const double kSidebarBgBlurMin = 0;
const double kSidebarBgBlurMax = 30;

class SidebarBgConfig {
  final bool enabled;
  final String kind;
  final String imagePath;
  final String sourcePath;
  final double opacity;
  final double blur;
  final String fit;
  final String align;

  const SidebarBgConfig({
    this.enabled = true,
    this.kind = kSidebarBgKindDefault,
    this.imagePath = '',
    this.sourcePath = '',
    this.opacity = kSidebarBgOpacityDefault,
    this.blur = kSidebarBgBlurMin,
    this.fit = kSidebarBgFitCover,
    this.align = kSidebarBgAlignCenter,
  });

  bool get hasCustomImage =>
      kind == kSidebarBgKindCustom &&
      imagePath.isNotEmpty &&
      File(imagePath).existsSync();

  factory SidebarBgConfig.load() {
    final values = <String, String>{
      for (final key in kSidebarBgKeys) key: bind.getLocalFlutterOption(k: key),
    };
    return SidebarBgConfig.fromOptions(values);
  }

  factory SidebarBgConfig.fromOptions(Map<String, String> options) {
    String get(String key) => options[key] ?? '';
    double parseNumber(
        String key, double fallback, double min, double max) {
      final value = double.tryParse(get(key));
      if (value == null || value.isNaN || value.isInfinite) return fallback;
      return value.clamp(min, max).toDouble();
    }

    final rawFit = get(kSidebarBgFitKey);
    final rawAlign = get(kSidebarBgAlignKey);
    return SidebarBgConfig(
      enabled: get(kSidebarBgEnableKey) != 'N',
      kind: get(kSidebarBgKindKey) == kSidebarBgKindCustom
          ? kSidebarBgKindCustom
          : kSidebarBgKindDefault,
      imagePath: get(kSidebarBgImageKey),
      sourcePath: get(kSidebarBgSourceKey),
      opacity: parseNumber(kSidebarBgOpacityKey, kSidebarBgOpacityDefault,
          kSidebarBgOpacityMin, kSidebarBgOpacityMax),
      blur: parseNumber(
          kSidebarBgBlurKey, kSidebarBgBlurMin, kSidebarBgBlurMin, kSidebarBgBlurMax),
      fit: kSidebarBgFits.contains(rawFit) ? rawFit : kSidebarBgFitCover,
      align: kSidebarBgAlignKeys.contains(rawAlign)
          ? rawAlign
          : kSidebarBgAlignCenter,
    );
  }

  Map<String, String> toOptions() => {
        kSidebarBgEnableKey: enabled ? 'Y' : 'N',
        kSidebarBgKindKey: kind,
        kSidebarBgImageKey: imagePath,
        kSidebarBgSourceKey: sourcePath,
        kSidebarBgOpacityKey: opacity.toString(),
        kSidebarBgBlurKey: blur.toString(),
        kSidebarBgFitKey: fit,
        kSidebarBgAlignKey: align,
      };

  void save() {
    toOptions().forEach((key, value) {
      if (bind.getLocalFlutterOption(k: key) != value) {
        bind.setLocalFlutterOption(k: key, v: value);
      }
    });
  }

  SidebarBgConfig copyWith({
    bool? enabled,
    String? kind,
    String? imagePath,
    String? sourcePath,
    double? opacity,
    double? blur,
    String? fit,
    String? align,
  }) {
    return SidebarBgConfig(
      enabled: enabled ?? this.enabled,
      kind: kind ?? this.kind,
      imagePath: imagePath ?? this.imagePath,
      sourcePath: sourcePath ?? this.sourcePath,
      opacity: opacity ?? this.opacity,
      blur: blur ?? this.blur,
      fit: fit ?? this.fit,
      align: align ?? this.align,
    );
  }
}

/// Reactive state shared between the settings page and the home page sidebar.
final sidebarBgConfigRx = const SidebarBgConfig().obs;
bool _sidebarBgConfigLoaded = false;

SidebarBgConfig loadSidebarBgConfig() {
  if (!_sidebarBgConfigLoaded) {
    _sidebarBgConfigLoaded = true;
    try {
      sidebarBgConfigRx.value = SidebarBgConfig.load();
    } catch (e) {
      debugPrint('Failed to load sidebar background config: $e');
    }
  }
  return sidebarBgConfigRx.value;
}

void applySidebarBgConfig(SidebarBgConfig config, {bool persist = true}) {
  _sidebarBgConfigLoaded = true;
  sidebarBgConfigRx.value = config;
  if (persist) {
    try {
      config.save();
    } catch (e) {
      debugPrint('Failed to save sidebar background config: $e');
    }
  }
}

Alignment sidebarBgAlignment(String key) {
  switch (key) {
    case 'topLeft':
      return Alignment.topLeft;
    case 'topCenter':
      return Alignment.topCenter;
    case 'topRight':
      return Alignment.topRight;
    case 'centerLeft':
      return Alignment.centerLeft;
    case 'centerRight':
      return Alignment.centerRight;
    case 'bottomLeft':
      return Alignment.bottomLeft;
    case 'bottomCenter':
      return Alignment.bottomCenter;
    case 'bottomRight':
      return Alignment.bottomRight;
    case 'center':
    default:
      return Alignment.center;
  }
}

/// Maps a normalized selection (0..1) to a pixel crop rect `(x, y, width, height)`.
(int, int, int, int)? sidebarBgCropRect(
    Rect selection, int imageWidth, int imageHeight) {
  if (imageWidth <= 0 || imageHeight <= 0) return null;
  int clampInt(int v, int min, int max) => v < min ? min : (v > max ? max : v);
  final left = selection.left.clamp(0.0, 1.0).toDouble();
  final top = selection.top.clamp(0.0, 1.0).toDouble();
  final right = selection.right.clamp(0.0, 1.0).toDouble();
  final bottom = selection.bottom.clamp(0.0, 1.0).toDouble();
  final x = clampInt((left * imageWidth).floor(), 0, imageWidth - 1);
  final y = clampInt((top * imageHeight).floor(), 0, imageHeight - 1);
  final x2 = clampInt((right * imageWidth).ceil(), x + 1, imageWidth);
  final y2 = clampInt((bottom * imageHeight).ceil(), y + 1, imageHeight);
  return (x, y, x2 - x, y2 - y);
}

/// Rect (in box coordinates) where an image is drawn with `BoxFit.contain`.
Rect sidebarBgContainRect(Size box, int imageWidth, int imageHeight) {
  if (imageWidth <= 0 ||
      imageHeight <= 0 ||
      box.width <= 0 ||
      box.height <= 0) {
    return Rect.zero;
  }
  final aspect = imageWidth / imageHeight;
  double width, height;
  if (box.width / box.height > aspect) {
    height = box.height;
    width = height * aspect;
  } else {
    width = box.width;
    height = width / aspect;
  }
  return Rect.fromLTWH((box.width - width) / 2, (box.height - height) / 2,
      width, height);
}

/// Crops [bytes] by [selection] (normalized 0..1) and returns PNG bytes.
Uint8List? cropSidebarBgBytes(Uint8List bytes, Rect selection) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  final crop = sidebarBgCropRect(selection, decoded.width, decoded.height);
  if (crop == null) return null;
  final (x, y, width, height) = crop;
  final cropped =
      img.copyCrop(decoded, x: x, y: y, width: width, height: height);
  return img.encodePng(cropped);
}

BoxFit _sidebarBgBoxFit(String fit) {
  switch (fit) {
    case kSidebarBgFitContain:
      return BoxFit.contain;
    case kSidebarBgFitFill:
      return BoxFit.fill;
    case kSidebarBgFitTile:
      return BoxFit.none;
    case kSidebarBgFitCover:
    default:
      return BoxFit.cover;
  }
}

/// Renders the background image of the home page sidebar.
/// Wrap with [Obx] and pass [sidebarBgConfigRx.value] to keep it up to date.
class SidebarBackground extends StatelessWidget {
  final SidebarBgConfig config;

  const SidebarBackground({Key? key, required this.config}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (!config.enabled) return const SizedBox.shrink();
    final custom = config.hasCustomImage;
    final fit = _sidebarBgBoxFit(config.fit);
    final repeat =
        config.fit == kSidebarBgFitTile ? ImageRepeat.repeat : ImageRepeat.noRepeat;
    final alignment = sidebarBgAlignment(config.align);
    Widget image = custom
        ? Image.file(
            File(config.imagePath),
            fit: fit,
            repeat: repeat,
            alignment: alignment,
            gaplessPlayback: true,
          )
        : Image.asset(
            kSidebarBgDefaultAsset,
            fit: fit,
            repeat: repeat,
            alignment: alignment,
            gaplessPlayback: true,
          );

    if (config.blur > 0) {
      // Scale up a bit so the blurred edges do not fade out.
      image = ClipRect(
        child: Transform.scale(
          scale: 1.08,
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.blur(
              sigmaX: config.blur,
              sigmaY: config.blur,
            ),
            child: image,
          ),
        ),
      );
    }
    final opacity = (config.opacity / 100).clamp(0.0, 1.0).toDouble();
    if (opacity < 1.0) {
      image = Opacity(opacity: opacity, child: image);
    }
    return IgnorePointer(
      child: ClipRect(
        child: SizedBox.expand(child: image),
      ),
    );
  }
}

enum _CropDragMode {
  none,
  create,
  move,
  topLeft,
  topCenter,
  topRight,
  centerLeft,
  centerRight,
  bottomLeft,
  bottomCenter,
  bottomRight,
}

class SidebarBgCropDialog extends StatefulWidget {
  final Uint8List imageBytes;
  final int imageWidth;
  final int imageHeight;

  const SidebarBgCropDialog({
    Key? key,
    required this.imageBytes,
    required this.imageWidth,
    required this.imageHeight,
  }) : super(key: key);

  @override
  State<SidebarBgCropDialog> createState() => _SidebarBgCropDialogState();
}

class _SidebarBgCropDialogState extends State<SidebarBgCropDialog> {
  static const double _previewWidth = 560;
  static const double _previewHeight = 400;
  static const double _handleHitSize = 14;
  static const double _minSelectionScreen = 24;

  Rect _selection = const Rect.fromLTWH(0, 0, 1, 1);
  Rect _selectionBeforeDrag = const Rect.fromLTWH(0, 0, 1, 1);
  Rect _imageRect = Rect.zero;
  _CropDragMode _dragMode = _CropDragMode.none;
  Offset _dragStartNorm = Offset.zero;

  Offset _toNorm(Offset local) {
    if (_imageRect.width <= 0 || _imageRect.height <= 0) return Offset.zero;
    return Offset(
      ((local.dx - _imageRect.left) / _imageRect.width).clamp(0.0, 1.0),
      ((local.dy - _imageRect.top) / _imageRect.height).clamp(0.0, 1.0),
    );
  }

  Rect _selectionScreenRect() {
    return Rect.fromLTRB(
      _imageRect.left + _selection.left * _imageRect.width,
      _imageRect.top + _selection.top * _imageRect.height,
      _imageRect.left + _selection.right * _imageRect.width,
      _imageRect.top + _selection.bottom * _imageRect.height,
    );
  }

  List<(Offset, _CropDragMode)> _handlePoints(Rect rect) => [
        (rect.topLeft, _CropDragMode.topLeft),
        (rect.topCenter, _CropDragMode.topCenter),
        (rect.topRight, _CropDragMode.topRight),
        (rect.centerLeft, _CropDragMode.centerLeft),
        (rect.centerRight, _CropDragMode.centerRight),
        (rect.bottomLeft, _CropDragMode.bottomLeft),
        (rect.bottomCenter, _CropDragMode.bottomCenter),
        (rect.bottomRight, _CropDragMode.bottomRight),
      ];

  void _onPointerDown(PointerDownEvent event) {
    final local = event.localPosition;
    if (!_imageRect.contains(local)) {
      _dragMode = _CropDragMode.none;
      return;
    }
    final selRect = _selectionScreenRect();
    for (final (point, mode) in _handlePoints(selRect)) {
      if ((local - point).distance <= _handleHitSize) {
        _dragMode = mode;
        _dragStartNorm = _toNorm(local);
        _selectionBeforeDrag = _selection;
        return;
      }
    }
    final fullSelection =
        _selection.width >= 1.0 && _selection.height >= 1.0;
    if (selRect.contains(local) && !fullSelection) {
      _dragMode = _CropDragMode.move;
      _dragStartNorm = _toNorm(local);
      _selectionBeforeDrag = _selection;
      return;
    }
    // Dragging outside the selection, or anywhere while the whole image is
    // selected, starts a new selection.
    final p = _toNorm(local);
    _selectionBeforeDrag = _selection;
    _dragMode = _CropDragMode.create;
    _dragStartNorm = p;
    setState(() => _selection = Rect.fromPoints(p, p));
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (_dragMode == _CropDragMode.none) return;
    final p = _toNorm(event.localPosition);
    switch (_dragMode) {
      case _CropDragMode.none:
        break;
      case _CropDragMode.create:
        setState(() {
          _selection = Rect.fromPoints(_dragStartNorm, p);
        });
        break;
      case _CropDragMode.move:
        setState(() {
          _selection = _clampTranslatedRect(
              _selectionBeforeDrag, p - _dragStartNorm);
        });
        break;
      default:
        setState(() {
          _selection = _resizeSelection(_selectionBeforeDrag, _dragMode, p);
        });
        break;
    }
  }

  void _onPointerUp() {
    if (_dragMode == _CropDragMode.create) {
      final r = _selectionScreenRect();
      if (r.width < _minSelectionScreen || r.height < _minSelectionScreen) {
        setState(() => _selection = _selectionBeforeDrag);
      }
    }
    _dragMode = _CropDragMode.none;
  }

  Rect _clampTranslatedRect(Rect rect, Offset delta) {
    double dx = delta.dx, dy = delta.dy;
    if (rect.left + dx < 0) dx = -rect.left;
    if (rect.right + dx > 1) dx = 1 - rect.right;
    if (rect.top + dy < 0) dy = -rect.top;
    if (rect.bottom + dy > 1) dy = 1 - rect.bottom;
    return rect.translate(dx, dy);
  }

  double _clampSafe(double v, double lo, double hi) =>
      hi <= lo ? lo : v.clamp(lo, hi);

  Rect _resizeSelection(Rect start, _CropDragMode mode, Offset p) {
    final minW = _imageRect.width > 0
        ? _minSelectionScreen / _imageRect.width
        : 0.0;
    final minH = _imageRect.height > 0
        ? _minSelectionScreen / _imageRect.height
        : 0.0;
    double left = start.left;
    double top = start.top;
    double right = start.right;
    double bottom = start.bottom;
    switch (mode) {
      case _CropDragMode.topLeft:
        left = _clampSafe(p.dx, 0.0, right - minW);
        top = _clampSafe(p.dy, 0.0, bottom - minH);
        break;
      case _CropDragMode.topCenter:
        top = _clampSafe(p.dy, 0.0, bottom - minH);
        break;
      case _CropDragMode.topRight:
        right = _clampSafe(p.dx, left + minW, 1.0);
        top = _clampSafe(p.dy, 0.0, bottom - minH);
        break;
      case _CropDragMode.centerLeft:
        left = _clampSafe(p.dx, 0.0, right - minW);
        break;
      case _CropDragMode.centerRight:
        right = _clampSafe(p.dx, left + minW, 1.0);
        break;
      case _CropDragMode.bottomLeft:
        left = _clampSafe(p.dx, 0.0, right - minW);
        bottom = _clampSafe(p.dy, top + minH, 1.0);
        break;
      case _CropDragMode.bottomCenter:
        bottom = _clampSafe(p.dy, top + minH, 1.0);
        break;
      case _CropDragMode.bottomRight:
        right = _clampSafe(p.dx, left + minW, 1.0);
        bottom = _clampSafe(p.dy, top + minH, 1.0);
        break;
      default:
        break;
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  @override
  Widget build(BuildContext context) {
    final cropW = (_selection.width * widget.imageWidth).round();
    final cropH = (_selection.height * widget.imageHeight).round();
    return AlertDialog(
      scrollable: true,
      title: Text(translate('Crop image')),
      content: SizedBox(
        width: _previewWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(translate('Drag to select the crop area')),
            const SizedBox(height: 10),
            SizedBox(
              key: const ValueKey('sidebar_bg_crop_area'),
              width: _previewWidth,
              height: _previewHeight,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final imageRect = sidebarBgContainRect(
                    Size(constraints.maxWidth, constraints.maxHeight),
                    widget.imageWidth,
                    widget.imageHeight,
                  );
                  _imageRect = imageRect;
                  // Raw pointer events: a pan recognizer would lose the gesture
                  // arena to the dialog's scroll view on vertical drags.
                  return Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: _onPointerDown,
                    onPointerMove: _onPointerMove,
                    onPointerUp: (_) => _onPointerUp(),
                    onPointerCancel: (_) => _onPointerUp(),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Positioned.fromRect(
                          rect: imageRect,
                          child: Image.memory(
                            widget.imageBytes,
                            fit: BoxFit.fill,
                            gaplessPlayback: true,
                          ),
                        ),
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _SidebarBgCropPainter(
                              selectionScreenRect:
                                  _selectionScreenRect(),
                              imageRect: imageRect,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${translate('Selection')}: $cropW x $cropH',
              style: const TextStyle(fontSize: 13),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => setState(
              () => _selection = const Rect.fromLTWH(0, 0, 1, 1)),
          child: Text(translate('Reset')),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(translate('Cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_selection),
          child: Text(translate('OK')),
        ),
      ],
    );
  }
}

class _SidebarBgCropPainter extends CustomPainter {
  final Rect selectionScreenRect;
  final Rect imageRect;

  _SidebarBgCropPainter({
    required this.selectionScreenRect,
    required this.imageRect,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final sel = selectionScreenRect;

    // Shade the area outside the selection, inside the image.
    final full = Path()..addRect(imageRect);
    final hole = Path()..addRect(sel);
    final shadePath = Path.combine(PathOperation.difference, full, hole);
    canvas.drawPath(
      shadePath,
      Paint()
        ..color = Colors.black.withOpacity(0.45)
        ..style = PaintingStyle.fill,
    );

    // Rule of thirds grid inside the selection.
    final gridPaint = Paint()
      ..color = Colors.white.withOpacity(0.5)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    for (var i = 1; i < 3; i++) {
      final x = sel.left + sel.width * i / 3;
      canvas.drawLine(Offset(x, sel.top), Offset(x, sel.bottom), gridPaint);
      final y = sel.top + sel.height * i / 3;
      canvas.drawLine(Offset(sel.left, y), Offset(sel.right, y), gridPaint);
    }

    // Selection border.
    canvas.drawRect(
      sel,
      Paint()
        ..color = Colors.white
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
    canvas.drawRect(
      sel.inflate(1.5),
      Paint()
        ..color = Colors.black.withOpacity(0.6)
        ..strokeWidth = 1
        ..style = PaintingStyle.stroke,
    );

    // Resize handles.
    final fill = Paint()..color = Colors.white;
    final stroke = Paint()
      ..color = Colors.black.withOpacity(0.7)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    for (final p in [
      sel.topLeft,
      sel.topCenter,
      sel.topRight,
      sel.centerLeft,
      sel.centerRight,
      sel.bottomLeft,
      sel.bottomCenter,
      sel.bottomRight,
    ]) {
      final r = Rect.fromCenter(center: p, width: 8, height: 8);
      canvas.drawRect(r, fill);
      canvas.drawRect(r, stroke);
    }
  }

  @override
  bool shouldRepaint(covariant _SidebarBgCropPainter oldDelegate) {
    return oldDelegate.selectionScreenRect != selectionScreenRect ||
        oldDelegate.imageRect != imageRect;
  }
}

Future<Directory> _sidebarBgDir() async {
  final supportDir = await getApplicationSupportDirectory();
  final dir = Directory('${supportDir.path}${Platform.pathSeparator}sidebar_bg');
  if (!await dir.exists()) {
    await dir.create(recursive: true);
  }
  return dir;
}

Future<Rect?> _showCropDialog(
    BuildContext context, Uint8List bytes, int width, int height) {
  return showDialog<Rect>(
    context: context,
    builder: (_) => SidebarBgCropDialog(
      imageBytes: bytes,
      imageWidth: width,
      imageHeight: height,
    ),
  );
}

/// Lets the user pick an image file, select a crop area, then saves the result
/// as the custom sidebar background.
Future<bool> selectSidebarBgCustomImage(BuildContext context) async {
  FilePickerResult? result;
  try {
    result = await FilePicker.platform.pickFiles(type: FileType.image);
  } catch (e) {
    debugPrint('Failed to pick sidebar background image: $e');
    return false;
  }
  final path =
      result != null && result.files.isNotEmpty ? result.files.first.path : null;
  if (path == null || path.isEmpty) return false;
  Uint8List bytes;
  try {
    bytes = await File(path).readAsBytes();
  } catch (e) {
    debugPrint('Failed to read sidebar background image: $e');
    showToast(translate('Failed to read image'));
    return false;
  }
  return _cropAndSaveSidebarBg(context, bytes);
}

/// Re-opens the crop dialog for the original (uncropped) custom image.
Future<bool> recropSidebarBgCustomImage(BuildContext context) async {
  final config = loadSidebarBgConfig();
  var path = config.sourcePath;
  if (path.isEmpty || !File(path).existsSync()) {
    path = config.imagePath;
  }
  if (path.isEmpty || !File(path).existsSync()) return false;
  Uint8List bytes;
  try {
    bytes = await File(path).readAsBytes();
  } catch (e) {
    debugPrint('Failed to read sidebar background image: $e');
    showToast(translate('Failed to read image'));
    return false;
  }
  return _cropAndSaveSidebarBg(context, bytes);
}

Future<bool> _cropAndSaveSidebarBg(
    BuildContext context, Uint8List bytes) async {
  ui.Image? decoded;
  try {
    decoded = await decodeImageFromList(bytes);
  } catch (e) {
    debugPrint('Failed to decode sidebar background image: $e');
  }
  if (decoded == null) {
    showToast(translate('Failed to read image'));
    return false;
  }
  final width = decoded.width;
  final height = decoded.height;
  decoded.dispose();
  if (width <= 0 || height <= 0) {
    showToast(translate('Failed to read image'));
    return false;
  }
  if (!context.mounted) return false;
  final selection = await _showCropDialog(context, bytes, width, height);
  if (selection == null) return false;
  try {
    final dir = await _sidebarBgDir();
    final sourceFile = File('${dir.path}${Platform.pathSeparator}source.img');
    await sourceFile.writeAsBytes(bytes, flush: true);
    final cropped = cropSidebarBgBytes(bytes, selection);
    if (cropped == null) {
      showToast(translate('Failed to save image'));
      return false;
    }
    final customFile = File('${dir.path}${Platform.pathSeparator}custom.png');
    await customFile.writeAsBytes(cropped, flush: true);
    // The file path stays the same across crops, so drop the cached image.
    await FileImage(customFile).evict();
    final config = loadSidebarBgConfig().copyWith(
      kind: kSidebarBgKindCustom,
      imagePath: customFile.path,
      sourcePath: sourceFile.path,
    );
    applySidebarBgConfig(config);
    return true;
  } catch (e) {
    debugPrint('Failed to save sidebar background image: $e');
    showToast(translate('Failed to save image'));
    return false;
  }
}
