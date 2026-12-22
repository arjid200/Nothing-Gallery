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

Future<void> createCollageFromAssets(
    BuildContext context, List<AssetEntity> selected) async {
  final images =
      selected.where((a) => a.type == AssetType.image).take(9).toList();
  if (images.length < 2) {
    Fluttertoast.showToast(msg: "Select at least 2 photos for a collage");
    return;
  }

  Fluttertoast.showToast(msg: "Building collage...");

  try {
    final List<ui.Image> decoded = [];
    for (final entity in images) {
      final File? file = await entity.originFile;
      if (file == null || !await file.exists()) continue;
      final bytes = await file.readAsBytes();
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 1080,
      );
      final frame = await codec.getNextFrame();
      decoded.add(frame.image);
    }

    if (decoded.length < 2) {
      Fluttertoast.showToast(msg: "Could not decode enough photos");
      return;
    }

    const int canvasSize = 1800;
    const double gap = 16.0;
    final int count = decoded.length;
    final int cols = count <= 2 ? 2 : (count <= 4 ? 2 : 3);
    final int rows = ((count - 1) ~/ cols) + 1;

    final double cellW = (canvasSize - gap * (cols + 1)) / cols;
    final double cellH = (canvasSize - gap * (rows + 1)) / rows;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, canvasSize.toDouble(), canvasSize.toDouble()),
      Paint()..color = Colors.black,
    );

    for (int i = 0; i < count; i++) {
      final int r = i ~/ cols;
      final int c = i % cols;
      final double left = gap + c * (cellW + gap);
      final double top = gap + r * (cellH + gap);
      final Rect dst = Rect.fromLTWH(left, top, cellW, cellH);

      final img = decoded[i];
      final double srcAspect = img.width / img.height;
      final double dstAspect = cellW / cellH;
      Rect src;
      if (srcAspect > dstAspect) {
        final double newW = img.height * dstAspect;
        src = Rect.fromLTWH(
            (img.width - newW) / 2, 0, newW, img.height.toDouble());
      } else {
        final double newH = img.width / dstAspect;
        src = Rect.fromLTWH(
            0, (img.height - newH) / 2, img.width.toDouble(), newH);
      }

      canvas.save();
      canvas.clipRRect(
          RRect.fromRectAndRadius(dst, const Radius.circular(18)));
      canvas.drawImageRect(img, src, dst, Paint()..filterQuality = FilterQuality.high);
      canvas.restore();
    }

    final pic = recorder.endRecording();
    final outImg = await pic.toImage(canvasSize, canvasSize);
    final ByteData? byteData =
        await outImg.toByteData(format: ui.ImageByteFormat.png);

    if (byteData != null) {
      final dir = Directory('/storage/emulated/0/DCIM/Collages');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final outPath =
          '${dir.path}/Collage_${DateTime.now().millisecondsSinceEpoch}.png';
      final outFile = File(outPath);
      await outFile.writeAsBytes(byteData.buffer.asUint8List());
      await NativeGallery.scanFile(outPath);

      eventController.sink.add(Event(EventType.assetMoved, []));
      Fluttertoast.showToast(
        msg: "Collage saved to DCIM/Collages",
        backgroundColor: nothingRed,
        textColor: Colors.white,
      );
    }
  } catch (e) {
    Fluttertoast.showToast(msg: "Collage failed: $e");
  }
}
