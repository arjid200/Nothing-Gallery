import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:nothing_gallery/classes/classes.dart';
import 'package:nothing_gallery/constants/constants.dart';
import 'package:nothing_gallery/main.dart';
import 'package:nothing_gallery/style.dart';
import 'package:photo_manager/photo_manager.dart';

enum _EditorTab { crop, adjust, filter, draw, blur, text }

class _DrawStroke {
  final List<Offset> points; // normalized 0..1 relative to displayed image
  final Color color;
  final double strokeWidth;
  final bool isBlur;

  _DrawStroke({
    required this.points,
    required this.color,
    required this.strokeWidth,
    this.isBlur = false,
  });
}

class _TextOverlayItem {
  String text;
  Offset normalizedPos; // 0..1
  Color color;
  double fontSize;

  _TextOverlayItem({
    required this.text,
    this.normalizedPos = const Offset(0.5, 0.5),
    this.color = Colors.white,
    this.fontSize = 26,
  });
}

class PhotoEditorPage extends StatefulWidget {
  final AssetEntity? asset;
  final File? file;

  const PhotoEditorPage({super.key, this.asset, this.file});

  @override
  State<PhotoEditorPage> createState() => _PhotoEditorPageState();
}

class _PhotoEditorPageState extends State<PhotoEditorPage> {
  File? _sourceFile;
  ui.Image? _decodedImage;
  bool _loading = true;
  bool _saving = false;

  _EditorTab _activeTab = _EditorTab.adjust;

  // Transform
  int _quarterTurns = 0;
  bool _flipH = false;
  bool _flipV = false;
  Rect _cropRect = const Rect.fromLTWH(0, 0, 1, 1); // normalized 0..1
  double? _aspectRatio; // null = free

  // Adjustments
  double _brightness = 0.0; // -0.4 .. 0.4
  double _contrast = 1.0; // 0.5 .. 1.8
  double _saturation = 1.0; // 0.0 .. 2.0
  double _warmth = 0.0; // -0.3 .. 0.3
  double _vignette = 0.0; // 0.0 .. 0.8

  // Filters
  String _activeFilter = 'ORIGINAL';
  bool _addWatermark = false;

  // Draw & Blur
  final List<_DrawStroke> _strokes = [];
  _DrawStroke? _currentStroke;
  Color _brushColor = const Color(0xFFD71921);
  double _brushWidth = 6.0;

  // Text overlays
  final List<_TextOverlayItem> _textItems = [];
  int? _draggingTextIndex;

  static const Map<String, List<double>> _filterPresets = {
    'ORIGINAL': [
      1, 0, 0, 0, 0,
      0, 1, 0, 0, 0,
      0, 0, 1, 0, 0,
      0, 0, 0, 1, 0,
    ],
    'NOTHING MONO': [
      0.38, 0.72, 0.12, 0, -28,
      0.38, 0.72, 0.12, 0, -28,
      0.38, 0.72, 0.12, 0, -28,
      0, 0, 0, 1, 0,
    ],
    'MATTE FILM': [
      1.05, 0.04, 0, 0, 12,
      0, 1.02, 0.04, 0, 10,
      0.02, 0, 0.92, 0, 16,
      0, 0, 0, 1, 0,
    ],
    'VIVID': [
      1.28, -0.1, -0.1, 0, 0,
      -0.1, 1.28, -0.1, 0, 0,
      -0.1, -0.1, 1.28, 0, 0,
      0, 0, 0, 1, 0,
    ],
    'WARM': [
      1.14, 0.05, 0, 0, 10,
      0, 1.04, 0, 0, 4,
      0, 0, 0.86, 0, -8,
      0, 0, 0, 1, 0,
    ],
    'COOL': [
      0.88, 0, 0.05, 0, -6,
      0, 1.02, 0.04, 0, 2,
      0.04, 0.06, 1.16, 0, 10,
      0, 0, 0, 1, 0,
    ],
    'NOIR': [
      0.45, 0.85, 0.15, 0, -55,
      0.45, 0.85, 0.15, 0, -55,
      0.45, 0.85, 0.15, 0, -55,
      0, 0, 0, 1, 0,
    ],
  };

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  Future<void> _loadImage() async {
    File? f = widget.file;
    if (f == null && widget.asset != null) {
      f = await widget.asset!.originFile;
    }
    if (f == null || !await f.exists()) {
      if (mounted) {
        Fluttertoast.showToast(msg: "Unable to load image for editing");
        Navigator.pop(context);
      }
      return;
    }
    final bytes = await f.readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    if (mounted) {
      setState(() {
        _sourceFile = f;
        _decodedImage = frame.image;
        _loading = false;
      });
    }
  }

  List<double> _buildColorMatrix() {
    List<double> m = List<double>.from(_filterPresets[_activeFilter]!);

    // Apply saturation
    final double s = _saturation;
    final double invS = 1.0 - s;
    const double lumR = 0.2126;
    const double lumG = 0.7152;
    const double lumB = 0.0722;
    final List<double> satM = [
      lumR * invS + s, lumG * invS, lumB * invS, 0, 0,
      lumR * invS, lumG * invS + s, lumB * invS, 0, 0,
      lumR * invS, lumG * invS, lumB * invS + s, 0, 0,
      0, 0, 0, 1, 0,
    ];
    m = _multiplyMatrices(satM, m);

    // Apply contrast + brightness + warmth
    final double c = _contrast;
    final double t = (1.0 - c) * 127.5 + (_brightness * 255.0);
    final double w = _warmth * 60.0;
    final List<double> adjM = [
      c, 0, 0, 0, t + w,
      0, c, 0, 0, t + (w * 0.25),
      0, 0, c, 0, t - w,
      0, 0, 0, 1, 0,
    ];
    return _multiplyMatrices(adjM, m);
  }

  List<double> _multiplyMatrices(List<double> a, List<double> b) {
    final List<double> out = List<double>.filled(20, 0);
    for (int row = 0; row < 4; row++) {
      for (int col = 0; col < 5; col++) {
        double sum = 0;
        for (int k = 0; k < 4; k++) {
          sum += a[row * 5 + k] * b[k * 5 + col];
        }
        if (col == 4) {
          sum += a[row * 5 + 4];
        }
        out[row * 5 + col] = sum;
      }
    }
    return out;
  }

  void _applyAspectRatio(double? ratio) {
    setState(() {
      _aspectRatio = ratio;
      if (ratio == null || _decodedImage == null) {
        _cropRect = const Rect.fromLTWH(0, 0, 1, 1);
        return;
      }
      final bool swapped = _quarterTurns % 2 == 1;
      final double imgW =
          (swapped ? _decodedImage!.height : _decodedImage!.width).toDouble();
      final double imgH =
          (swapped ? _decodedImage!.width : _decodedImage!.height).toDouble();
      final double imgRatio = imgW / imgH;

      double w = 1.0;
      double h = 1.0;
      if (ratio > imgRatio) {
        h = imgRatio / ratio;
      } else {
        w = ratio / imgRatio;
      }
      _cropRect = Rect.fromLTWH((1.0 - w) / 2, (1.0 - h) / 2, w, h);
    });
  }

  Future<void> _addTextOverlay() async {
    final controller = TextEditingController();
    final String? entered = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color.fromRGBO(24, 28, 30, 1),
        title: Text("ADD TEXT", style: mainTextStyle(TextStyleType.alertTitle)),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: "Enter text...",
            hintStyle: TextStyle(color: Colors.white38),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text("CANCEL", style: mainTextStyle(TextStyleType.buttonText)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text("ADD",
                style: mainTextStyle(TextStyleType.buttonText)
                    .copyWith(color: nothingRed)),
          ),
        ],
      ),
    );
    if (entered != null && entered.isNotEmpty) {
      setState(() {
        _textItems.add(_TextOverlayItem(text: entered, color: _brushColor));
      });
    }
  }

  Future<void> _saveEditedImage() async {
    if (_decodedImage == null || _sourceFile == null || _saving) return;
    setState(() => _saving = true);

    try {
      final ui.Image src = _decodedImage!;
      final bool swapped = _quarterTurns % 2 == 1;
      final double transW = (swapped ? src.height : src.width).toDouble();
      final double transH = (swapped ? src.width : src.height).toDouble();

      // Cap max dimension at 3840px to prevent OOM on ultra-high-res photos
      final double maxSide = math.max(transW, transH);
      final double scale = maxSide > 3840 ? 3840 / maxSide : 1.0;

      final double cropW = (_cropRect.width * transW * scale).clamp(16.0, 4096.0);
      final double cropH =
          (_cropRect.height * transH * scale).clamp(16.0, 4096.0);
      final double wmH = _addWatermark ? math.max(56.0, cropH * 0.09) : 0.0;

      final ui.PictureRecorder recorder = ui.PictureRecorder();
      final Canvas canvas = Canvas(recorder);

      canvas.save();
      canvas.clipRect(Rect.fromLTWH(0, 0, cropW, cropH));
      canvas.translate(-_cropRect.left * transW * scale,
          -_cropRect.top * transH * scale);
      canvas.scale(scale, scale);

      // Transform around center of transformed image
      canvas.save();
      canvas.translate(transW / 2, transH / 2);
      if (_flipH) canvas.scale(-1, 1);
      if (_flipV) canvas.scale(1, -1);
      canvas.rotate(_quarterTurns * math.pi / 2);
      canvas.translate(-src.width / 2, -src.height / 2);

      final Paint imgPaint = Paint()
        ..colorFilter = ColorFilter.matrix(_buildColorMatrix())
        ..filterQuality = FilterQuality.high;
      canvas.drawImage(src, Offset.zero, imgPaint);
      canvas.restore();

      // Blur strokes
      final blurStrokes = _strokes.where((s) => s.isBlur).toList();
      if (blurStrokes.isNotEmpty) {
        final Path blurPath = Path();
        for (final s in blurStrokes) {
          if (s.points.isEmpty) continue;
          blurPath.moveTo(s.points.first.dx * transW, s.points.first.dy * transH);
          for (int i = 1; i < s.points.length; i++) {
            blurPath.lineTo(s.points[i].dx * transW, s.points[i].dy * transH);
          }
        }
        canvas.save();
        canvas.saveLayer(
          Rect.fromLTWH(0, 0, transW, transH),
          Paint()
            ..imageFilter = ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        );
        canvas.drawImageRect(
          src,
          Rect.fromLTWH(0, 0, src.width.toDouble(), src.height.toDouble()),
          Rect.fromLTWH(0, 0, transW, transH),
          Paint(),
        );
        canvas.restore();
        canvas.restore();
      }

      // Draw strokes (normal + privacy mosaic overlay)
      for (final s in _strokes) {
        if (s.points.length < 2) continue;
        final Path p = Path()
          ..moveTo(s.points.first.dx * transW, s.points.first.dy * transH);
        for (int i = 1; i < s.points.length; i++) {
          p.lineTo(s.points[i].dx * transW, s.points[i].dy * transH);
        }
        final Paint sp = Paint()
          ..color = s.isBlur ? Colors.black.withOpacity(0.55) : s.color
          ..strokeWidth = (s.strokeWidth / 350.0) * math.min(transW, transH)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..maskFilter = s.isBlur
              ? const ui.MaskFilter.blur(ui.BlurStyle.normal, 12)
              : null;
        canvas.drawPath(p, sp);
      }

      // Vignette
      if (_vignette > 0.01) {
        final Rect vigRect = Rect.fromLTWH(
          _cropRect.left * transW,
          _cropRect.top * transH,
          _cropRect.width * transW,
          _cropRect.height * transH,
        );
        final Paint vigPaint = Paint()
          ..shader = ui.Gradient.radial(
            vigRect.center,
            vigRect.longestSide * 0.7,
            [
              Colors.transparent,
              Colors.black.withOpacity(_vignette.clamp(0.0, 0.85)),
            ],
            const [0.45, 1.0],
          );
        canvas.drawRect(vigRect, vigPaint);
      }

      // Text overlays
      for (final item in _textItems) {
        final tp = TextPainter(
          text: TextSpan(
            text: item.text,
            style: TextStyle(
              color: item.color,
              fontSize: (item.fontSize / 350.0) * math.min(transW, transH),
              fontWeight: FontWeight.bold,
              shadows: const [
                Shadow(
                    color: Colors.black87, blurRadius: 8, offset: Offset(1, 2))
              ],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(
          canvas,
          Offset(
            item.normalizedPos.dx * transW - tp.width / 2,
            item.normalizedPos.dy * transH - tp.height / 2,
          ),
        );
      }

      canvas.restore(); // undo crop clip & scale

      if (_addWatermark && wmH > 0) {
        canvas.drawRect(
          Rect.fromLTWH(0, cropH, cropW, wmH),
          Paint()..color = const Color(0xFF0E1012),
        );
        final wmPainter = TextPainter(
          text: TextSpan(
            text:
                "SHOT ON NOTHING GALLERY  •  ${cropW.round()}×${cropH.round()}",
            style: TextStyle(
              color: Colors.white,
              fontSize: (wmH * 0.34).clamp(12.0, 32.0),
              letterSpacing: 2.0,
              fontWeight: FontWeight.w600,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        wmPainter.paint(
          canvas,
          Offset(24, cropH + (wmH - wmPainter.height) / 2),
        );
        canvas.drawCircle(
          Offset(cropW - 28, cropH + wmH / 2),
          (wmH * 0.14).clamp(4.0, 10.0),
          Paint()..color = nothingRed,
        );
      }

      final ui.Picture pic = recorder.endRecording();
      final ui.Image outImg =
          await pic.toImage(cropW.round(), (cropH + wmH).round());
      final ByteData? byteData =
          await outImg.toByteData(format: ui.ImageByteFormat.png);

      if (byteData != null) {
        final String parentDir = _sourceFile!.parent.path;
        final String baseName = _sourceFile!.path
            .split(Platform.pathSeparator)
            .last
            .replaceAll(RegExp(r'\.[^.]+$'), '');
        final String outPath =
            '$parentDir/${baseName}_edited_${DateTime.now().millisecondsSinceEpoch}.png';
        final File outFile = File(outPath);
        await outFile.writeAsBytes(byteData.buffer.asUint8List());
        await NativeGallery.scanFile(outPath);

        eventController.sink.add(Event(EventType.assetMoved, []));
        Fluttertoast.showToast(msg: "Saved edited copy");
        if (mounted) Navigator.pop(context, outPath);
      }
    } catch (e) {
      Fluttertoast.showToast(msg: "Failed to save: $e");
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          "EDIT PHOTO",
          style: mainTextStyle(TextStyleType.gridPageTitle),
        ),
        actions: [
          IconButton(
            tooltip: "Nothing Watermark Frame",
            icon: Icon(
              Icons.branding_watermark_outlined,
              color: _addWatermark ? nothingRed : Colors.white70,
            ),
            onPressed: () => setState(() => _addWatermark = !_addWatermark),
          ),
          if (_strokes.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.undo_rounded, color: Colors.white70),
              tooltip: "Undo stroke",
              onPressed: () => setState(() => _strokes.removeLast()),
            ),
          TextButton(
            onPressed: _loading || _saving ? null : _saveEditedImage,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: nothingRed),
                  )
                : Text(
                    "SAVE",
                    style: mainTextStyle(TextStyleType.buttonText).copyWith(
                      color: nothingRed,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
        ],
      ),
      body: _loading || _decodedImage == null
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : Column(
              children: [
                Expanded(child: _buildPreviewCanvas()),
                _buildTabControls(),
                _buildBottomTabs(),
              ],
            ),
    );
  }

  Widget _buildPreviewCanvas() {
    final bool swapped = _quarterTurns % 2 == 1;
    final double imgW =
        (swapped ? _decodedImage!.height : _decodedImage!.width).toDouble();
    final double imgH =
        (swapped ? _decodedImage!.width : _decodedImage!.height).toDouble();

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: AspectRatio(
          aspectRatio: imgW / imgH,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final Size boxSize = Size(constraints.maxWidth, constraints.maxHeight);
              return GestureDetector(
                onPanStart: (_activeTab == _EditorTab.draw ||
                        _activeTab == _EditorTab.blur)
                    ? (d) {
                        final norm = Offset(
                          (d.localPosition.dx / boxSize.width).clamp(0.0, 1.0),
                          (d.localPosition.dy / boxSize.height).clamp(0.0, 1.0),
                        );
                        setState(() {
                          _currentStroke = _DrawStroke(
                            points: [norm],
                            color: _brushColor,
                            strokeWidth: _brushWidth,
                            isBlur: _activeTab == _EditorTab.blur,
                          );
                          _strokes.add(_currentStroke!);
                        });
                      }
                    : null,
                onPanUpdate: (_activeTab == _EditorTab.draw ||
                        _activeTab == _EditorTab.blur)
                    ? (d) {
                        if (_currentStroke == null) return;
                        final norm = Offset(
                          (d.localPosition.dx / boxSize.width).clamp(0.0, 1.0),
                          (d.localPosition.dy / boxSize.height).clamp(0.0, 1.0),
                        );
                        setState(() {
                          _currentStroke!.points.add(norm);
                        });
                      }
                    : null,
                onPanEnd: (_) => _currentStroke = null,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColorFiltered(
                      colorFilter: ColorFilter.matrix(_buildColorMatrix()),
                      child: Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()
                          ..scale(_flipH ? -1.0 : 1.0, _flipV ? -1.0 : 1.0),
                        child: RotatedBox(
                          quarterTurns: _quarterTurns,
                          child: Image.file(
                            _sourceFile!,
                            fit: BoxFit.fill,
                          ),
                        ),
                      ),
                    ),
                    // Strokes overlay
                    CustomPaint(
                      painter: _StrokeOverlayPainter(_strokes, boxSize),
                    ),
                    // Vignette preview
                    if (_vignette > 0.01)
                      IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: RadialGradient(
                              radius: 0.85,
                              colors: [
                                Colors.transparent,
                                Colors.black
                                    .withOpacity(_vignette.clamp(0.0, 0.85)),
                              ],
                              stops: const [0.45, 1.0],
                            ),
                          ),
                        ),
                      ),
                    // Text overlays
                    for (int i = 0; i < _textItems.length; i++)
                      Positioned(
                        left: _textItems[i].normalizedPos.dx * boxSize.width - 80,
                        top: _textItems[i].normalizedPos.dy * boxSize.height - 20,
                        child: GestureDetector(
                          onPanStart: (_) => _draggingTextIndex = i,
                          onPanUpdate: (d) {
                            if (_draggingTextIndex != i) return;
                            setState(() {
                              _textItems[i].normalizedPos = Offset(
                                (_textItems[i].normalizedPos.dx +
                                        d.delta.dx / boxSize.width)
                                    .clamp(0.05, 0.95),
                                (_textItems[i].normalizedPos.dy +
                                        d.delta.dy / boxSize.height)
                                    .clamp(0.05, 0.95),
                              );
                            });
                          },
                          onLongPress: () {
                            setState(() => _textItems.removeAt(i));
                          },
                          child: SizedBox(
                            width: 160,
                            child: Text(
                              _textItems[i].text,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: _textItems[i].color,
                                fontSize: _textItems[i].fontSize,
                                fontWeight: FontWeight.bold,
                                shadows: const [
                                  Shadow(
                                      color: Colors.black87,
                                      blurRadius: 6,
                                      offset: Offset(1, 1)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    // Crop overlay
                    if (_activeTab == _EditorTab.crop)
                      _CropOverlay(
                        cropRect: _cropRect,
                        boxSize: boxSize,
                        onChanged: (next) => setState(() => _cropRect = next),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildTabControls() {
    switch (_activeTab) {
      case _EditorTab.crop:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    icon: const Icon(Icons.rotate_left_rounded,
                        color: Colors.white),
                    onPressed: () =>
                        setState(() => _quarterTurns = (_quarterTurns + 3) % 4),
                  ),
                  IconButton(
                    icon: const Icon(Icons.rotate_right_rounded,
                        color: Colors.white),
                    onPressed: () =>
                        setState(() => _quarterTurns = (_quarterTurns + 1) % 4),
                  ),
                  IconButton(
                    icon: const Icon(Icons.flip_rounded, color: Colors.white),
                    onPressed: () => setState(() => _flipH = !_flipH),
                  ),
                  IconButton(
                    icon: const Icon(Icons.swap_vert_rounded,
                        color: Colors.white),
                    onPressed: () => setState(() => _flipV = !_flipV),
                  ),
                ],
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _ratioChip('FREE', null),
                    _ratioChip('1:1', 1.0),
                    _ratioChip('4:3', 4 / 3),
                    _ratioChip('16:9', 16 / 9),
                    _ratioChip('9:16', 9 / 16),
                  ],
                ),
              ),
            ],
          ),
        );
      case _EditorTab.adjust:
        return Container(
          height: 145,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ListView(
            children: [
              _sliderRow('BRIGHTNESS', _brightness, -0.4, 0.4,
                  (v) => setState(() => _brightness = v)),
              _sliderRow('CONTRAST', _contrast, 0.5, 1.8,
                  (v) => setState(() => _contrast = v)),
              _sliderRow('SATURATION', _saturation, 0.0, 2.0,
                  (v) => setState(() => _saturation = v)),
              _sliderRow('WARMTH', _warmth, -0.3, 0.3,
                  (v) => setState(() => _warmth = v)),
              _sliderRow('VIGNETTE', _vignette, 0.0, 0.8,
                  (v) => setState(() => _vignette = v)),
            ],
          ),
        );
      case _EditorTab.filter:
        return SizedBox(
          height: 76,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            children: _filterPresets.keys.map((name) {
              final selected = _activeFilter == name;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(name),
                  selected: selected,
                  selectedColor: Colors.white,
                  backgroundColor: const Color.fromRGBO(28, 32, 34, 1),
                  labelStyle: TextStyle(
                    color: selected ? Colors.black : Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                  onSelected: (_) => setState(() => _activeFilter = name),
                ),
              );
            }).toList(),
          ),
        );
      case _EditorTab.draw:
      case _EditorTab.blur:
        final colors = [
          nothingRed,
          Colors.white,
          Colors.black,
          Colors.amber,
          Colors.lightBlueAccent,
        ];
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Column(
            children: [
              if (_activeTab == _EditorTab.draw)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: colors.map((c) {
                    final sel = _brushColor == c;
                    return GestureDetector(
                      onTap: () => setState(() => _brushColor = c),
                      child: Container(
                        width: 28,
                        height: 28,
                        margin: const EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: sel ? Colors.white : Colors.white24,
                            width: sel ? 3 : 1,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                )
              else
                Text(
                  "Paint over faces or sensitive text to blur",
                  style: mainTextStyle(TextStyleType.albumTitle2)
                      .copyWith(color: Colors.white60),
                ),
              _sliderRow('SIZE', _brushWidth, 3.0, 24.0,
                  (v) => setState(() => _brushWidth = v)),
            ],
          ),
        );
      case _EditorTab.text:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color.fromRGBO(32, 36, 40, 1),
              foregroundColor: Colors.white,
            ),
            onPressed: _addTextOverlay,
            icon: const Icon(Icons.text_fields_rounded),
            label: const Text("ADD TEXT LABEL (DRAG TO MOVE, HOLD TO REMOVE)"),
          ),
        );
    }
  }

  Widget _ratioChip(String label, double? ratio) {
    final selected = _aspectRatio == ratio;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        selectedColor: Colors.white,
        backgroundColor: const Color.fromRGBO(28, 32, 34, 1),
        labelStyle: TextStyle(
          color: selected ? Colors.black : Colors.white70,
          fontSize: 12,
        ),
        onSelected: (_) => _applyAspectRatio(ratio),
      ),
    );
  }

  Widget _sliderRow(String label, double val, double min, double max,
      ValueChanged<double> onChanged) {
    return Row(
      children: [
        SizedBox(
          width: 88,
          child: Text(
            label,
            style: mainTextStyle(TextStyleType.albumTitle3)
                .copyWith(color: Colors.white60),
          ),
        ),
        Expanded(
          child: Slider(
            value: val,
            min: min,
            max: max,
            activeColor: nothingRed,
            inactiveColor: Colors.white24,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  Widget _buildBottomTabs() {
    final tabs = [
      (_EditorTab.crop, Icons.crop_rotate_rounded, 'CROP'),
      (_EditorTab.adjust, Icons.tune_rounded, 'ADJUST'),
      (_EditorTab.filter, Icons.auto_awesome_rounded, 'FILTERS'),
      (_EditorTab.draw, Icons.brush_rounded, 'MARKUP'),
      (_EditorTab.blur, Icons.blur_on_rounded, 'BLUR'),
      (_EditorTab.text, Icons.title_rounded, 'TEXT'),
    ];
    return SafeArea(
      top: false,
      child: Container(
        color: const Color.fromRGBO(16, 18, 20, 1),
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: tabs.map((t) {
            final selected = _activeTab == t.$1;
            return GestureDetector(
              onTap: () => setState(() => _activeTab = t.$1),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(t.$2,
                      size: 22, color: selected ? nothingRed : Colors.white60),
                  const SizedBox(height: 3),
                  Text(
                    t.$3,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight:
                          selected ? FontWeight.bold : FontWeight.normal,
                      color: selected ? Colors.white : Colors.white54,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _StrokeOverlayPainter extends CustomPainter {
  final List<_DrawStroke> strokes;
  final Size boxSize;

  _StrokeOverlayPainter(this.strokes, this.boxSize);

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in strokes) {
      if (s.points.length < 2) continue;
      final path = Path()
        ..moveTo(
            s.points.first.dx * size.width, s.points.first.dy * size.height);
      for (int i = 1; i < s.points.length; i++) {
        path.lineTo(s.points[i].dx * size.width, s.points[i].dy * size.height);
      }
      final paint = Paint()
        ..color = s.isBlur ? Colors.black.withOpacity(0.6) : s.color
        ..strokeWidth = s.strokeWidth
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..maskFilter = s.isBlur
            ? const MaskFilter.blur(BlurStyle.normal, 8)
            : null;
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _StrokeOverlayPainter oldDelegate) => true;
}

class _CropOverlay extends StatelessWidget {
  final Rect cropRect;
  final Size boxSize;
  final ValueChanged<Rect> onChanged;

  const _CropOverlay({
    required this.cropRect,
    required this.boxSize,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final Rect px = Rect.fromLTWH(
      cropRect.left * boxSize.width,
      cropRect.top * boxSize.height,
      cropRect.width * boxSize.width,
      cropRect.height * boxSize.height,
    );

    return Stack(
      children: [
        // Dimmed outer area
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(painter: _CropMaskPainter(px)),
          ),
        ),
        // Draggable crop box
        Positioned.fromRect(
          rect: px,
          child: GestureDetector(
            onPanUpdate: (d) {
              final dx = d.delta.dx / boxSize.width;
              final dy = d.delta.dy / boxSize.height;
              final nextLeft =
                  (cropRect.left + dx).clamp(0.0, 1.0 - cropRect.width);
              final nextTop =
                  (cropRect.top + dy).clamp(0.0, 1.0 - cropRect.height);
              onChanged(Rect.fromLTWH(
                  nextLeft, nextTop, cropRect.width, cropRect.height));
            },
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
          ),
        ),
        // Bottom-right resize handle
        Positioned(
          left: px.right - 16,
          top: px.bottom - 16,
          child: GestureDetector(
            onPanUpdate: (d) {
              final nextW = (cropRect.width + d.delta.dx / boxSize.width)
                  .clamp(0.15, 1.0 - cropRect.left);
              final nextH = (cropRect.height + d.delta.dy / boxSize.height)
                  .clamp(0.15, 1.0 - cropRect.top);
              onChanged(
                  Rect.fromLTWH(cropRect.left, cropRect.top, nextW, nextH));
            },
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: nothingRed,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: const Icon(Icons.open_in_full_rounded,
                  size: 14, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }
}

class _CropMaskPainter extends CustomPainter {
  final Rect cropPx;
  _CropMaskPainter(this.cropPx);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addRect(cropPx)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(path, Paint()..color = Colors.black54);
  }

  @override
  bool shouldRepaint(covariant _CropMaskPainter oldDelegate) =>
      oldDelegate.cropPx != cropPx;
}
