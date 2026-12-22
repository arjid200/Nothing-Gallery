import 'dart:io';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:nothing_gallery/classes/classes.dart';
import 'package:nothing_gallery/components/components.dart';
import 'package:nothing_gallery/model/model.dart';
import 'package:nothing_gallery/style.dart';
import 'package:nothing_gallery/util/util.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:provider/provider.dart';

class StorageAnalyzerPage extends StatefulWidget {
  const StorageAnalyzerPage({super.key});

  @override
  State<StorageAnalyzerPage> createState() => _StorageAnalyzerPageState();
}

class _StorageAnalyzerPageState extends State<StorageAnalyzerPage> {
  bool _scanning = true;
  int _photoBytes = 0;
  int _videoBytes = 0;
  int _screenshotBytes = 0;
  int _trashBytes = 0;
  int _lockedBytes = 0;
  int _photoCount = 0;
  int _videoCount = 0;
  int _screenshotCount = 0;
  List<({AssetEntity asset, int bytes})> _largestFiles = [];

  @override
  void initState() {
    super.initState();
    _analyze();
  }

  Future<void> _analyze() async {
    setState(() => _scanning = true);
    final albumInfoList = Provider.of<AlbumInfoList>(context, listen: false);
    final recent = albumInfoList.recent;

    int pBytes = 0, vBytes = 0, sBytes = 0;
    int pCnt = 0, vCnt = 0, sCnt = 0;
    final List<({AssetEntity asset, int bytes})> sized = [];

    if (recent != null) {
      final total = recent.assetCount;
      int cursor = 0;
      while (cursor < total) {
        final batch = await loadAssetsRange(recent.pathEntity, cursor, 400);
        if (batch.isEmpty) break;
        cursor += batch.length;
        for (final a in batch) {
          final f = await a.file;
          if (f == null || !await f.exists()) continue;
          final len = await f.length();
          sized.add((asset: a, bytes: len));

          final lower = (a.title ?? '').toLowerCase();
          final rel = (a.relativePath ?? '').toLowerCase();
          if (a.type == AssetType.video) {
            vBytes += len;
            vCnt++;
          } else if (lower.contains('screenshot') ||
              rel.contains('screenshot')) {
            sBytes += len;
            sCnt++;
          } else {
            pBytes += len;
            pCnt++;
          }
        }
      }
    }

    sized.sort((a, b) => b.bytes.compareTo(a.bytes));
    final trashB = await TrashManager.getTotalTrashBytes();
    final lockedItems = await LockedManager.getLockedItems();
    int lockedB = 0;
    for (final li in lockedItems) {
      final f = File(li.localPath);
      if (await f.exists()) lockedB += await f.length();
    }

    if (mounted) {
      setState(() {
        _photoBytes = pBytes;
        _videoBytes = vBytes;
        _screenshotBytes = sBytes;
        _trashBytes = trashB;
        _lockedBytes = lockedB;
        _photoCount = pCnt;
        _videoCount = vCnt;
        _screenshotCount = sCnt;
        _largestFiles = sized.take(30).toList();
        _scanning = false;
      });
    }
  }

  String _fmt(int bytes) {
    if (bytes < 1024 * 1024) return "${(bytes / 1024).toStringAsFixed(0)} KB";
    if (bytes < 1024 * 1024 * 1024) {
      return "${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB";
    }
    return "${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB";
  }

  @override
  Widget build(BuildContext context) {
    final total =
        _photoBytes + _videoBytes + _screenshotBytes + _trashBytes + _lockedBytes;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text("STORAGE ANALYZER",
            style: mainTextStyle(TextStyleType.gridPageTitle)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _scanning ? null : _analyze,
          ),
        ],
      ),
      body: _scanning
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const MotionPulseRing(
                    child: Icon(Icons.pie_chart_outline_rounded,
                        size: 40, color: Colors.white),
                  ),
                  const SizedBox(height: 16),
                  Text("ANALYZING LIBRARY...",
                      style: mainTextStyle(TextStyleType.buttonText)
                          .copyWith(color: Colors.white70)),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  "TOTAL MEDIA: ${_fmt(total)}",
                  style: mainTextStyle(TextStyleType.pageTitle),
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    height: 18,
                    child: Row(
                      children: [
                        if (_photoBytes > 0)
                          Expanded(
                            flex: (_photoBytes / 1024).ceil(),
                            child: Container(color: Colors.white),
                          ),
                        if (_videoBytes > 0)
                          Expanded(
                            flex: (_videoBytes / 1024).ceil(),
                            child: Container(color: nothingRed),
                          ),
                        if (_screenshotBytes > 0)
                          Expanded(
                            flex: (_screenshotBytes / 1024).ceil(),
                            child: Container(color: Colors.amber),
                          ),
                        if (_trashBytes > 0)
                          Expanded(
                            flex: (_trashBytes / 1024).ceil(),
                            child: Container(color: Colors.grey),
                          ),
                        if (_lockedBytes > 0)
                          Expanded(
                            flex: (_lockedBytes / 1024).ceil(),
                            child: Container(color: Colors.blueAccent),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _legendRow("Photos ($_photoCount)", _fmt(_photoBytes),
                    Colors.white),
                _legendRow(
                    "Videos ($_videoCount)", _fmt(_videoBytes), nothingRed),
                _legendRow("Screenshots ($_screenshotCount)",
                    _fmt(_screenshotBytes), Colors.amber),
                _legendRow("Trash Bin", _fmt(_trashBytes), Colors.grey),
                _legendRow(
                    "Locked Vault", _fmt(_lockedBytes), Colors.blueAccent),
                const Divider(height: 32),
                Text("LARGEST FILES",
                    style: mainTextStyle(TextStyleType.gridPageTitle)),
                const SizedBox(height: 10),
                ...List.generate(_largestFiles.length, (i) {
                  final entry = _largestFiles[i];
                  return MotionStaggeredItem(
                    index: i,
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(vertical: 4),
                      leading: SizedBox(
                        width: 52,
                        height: 52,
                        child: ThumbnailWidget(
                            asset: entry.asset, radius: 8, isOriginal: false),
                      ),
                      title: Text(
                        entry.asset.title ?? "Media",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: mainTextStyle(TextStyleType.buttonText),
                      ),
                      subtitle: Text(
                        "${_fmt(entry.bytes)} • ${entry.asset.relativePath ?? ''}",
                        style: mainTextStyle(TextStyleType.albumTitle2)
                            .copyWith(color: Colors.white54),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline,
                            color: Colors.redAccent),
                        onPressed: () async {
                          final del = await confirmDelete([entry.asset], true);
                          if (del.isNotEmpty) {
                            Fluttertoast.showToast(msg: "Moved to Trash");
                            setState(() => _largestFiles.removeAt(i));
                          }
                        },
                      ),
                      onTap: () {
                        if (entry.asset.type == AssetType.video) {
                          openVideoPlayerPage(context, entry.asset);
                        } else {
                          openImagePage(context, 0, 1, [entry.asset]);
                        }
                      },
                    ),
                  );
                }),
              ],
            ),
    );
  }

  Widget _legendRow(String label, String size, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Text(label, style: mainTextStyle(TextStyleType.buttonText)),
          const Spacer(),
          Text(size,
              style: mainTextStyle(TextStyleType.buttonText)
                  .copyWith(color: Colors.white70)),
        ],
      ),
    );
  }
}
