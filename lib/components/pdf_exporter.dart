import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:nothing_gallery/style.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:share_plus/share_plus.dart';

/// Pure-Dart multi-page PDF generator embedding JPEG images directly into PDF XObjects.
Future<void> exportAssetsToPdf(
    BuildContext context, List<AssetEntity> selected) async {
  final images = selected.where((a) => a.type == AssetType.image).toList();
  if (images.isEmpty) {
    Fluttertoast.showToast(msg: "Select at least 1 photo to export as PDF");
    return;
  }

  Fluttertoast.showToast(msg: "Generating PDF (${images.length} page(s))...");

  try {
    final List<({Uint8List jpeg, int w, int h})> pages = [];
    for (final entity in images) {
      final File? file = await entity.originFile;
      if (file == null || !await file.exists()) continue;
      final bytes = await file.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 1240);
      final frame = await codec.getNextFrame();
      final img = frame.image;
      final w = img.width;
      final h = img.height;

      // Re-encode via raw RGBA? No—if already JPEG, embed directly; if PNG/WEBP, convert to BMP/JPEG?
      // JPEG bytes (FF D8 ... FF D9) can be embedded directly with /DCTDecode!
      if (bytes.length > 2 && bytes[0] == 0xFF && bytes[1] == 0xD8) {
        pages.add((jpeg: bytes, w: w, h: h));
      } else {
        // Fallback: use Flutter's thumbnailDataWithSize in JPEG format!
        final jpg = await entity.thumbnailDataWithSize(
          const ThumbnailSize(1240, 1754),
          format: ThumbnailFormat.jpeg,
          quality: 90,
        );
        if (jpg != null) {
          pages.add((jpeg: jpg, w: w, h: h));
        }
      }
    }

    if (pages.isEmpty) {
      Fluttertoast.showToast(msg: "No valid images to export");
      return;
    }

    final BytesBuilder pdf = BytesBuilder();
    final List<int> offsets = [0]; // object 0 unused

    void writeStr(String s) => pdf.add(latin1.encode(s));
    int startObj(int id) {
      offsets.add(pdf.length);
      writeStr('$id 0 obj\n');
      return id;
    }

    writeStr('%PDF-1.4\n%\xE2\xE3\xCF\xD3\n');

    // Obj 1: Catalog
    startObj(1);
    writeStr('<< /Type /Catalog /Pages 2 0 R >>\nendobj\n');

    // Obj 2: Pages (placeholder, we know page IDs)
    // Each page uses 3 objects: Page (3 + i*3), Contents (4 + i*3), Image (5 + i*3)
    final pageIds = List.generate(pages.length, (i) => '${3 + i * 3} 0 R').join(' ');
    startObj(2);
    writeStr('<< /Type /Pages /Kids [$pageIds] /Count ${pages.length} >>\nendobj\n');

    for (int i = 0; i < pages.length; i++) {
      final p = pages[i];
      final int pageObj = 3 + i * 3;
      final int contentObj = 4 + i * 3;
      final int imgObj = 5 + i * 3;

      // Fit image onto A4 (595 x 842 pt)
      const double a4W = 595.0;
      const double a4H = 842.0;
      final double scale = (a4W / p.w) < (a4H / p.h) ? (a4W / p.w) : (a4H / p.h);
      final double drawW = p.w * scale;
      final double drawH = p.h * scale;
      final double dx = (a4W - drawW) / 2.0;
      final double dy = (a4H - drawH) / 2.0;

      // Page object
      startObj(pageObj);
      writeStr(
          '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /XObject << /Im$i $imgObj 0 R >> >> /Contents $contentObj 0 R >>\nendobj\n');

      // Content stream
      final stream =
          'q\n${drawW.toStringAsFixed(2)} 0 0 ${drawH.toStringAsFixed(2)} ${dx.toStringAsFixed(2)} ${dy.toStringAsFixed(2)} cm\n/Im$i Do\nQ\n';
      startObj(contentObj);
      writeStr('<< /Length ${stream.length} >>\nstream\n$stream\nendstream\nendobj\n');

      // Image XObject
      startObj(imgObj);
      writeStr(
          '<< /Type /XObject /Subtype /Image /Width ${p.w} /Height ${p.h} /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length ${p.jpeg.length} >>\nstream\n');
      pdf.add(p.jpeg);
      writeStr('\nendstream\nendobj\n');
    }

    final int xrefOffset = pdf.length;
    final int totalObjs = offsets.length;
    writeStr('xref\n0 $totalObjs\n');
    writeStr('0000000000 65535 f \n');
    for (int i = 1; i < totalObjs; i++) {
      writeStr('${offsets[i].toString().padLeft(10, '0')} 00000 n \n');
    }
    writeStr(
        'trailer\n<< /Size $totalObjs /Root 1 0 R >>\nstartxref\n$xrefOffset\n%%EOF\n');

    final outDir = Directory('/storage/emulated/0/Download');
    if (!await outDir.exists()) await outDir.create(recursive: true);
    final outPath =
        '${outDir.path}/NothingGallery_${DateTime.now().millisecondsSinceEpoch}.pdf';
    final outFile = File(outPath);
    await outFile.writeAsBytes(pdf.toBytes());

    Fluttertoast.showToast(
      msg: "Saved PDF to Download/",
      backgroundColor: nothingRed,
      textColor: Colors.white,
    );
    await Share.shareXFiles([XFile(outPath)]);
  } catch (e) {
    Fluttertoast.showToast(msg: "PDF export failed: $e");
  }
}
