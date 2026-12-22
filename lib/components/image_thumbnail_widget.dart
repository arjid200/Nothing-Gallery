import 'package:flutter/material.dart';
import 'package:nothing_gallery/components/motion_kit.dart';
import 'package:photo_manager/photo_manager.dart';

class ThumbnailWidget extends StatelessWidget {
  const ThumbnailWidget(
      {super.key,
      required this.asset,
      required this.radius,
      required this.isOriginal});

  final double radius;
  final AssetEntity asset;
  final bool isOriginal;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
        aspectRatio: 1,
        child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: AssetEntityImage(
              asset,
              isOriginal: isOriginal,
              thumbnailSize: isOriginal ? null : const ThumbnailSize.square(280),
              thumbnailFormat: ThumbnailFormat.jpeg,
              fit: BoxFit.cover,
              frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                if (wasSynchronouslyLoaded) return child;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    if (frame == null) MotionShimmer(borderRadius: radius),
                    AnimatedOpacity(
                      opacity: frame == null ? 0.0 : 1.0,
                      duration: const Duration(milliseconds: 220),
                      curve: MotionCurves.easeOutExpo,
                      child: child,
                    ),
                  ],
                );
              },
            )));
  }
}
