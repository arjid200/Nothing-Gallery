import 'dart:io';

import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:nothing_gallery/classes/classes.dart';
import 'package:nothing_gallery/components/components.dart';
import 'package:nothing_gallery/constants/constants.dart';
import 'package:nothing_gallery/main.dart';
import 'package:nothing_gallery/model/model.dart';
import 'package:nothing_gallery/pages/pages.dart';
import 'package:nothing_gallery/style.dart';
import 'package:nothing_gallery/util/util.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:provider/provider.dart';

class SingleItemBottomMenu extends StatelessWidget {
  const SingleItemBottomMenu(
      {super.key,
      required this.asset,
      required this.popOnDelete,
      required this.parentContext,
      required this.favoritesPage});

  final AssetEntity asset;
  final bool popOnDelete;
  final BuildContext parentContext;
  final bool favoritesPage;

  Future<void> _showWallpaperDialog(BuildContext context) async {
    final file = await asset.originFile;
    if (file == null || !context.mounted) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color.fromRGBO(20, 22, 24, 1),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Text("SET AS WALLPAPER",
                style: mainTextStyle(TextStyleType.moveToTitle)),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.home_outlined, color: Colors.white),
              title: Text("Home Screen",
                  style: mainTextStyle(TextStyleType.buttonText)),
              onTap: () async {
                Navigator.pop(ctx);
                final ok =
                    await NativeGallery.setWallpaper(file.path, target: 0);
                Fluttertoast.showToast(
                    msg: ok ? "Home wallpaper updated" : "Failed");
              },
            ),
            ListTile(
              leading: const Icon(Icons.lock_outline, color: Colors.white),
              title: Text("Lock Screen",
                  style: mainTextStyle(TextStyleType.buttonText)),
              onTap: () async {
                Navigator.pop(ctx);
                final ok =
                    await NativeGallery.setWallpaper(file.path, target: 1);
                Fluttertoast.showToast(
                    msg: ok ? "Lock wallpaper updated" : "Failed");
              },
            ),
            ListTile(
              leading:
                  const Icon(Icons.smartphone_rounded, color: Colors.white),
              title: Text("Home & Lock Screen",
                  style: mainTextStyle(TextStyleType.buttonText)),
              onTap: () async {
                Navigator.pop(ctx);
                final ok =
                    await NativeGallery.setWallpaper(file.path, target: 2);
                Fluttertoast.showToast(
                    msg: ok ? "Wallpaper updated" : "Failed");
              },
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Future<void> _renameDialog(BuildContext context) async {
    final file = await asset.originFile;
    if (file == null || !context.mounted) return;
    final oldName = file.path.split(Platform.pathSeparator).last;
    final ctrl = TextEditingController(text: oldName);

    final String? newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color.fromRGBO(24, 28, 30, 1),
        title:
            Text("RENAME FILE", style: mainTextStyle(TextStyleType.alertTitle)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child:
                Text("CANCEL", style: mainTextStyle(TextStyleType.buttonText)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: Text("RENAME",
                style: mainTextStyle(TextStyleType.buttonText)
                    .copyWith(color: nothingRed)),
          ),
        ],
      ),
    );

    if (newName != null && newName.isNotEmpty && newName != oldName) {
      final res = await NativeGallery.renameFile(file.path, newName);
      if (res != null) {
        eventController.sink.add(Event(EventType.assetMoved, []));
        Fluttertoast.showToast(msg: "Renamed to $newName");
      } else {
        Fluttertoast.showToast(msg: "Rename failed");
      }
    }
  }

  void _pickAlbumForMoveCopy(BuildContext context, bool copyFiles) {
    final albumInfoList = Provider.of<AlbumInfoList>(context, listen: false);
    final albumList = [...albumInfoList.albums];

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.black,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 16),
            Text(copyFiles ? 'COPY TO ALBUM' : 'MOVE TO ALBUM',
                style: mainTextStyle(TextStyleType.moveToTitle)),
            const SizedBox(height: 12),
            SizedBox(
              height: 300,
              child: ListView.builder(
                itemCount: albumList.length,
                itemBuilder: (_, idx) {
                  final album = albumList[idx];
                  return LeftWidgetButton(
                    text:
                        "${album.pathEntity.name.toUpperCase()} (${album.assetCount})",
                    widget: ThumbnailWidget(
                      asset: album.thumbnailAsset,
                      radius: 8,
                      isOriginal: false,
                    ),
                    onTapHandler: () async {
                      final destFile = await album.thumbnailAsset.file;
                      if (destFile == null) return;
                      if (ctx.mounted) Navigator.pop(ctx);
                      final destDir = destFile.path.substring(
                          0, destFile.path.lastIndexOf('/') + 1);
                      final moved =
                          await moveCopyFiles([asset], copyFiles, destDir);
                      if (moved.isNotEmpty) {
                        eventController.sink.add(Event(
                            EventType.assetMoved,
                            copyFiles ? <String>[] : moved));
                        Fluttertoast.showToast(
                            msg: copyFiles ? "Copied to album" : "Moved to album");
                      }
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool useTrashbin = sharedPref.get(SharedPrefKeys.useTrashBin);

    return Consumer<AppStatus>(builder: (context, appStatus, child) {
      return SizedBox(
        height: 44,
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          IconButton(
              tooltip: "Favorite",
              onPressed: () {
                if (appStatus.isFavorite(asset.id)) {
                  appStatus.removeFavorite([asset.id]);
                } else {
                  appStatus.addFavorite([asset.id]);
                  final overlay = Overlay.of(context);
                  late OverlayEntry entry;
                  entry = OverlayEntry(
                    builder: (_) => Center(
                      child: MotionHeartBurst(
                        color: nothingRed,
                        onComplete: () => entry.remove(),
                      ),
                    ),
                  );
                  overlay.insert(entry);
                }
              },
              icon: appStatus.isFavorite(asset.id)
                  ? const Icon(Icons.favorite, color: Colors.red)
                  : const Icon(Icons.favorite_border)),
          if (asset.type == AssetType.image)
            IconButton(
                tooltip: "Edit Photo",
                onPressed: () {
                  Navigator.push(
                    parentContext,
                    MaterialPageRoute(
                      builder: (_) => PhotoEditorPage(asset: asset),
                    ),
                  );
                },
                icon: const Icon(Icons.tune_rounded)),
          IconButton(
              tooltip: "Share",
              onPressed: () {
                shareFiles([asset]);
              },
              icon: const Icon(Icons.share)),
          IconButton(
              tooltip: "Details & EXIF",
              onPressed: () {
                showExifDetailsSheet(parentContext, asset);
              },
              icon: const Icon(Icons.info_outline_rounded)),
          IconButton(
              tooltip: "Delete",
              onPressed: () async {
                confirmDelete([asset], useTrashbin).then((deletedList) {
                  appStatus.removeFavorite(deletedList);
                  if (deletedList.isNotEmpty && popOnDelete) {
                    Navigator.pop(parentContext);
                  }
                });
              },
              icon: const Icon(Icons.delete_outline_rounded)),
          PopupMenuButton<String>(
            color: const Color.fromRGBO(30, 30, 30, 1),
            icon: const Icon(Icons.more_vert),
            onSelected: (val) async {
              if (val == 'details') {
                showExifDetailsSheet(parentContext, asset);
              } else if (val == 'share_clean') {
                shareFiles([asset], stripExif: true);
              } else if (val == 'move') {
                _pickAlbumForMoveCopy(parentContext, false);
              } else if (val == 'copy') {
                _pickAlbumForMoveCopy(parentContext, true);
              } else if (val == 'lock') {
                final ok = await LockedManager.moveToLocked(asset);
                if (ok) {
                  eventController.sink
                      .add(Event(EventType.assetDeleted, [asset.id]));
                  Fluttertoast.showToast(msg: "Moved to Locked Folder");
                }
              } else if (val == 'wallpaper') {
                _showWallpaperDialog(parentContext);
              } else if (val == 'open_with') {
                final f = await asset.originFile;
                if (f != null) {
                  await NativeGallery.openWithExternal(
                    f.path,
                    mimeType:
                        asset.type == AssetType.video ? 'video/*' : 'image/*',
                    isEdit: asset.type == AssetType.image,
                  );
                }
              } else if (val == 'rename') {
                _renameDialog(parentContext);
              }
            },
            itemBuilder: (ctx) => [
              const PopupMenuItem(
                value: 'move',
                child: Row(
                  children: [
                    Icon(Icons.drive_file_move_outline,
                        color: Colors.white70, size: 18),
                    SizedBox(width: 10),
                    Text("Move to Album", style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'copy',
                child: Row(
                  children: [
                    Icon(Icons.copy_rounded, color: Colors.white70, size: 18),
                    SizedBox(width: 10),
                    Text("Copy to Album", style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'lock',
                child: Row(
                  children: [
                    Icon(Icons.lock_outline_rounded,
                        color: Colors.white70, size: 18),
                    SizedBox(width: 10),
                    Text("Lock (Hide)", style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
              if (asset.type == AssetType.image)
                const PopupMenuItem(
                  value: 'wallpaper',
                  child: Row(
                    children: [
                      Icon(Icons.wallpaper_rounded,
                          color: Colors.white70, size: 18),
                      SizedBox(width: 10),
                      Text("Set as Wallpaper",
                          style: TextStyle(color: Colors.white)),
                    ],
                  ),
                ),
              const PopupMenuItem(
                value: 'open_with',
                child: Row(
                  children: [
                    Icon(Icons.open_in_new_rounded,
                        color: Colors.white70, size: 18),
                    SizedBox(width: 10),
                    Text("Open / Edit With...",
                        style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'rename',
                child: Row(
                  children: [
                    Icon(Icons.edit_outlined, color: Colors.white70, size: 18),
                    SizedBox(width: 10),
                    Text("Rename File", style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'share_clean',
                child: Row(
                  children: [
                    Icon(Icons.privacy_tip_outlined,
                        color: Colors.white70, size: 18),
                    SizedBox(width: 10),
                    Text("Share (Strip EXIF)",
                        style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'details',
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.white70, size: 18),
                    SizedBox(width: 10),
                    Text("Details & EXIF",
                        style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
            ],
          )
        ]),
      );
    });
  }
}
