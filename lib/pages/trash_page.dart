import 'dart:io';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:nothing_gallery/classes/classes.dart';
import 'package:nothing_gallery/components/components.dart';
import 'package:nothing_gallery/constants/constants.dart';
import 'package:nothing_gallery/main.dart';
import 'package:nothing_gallery/pages/local_media_viewer.dart';
import 'package:nothing_gallery/style.dart';

class TrashPage extends StatefulWidget {
  const TrashPage({super.key});

  @override
  State<TrashPage> createState() => _TrashPageState();
}

class _TrashPageState extends State<TrashPage> {
  List<TrashedItem> trashedItems = [];
  Set<String> selectedIds = {};
  bool isSelectionMode = false;
  bool isLoading = true;
  int totalBytes = 0;
  int retentionDays = 30;

  @override
  void initState() {
    super.initState();
    try {
      retentionDays = sharedPref.get(SharedPrefKeys.trashRetentionDays) as int;
    } catch (_) {}
    loadTrash();
  }

  Future<void> loadTrash() async {
    setState(() => isLoading = true);
    final items = await TrashManager.getTrashedItems();
    final bytes = await TrashManager.getTotalTrashBytes();
    if (mounted) {
      setState(() {
        trashedItems = items;
        totalBytes = bytes;
        selectedIds.clear();
        isSelectionMode = false;
        isLoading = false;
      });
    }
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return "0 B";
    if (bytes < 1024 * 1024) {
      return "${(bytes / 1024).toStringAsFixed(0)} KB";
    }
    return "${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB";
  }

  void toggleSelection(String id) {
    setState(() {
      if (selectedIds.contains(id)) {
        selectedIds.remove(id);
        if (selectedIds.isEmpty) {
          isSelectionMode = false;
        }
      } else {
        selectedIds.add(id);
        isSelectionMode = true;
      }
    });
  }

  Future<void> restoreSelected() async {
    final targets =
        trashedItems.where((i) => selectedIds.contains(i.id)).toList();
    if (targets.isEmpty) return;

    final success = await TrashManager.restoreMultipleItems(targets);
    if (success) {
      Fluttertoast.showToast(
        msg: "Restored ${targets.length} item(s)",
        toastLength: Toast.LENGTH_SHORT,
      );
      eventController.sink.add(Event(EventType.assetMoved, []));
    }
    await loadTrash();
  }

  Future<void> deleteSelectedPermanently() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color.fromRGBO(24, 28, 30, 1),
        title: Text(
          "DELETE PERMANENTLY",
          style: mainTextStyle(TextStyleType.alertTitle),
        ),
        content: Text(
          "Permanently delete ${selectedIds.length} item(s)? This action cannot be undone.",
          style: mainTextStyle(TextStyleType.settingsPageDescription),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text("CANCEL", style: mainTextStyle(TextStyleType.buttonText)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              "DELETE",
              style: TextStyle(
                color: Colors.redAccent,
                fontFamily: mainTextStyle(TextStyleType.buttonText).fontFamily,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final targets =
          trashedItems.where((i) => selectedIds.contains(i.id)).toList();
      final success = await TrashManager.permanentlyDeleteMultiple(targets);
      if (success) {
        Fluttertoast.showToast(
          msg: "Deleted permanently",
          toastLength: Toast.LENGTH_SHORT,
        );
      }
      await loadTrash();
    }
  }

  Future<void> confirmEmptyTrash() async {
    if (trashedItems.isEmpty) {
      Fluttertoast.showToast(msg: "Trash is already empty");
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color.fromRGBO(24, 28, 30, 1),
        title: Text(
          "EMPTY TRASH",
          style: mainTextStyle(TextStyleType.alertTitle),
        ),
        content: Text(
          "Empty all items from Trash? This cannot be undone.",
          style: mainTextStyle(TextStyleType.settingsPageDescription),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text("CANCEL", style: mainTextStyle(TextStyleType.buttonText)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              "EMPTY ALL",
              style: TextStyle(
                color: Colors.redAccent,
                fontFamily: mainTextStyle(TextStyleType.buttonText).fontFamily,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await TrashManager.emptyTrash();
      Fluttertoast.showToast(msg: "Trash emptied");
      await loadTrash();
    }
  }

  void openPreview(int index) {
    final viewerItems = trashedItems
        .map((e) => LocalMediaItem(
              id: e.id,
              filename: e.filename,
              localPath: e.localPath,
              isVideo: e.isVideo,
            ))
        .toList();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => LocalMediaViewerPage(
          items: viewerItems,
          initialIndex: index,
          primaryActionLabel: "RESTORE",
          primaryActionIcon: Icons.restore,
          onPrimaryAction: (local) async {
            final match = trashedItems.firstWhere((t) => t.id == local.id);
            final success = await TrashManager.restoreMultipleItems([match]);
            if (success) {
              Fluttertoast.showToast(msg: "Restored");
              eventController.sink.add(Event(EventType.assetMoved, []));
              loadTrash();
            }
          },
          onDeleteAction: (local) async {
            final match = trashedItems.firstWhere((t) => t.id == local.id);
            final success =
                await TrashManager.permanentlyDeleteMultiple([match]);
            if (success) {
              Fluttertoast.showToast(msg: "Deleted permanently");
            }
            loadTrash();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isSelectionMode ? "${selectedIds.length} SELECTED" : "TRASH",
              style: mainTextStyle(TextStyleType.pageTitle),
            ),
            if (!isSelectionMode)
              Text(
                "Kept $retentionDays days • ${_formatBytes(totalBytes)}",
                style: mainTextStyle(TextStyleType.albumTitle3)
                    .copyWith(color: Colors.white54),
              ),
          ],
        ),
        actions: [
          if (isSelectionMode)
            IconButton(
              icon: const Icon(Icons.select_all),
              onPressed: () {
                setState(() {
                  if (selectedIds.length == trashedItems.length) {
                    selectedIds.clear();
                    isSelectionMode = false;
                  } else {
                    selectedIds = trashedItems.map((e) => e.id).toSet();
                  }
                });
              },
            )
          else
            PopupMenuButton<String>(
              color: const Color.fromRGBO(30, 30, 30, 1),
              onSelected: (val) {
                if (val == 'empty') confirmEmptyTrash();
              },
              itemBuilder: (ctx) => [
                PopupMenuItem(
                  value: 'empty',
                  child: Text(
                    "Empty Trash",
                    style: mainTextStyle(TextStyleType.popUpMenu),
                  ),
                ),
              ],
            ),
        ],
      ),
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Colors.white))
          : trashedItems.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const MotionPulseRing(
                        child: Icon(Icons.delete_outline,
                            size: 48, color: Colors.white54),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        "TRASH IS EMPTY",
                        style: mainTextStyle(TextStyleType.gridPageTitle)
                            .copyWith(color: Colors.white38),
                      ),
                    ],
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(4),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 4,
                    mainAxisSpacing: 4,
                  ),
                  itemCount: trashedItems.length,
                  itemBuilder: (ctx, index) {
                    final item = trashedItems[index];
                    final isSelected = selectedIds.contains(item.id);
                    final daysLeft = (retentionDays -
                            DateTime.now().difference(item.deletedAt).inDays)
                        .clamp(0, retentionDays);

                    return GestureDetector(
                      onLongPress: () => toggleSelection(item.id),
                      onTap: () {
                        if (isSelectionMode) {
                          toggleSelection(item.id);
                        } else {
                          openPreview(index);
                        }
                      },
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: Image.file(
                              File(item.localPath),
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                color: Colors.grey[900],
                                child: Icon(
                                  item.isVideo
                                      ? Icons.videocam_outlined
                                      : Icons.broken_image,
                                  color: Colors.white38,
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 4,
                            left: 4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                "${daysLeft}d",
                                style: const TextStyle(
                                    fontSize: 10,
                                    color: Colors.white70,
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                          if (item.isVideo)
                            const Positioned(
                              bottom: 4,
                              right: 4,
                              child: Icon(
                                Icons.play_circle_fill,
                                color: Colors.white70,
                                size: 20,
                              ),
                            ),
                          if (isSelected)
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.4),
                                border: Border.all(
                                    color: Colors.white, width: 2),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Center(
                                child: Icon(Icons.check_circle,
                                    color: Colors.white, size: 28),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
      bottomNavigationBar: isSelectionMode
          ? Container(
              color: const Color.fromRGBO(24, 28, 30, 1),
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: SafeArea(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    TextButton.icon(
                      onPressed: restoreSelected,
                      icon: const Icon(Icons.restore, color: Colors.white),
                      label: Text(
                        "RESTORE (${selectedIds.length})",
                        style: mainTextStyle(TextStyleType.buttonText),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: deleteSelectedPermanently,
                      icon: const Icon(Icons.delete_forever,
                          color: Colors.redAccent),
                      label: Text(
                        "DELETE FOREVER",
                        style: TextStyle(
                          color: Colors.redAccent,
                          fontFamily:
                              mainTextStyle(TextStyleType.buttonText).fontFamily,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : null,
    );
  }
}
