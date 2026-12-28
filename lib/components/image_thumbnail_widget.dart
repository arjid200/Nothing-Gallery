import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

class ThumbnailWidget extends StatelessWidget {
  const ThumbnailWidget(
      {super.key,
      required this.asset,
      required this.radius,
      required this.isOriginal,
      this.thumbSize = 220});

  final double radius;
  final AssetEntity asset;
  final bool isOriginal;
  final int thumbSize;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
        aspectRatio: 1,
        child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: AssetEntityImage(
              asset,
              isOriginal: false,
              thumbnailSize: ThumbnailSize.square(thumbSize),
              thumbnailFormat: ThumbnailFormat.jpeg,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                if (wasSynchronouslyLoaded || frame != null) return child;
                return const ColoredBox(color: Color(0xFF16181A));
              },
            )));
  }
}
