import 'dart:io';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:nothing_gallery/classes/classes.dart';
import 'package:nothing_gallery/constants/constants.dart';
import 'package:nothing_gallery/main.dart';
import 'package:nothing_gallery/style.dart';
import 'package:photo_manager/photo_manager.dart';

Future<void> batchCompressPhotos(
    BuildContext context, List<AssetEntity> selected) async {
  final images = selected.where((a) => a.type == AssetType.image).toList();
  if (images.isEmpty) {
    Fluttertoast.showToast(msg: "Select at least 1 photo to compress");
    return;
  }

  Fluttertoast.showToast(msg: "Compressing ${images.length} photo(s)...");
  int savedBytes = 0;
  int count = 0;

  final dir = Directory('/storage/emulated/0/DCIM/Compressed');
  if (!await dir.exists()) await dir.create(recursive: true);

  for (final entity in images) {
    final origFile = await entity.originFile;
    if (origFile == null || !await origFile.exists()) continue;
    final origLen = await origFile.length();

    final compressed = await entity.thumbnailDataWithSize(
      const ThumbnailSize(1920, 1920),
      format: ThumbnailFormat.jpeg,
      quality: 80,
    );
    if (compressed == null) continue;

    final base = (entity.title ?? 'img_${entity.id}')
        .replaceAll(RegExp(r'\.[^.]+$'), '');
    final outPath =
        '${dir.path}/${base}_cmp_${DateTime.now().millisecondsSinceEpoch}.jpg';
    await File(outPath).writeAsBytes(compressed);
    await NativeGallery.scanFile(outPath);

    if (origLen > compressed.length) {
      savedBytes += origLen - compressed.length;
    }
    count++;
  }

  if (count > 0) {
    eventController.sink.add(Event(EventType.assetMoved, []));
    final mb = (savedBytes / (1024 * 1024)).toStringAsFixed(1);
    Fluttertoast.showToast(
      msg: "Compressed $count photo(s) to DCIM/Compressed (~$mb MB smaller)",
      toastLength: Toast.LENGTH_LONG,
    );
  }
}

Future<void> batchRenameAssets(
    BuildContext context, List<AssetEntity> selected) async {
  if (selected.isEmpty) return;
  final ctrl = TextEditingController(text: 'Photo');
  final prefix = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: const Color.fromRGBO(24, 28, 30, 1),
      title: Text("BATCH RENAME",
          style: mainTextStyle(TextStyleType.alertTitle)),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        style: const TextStyle(color: Colors.white),
        decoration: const InputDecoration(
          hintText: "Base name (e.g. Vacation)",
          hintStyle: TextStyle(color: Colors.white38),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text("CANCEL", style: mainTextStyle(TextStyleType.buttonText)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
          child: Text("RENAME ALL",
              style: mainTextStyle(TextStyleType.buttonText)
                  .copyWith(color: nothingRed)),
        ),
      ],
    ),
  );

  if (prefix == null || prefix.isEmpty) return;
  int renamed = 0;
  for (int i = 0; i < selected.length; i++) {
    final f = await selected[i].originFile;
    if (f == null || !await f.exists()) continue;
    final ext = f.path.contains('.')
        ? f.path.substring(f.path.lastIndexOf('.'))
        : '.jpg';
    final numStr = (i + 1).toString().padLeft(3, '0');
    final res = await NativeGallery.renameFile(f.path, '${prefix}_$numStr$ext');
    if (res != null) renamed++;
  }

  if (renamed > 0) {
    eventController.sink.add(Event(EventType.assetMoved, []));
    Fluttertoast.showToast(msg: "Renamed $renamed item(s)");
  }
}
