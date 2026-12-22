import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl/intl.dart';
import 'package:nothing_gallery/classes/classes.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:nothing_gallery/style.dart';

void showExifDetailsSheet(BuildContext context, AssetEntity asset) async {
  File? file = await asset.file;
  int fileSize = 0;
  Map<String, String> exif = {};
  if (file != null && await file.exists()) {
    fileSize = await file.length();
    if (asset.type == AssetType.image) {
      exif = await NativeGallery.readExif(file.path);
    }
  }

  final double lat = asset.latitude ?? 0.0;
  final double lng = asset.longitude ?? 0.0;
  final bool hasGps = lat != 0.0 || lng != 0.0;
  String? placeName;
  if (hasGps) {
    placeName = await NativeGallery.reverseGeocode(lat, lng);
  }

  List<List<int>>? histogram;
  if (asset.type == AssetType.image && file != null && await file.exists()) {
    try {
      final bytes = await file.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 64);
      final frame = await codec.getNextFrame();
      final raw = await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (raw != null) {
        final rBins = List<int>.filled(32, 0);
        final gBins = List<int>.filled(32, 0);
        final bBins = List<int>.filled(32, 0);
        final data = raw.buffer.asUint8List();
        for (int i = 0; i + 3 < data.length; i += 4) {
          rBins[data[i] >> 3]++;
          gBins[data[i + 1] >> 3]++;
          bBins[data[i + 2] >> 3]++;
        }
        histogram = [rBins, gBins, bBins];
      }
    } catch (_) {}
  }

  String formatSize(int bytes) {
    if (bytes <= 0) return "0 B";
    if (bytes < 1024) return "$bytes B";
    if (bytes < 1024 * 1024) {
      return "${(bytes / 1024).toStringAsFixed(1)} KB";
    }
    if (bytes < 1024 * 1024 * 1024) {
      return "${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB";
    }
    return "${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB";
  }

  String megapixels =
      ((asset.width * asset.height) / 1000000).toStringAsFixed(1);
  String formattedDate =
      DateFormat('EEEE, MMM d, yyyy • h:mm a').format(asset.createDateTime);

  if (!context.mounted) return;

  final String cameraTitle = [
    if (exif['make'] != null) exif['make']!,
    if (exif['model'] != null) exif['model']!,
  ].join(' ').trim();

  final List<String> cameraSpecs = [
    if (exif['aperture'] != null) exif['aperture']!,
    if (exif['shutterSpeed'] != null) exif['shutterSpeed']!,
    if (exif['focalLength'] != null) exif['focalLength']!,
    if (exif['iso'] != null) exif['iso']!,
  ];

  showModalBottomSheet(
    context: context,
    backgroundColor: const Color.fromRGBO(20, 22, 24, 0.96),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    isScrollControlled: true,
    builder: (ctx) {
      return DraggableScrollableSheet(
        initialChildSize: 0.58,
        minChildSize: 0.35,
        maxChildSize: 0.88,
        expand: false,
        builder: (_, scrollController) {
          return ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  Text(
                    "DETAILS & EXIF",
                    style: mainTextStyle(TextStyleType.pageTitle),
                  ),
                  const Spacer(),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white10,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      asset.type == AssetType.video
                          ? "VIDEO"
                          : ((asset.title ?? '').toLowerCase().endsWith('.gif')
                              ? "GIF"
                              : ((asset.title ?? '')
                                      .toLowerCase()
                                      .endsWith('.dng')
                                  ? "RAW"
                                  : "PHOTO")),
                      style: mainTextStyle(TextStyleType.buttonText)
                          .copyWith(fontSize: 12, color: Colors.white70),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (histogram != null) ...[
                Container(
                  height: 76,
                  margin: const EdgeInsets.only(bottom: 18),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: CustomPaint(
                    size: const Size(double.infinity, 60),
                    painter: _HistogramPainter(histogram!),
                  ),
                ),
              ],
              _buildDetailRow(
                icon: Icons.calendar_today_rounded,
                title: "DATE & TIME",
                value: formattedDate,
              ),
              _buildDetailRow(
                icon: Icons.image_outlined,
                title: "RESOLUTION & SIZE",
                value:
                    "${asset.width} × ${asset.height} ($megapixels MP) • ${formatSize(fileSize)}",
              ),
              if (cameraTitle.isNotEmpty || cameraSpecs.isNotEmpty)
                _buildDetailRow(
                  icon: Icons.camera_alt_outlined,
                  title: "CAMERA & EXPOSURE",
                  value: [
                    if (cameraTitle.isNotEmpty) cameraTitle,
                    if (cameraSpecs.isNotEmpty) cameraSpecs.join(' • '),
                  ].join('\n'),
                ),
              if (exif['flash'] != null ||
                  exif['whiteBalance'] != null ||
                  exif['colorSpace'] != null)
                _buildDetailRow(
                  icon: Icons.tune_rounded,
                  title: "OPTICS & COLOR",
                  value: [
                    if (exif['flash'] != null) "Flash: ${exif['flash']}",
                    if (exif['whiteBalance'] != null)
                      "WB: ${exif['whiteBalance']}",
                    if (exif['colorSpace'] != null) exif['colorSpace']!,
                  ].join(' • '),
                ),
              if (asset.type == AssetType.video && asset.duration > 0)
                _buildDetailRow(
                  icon: Icons.timer_outlined,
                  title: "DURATION",
                  value:
                      "${(asset.duration ~/ 60).toString().padLeft(2, '0')}:${(asset.duration % 60).toString().padLeft(2, '0')}",
                ),
              _buildDetailRow(
                icon: Icons.insert_drive_file_outlined,
                title: "FILE NAME",
                value: asset.title ??
                    file?.path.split(Platform.pathSeparator).last ??
                    "Unknown",
                onTapCopy: asset.title,
              ),
              if (file != null)
                _buildDetailRow(
                  icon: Icons.folder_open_rounded,
                  title: "PATH (TAP TO COPY)",
                  value: file.path,
                  onTapCopy: file.path,
                ),
              if (hasGps) ...[
                const SizedBox(height: 4),
                _buildDetailRow(
                  icon: Icons.location_on_outlined,
                  title: "LOCATION",
                  value: [
                    if (placeName != null && placeName.isNotEmpty) placeName,
                    "${lat.toStringAsFixed(5)}°, ${lng.toStringAsFixed(5)}°",
                  ].join('\n'),
                  onTapCopy: "${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}",
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white24),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () async {
                      final Uri url = Uri.parse(
                          'https://www.google.com/maps/search/?api=1&query=$lat,$lng');
                      await launchUrl(url,
                          mode: LaunchMode.externalApplication);
                    },
                    icon: const Icon(Icons.map_outlined, size: 18),
                    label: Text(
                      "OPEN IN MAPS",
                      style: mainTextStyle(TextStyleType.buttonText),
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      );
    },
  );
}

Widget _buildDetailRow({
  required IconData icon,
  required String title,
  required String value,
  String? onTapCopy,
}) {
  return InkWell(
    borderRadius: BorderRadius.circular(10),
    onTap: onTapCopy == null
        ? null
        : () {
            Clipboard.setData(ClipboardData(text: onTapCopy));
            Fluttertoast.showToast(msg: "Copied to clipboard");
          },
    child: Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Colors.white54),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: mainTextStyle(TextStyleType.albumTitle3)
                      .copyWith(color: Colors.white38, letterSpacing: 0.8),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: mainTextStyle(TextStyleType.buttonText)
                      .copyWith(color: Colors.white, fontSize: 13.5),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _HistogramPainter extends CustomPainter {
  final List<List<int>> bins;
  _HistogramPainter(this.bins);

  @override
  void paint(Canvas canvas, Size size) {
    int maxVal = 1;
    for (final ch in bins) {
      for (final v in ch) {
        if (v > maxVal) maxVal = v;
      }
    }
    final colors = [
      Colors.redAccent.withOpacity(0.55),
      Colors.greenAccent.withOpacity(0.55),
      Colors.lightBlueAccent.withOpacity(0.55),
    ];
    final stepX = size.width / 31.0;

    for (int c = 0; c < 3; c++) {
      final path = Path()..moveTo(0, size.height);
      for (int i = 0; i < 32; i++) {
        final x = i * stepX;
        final y = size.height - (bins[c][i] / maxVal) * size.height;
        path.lineTo(x, y);
      }
      path.lineTo(size.width, size.height);
      path.close();
      canvas.drawPath(path, Paint()..color = colors[c]);
    }
  }

  @override
  bool shouldRepaint(covariant _HistogramPainter oldDelegate) => false;
}
