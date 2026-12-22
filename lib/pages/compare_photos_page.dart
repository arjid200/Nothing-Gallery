import 'dart:io';
import 'package:flutter/material.dart';
import 'package:nothing_gallery/style.dart';
import 'package:photo_manager/photo_manager.dart';

class ComparePhotosPage extends StatefulWidget {
  final AssetEntity first;
  final AssetEntity second;

  const ComparePhotosPage({
    super.key,
    required this.first,
    required this.second,
  });

  @override
  State<ComparePhotosPage> createState() => _ComparePhotosPageState();
}

class _ComparePhotosPageState extends State<ComparePhotosPage> {
  bool _splitMode = true;
  double _splitRatio = 0.5;
  final TransformationController _syncTransform = TransformationController();
  File? _fileA;
  File? _fileB;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final a = await widget.first.originFile;
    final b = await widget.second.originFile;
    if (mounted) {
      setState(() {
        _fileA = a;
        _fileB = b;
      });
    }
  }

  @override
  void dispose() {
    _syncTransform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text("COMPARE PHOTOS",
            style: mainTextStyle(TextStyleType.gridPageTitle)),
        actions: [
          TextButton.icon(
            onPressed: () => setState(() => _splitMode = !_splitMode),
            icon: Icon(
              _splitMode ? Icons.view_column_rounded : Icons.compare_rounded,
              color: nothingRed,
              size: 20,
            ),
            label: Text(
              _splitMode ? "SIDE BY SIDE" : "SPLIT SLIDER",
              style: mainTextStyle(TextStyleType.buttonText)
                  .copyWith(color: Colors.white, fontSize: 12),
            ),
          ),
        ],
      ),
      body: (_fileA == null || _fileB == null)
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : _splitMode
              ? LayoutBuilder(
                  builder: (context, constraints) {
                    final w = constraints.maxWidth;
                    return GestureDetector(
                      onHorizontalDragUpdate: (d) {
                        setState(() {
                          _splitRatio = (d.localPosition.dx / w).clamp(0.05, 0.95);
                        });
                      },
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.file(_fileB!, fit: BoxFit.contain),
                          ClipRect(
                            clipper: _WidthClipper(_splitRatio * w),
                            child: Image.file(_fileA!, fit: BoxFit.contain),
                          ),
                          Positioned(
                            left: _splitRatio * w - 1.5,
                            top: 0,
                            bottom: 0,
                            child: Container(width: 3, color: nothingRed),
                          ),
                          Positioned(
                            left: _splitRatio * w - 18,
                            top: constraints.maxHeight / 2 - 18,
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: nothingRed,
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: Colors.white, width: 2),
                              ),
                              child: const Icon(Icons.compare_arrows_rounded,
                                  size: 20, color: Colors.white),
                            ),
                          ),
                          Positioned(
                            left: 12,
                            bottom: 20,
                            child: _tag("PHOTO 1"),
                          ),
                          Positioned(
                            right: 12,
                            bottom: 20,
                            child: _tag("PHOTO 2"),
                          ),
                        ],
                      ),
                    );
                  },
                )
              : Column(
                  children: [
                    Expanded(
                      child: InteractiveViewer(
                        transformationController: _syncTransform,
                        maxScale: 5.0,
                        child: Image.file(_fileA!, fit: BoxFit.contain),
                      ),
                    ),
                    Container(height: 2, color: nothingRed),
                    Expanded(
                      child: InteractiveViewer(
                        transformationController: _syncTransform,
                        maxScale: 5.0,
                        child: Image.file(_fileB!, fit: BoxFit.contain),
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _tag(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(label,
          style: const TextStyle(color: Colors.white, fontSize: 11)),
    );
  }
}

class _WidthClipper extends CustomClipper<Rect> {
  final double width;
  _WidthClipper(this.width);

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, width, size.height);

  @override
  bool shouldReclip(covariant _WidthClipper oldClipper) =>
      oldClipper.width != width;
}
