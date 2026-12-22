import 'dart:io';

import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:nothing_gallery/classes/classes.dart';
import 'package:nothing_gallery/style.dart';
import 'package:nothing_gallery/components/components.dart';
import 'package:nothing_gallery/model/model.dart';
import 'package:nothing_gallery/util/util.dart';
import 'package:provider/provider.dart';
import 'package:nothing_gallery/constants/constants.dart';

class AlbumWidget extends StatelessWidget {
  const AlbumWidget({super.key, required this.albumInfo, required this.numCol});

  final AlbumInfo albumInfo;
  final double radius = 8.0;
  final int numCol;

  void tapHideAlbum(BuildContext context) {
    showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: Text('Hide Album?',
                style: mainTextStyle(TextStyleType.alertTitle)),
            content: const Text(
                'This will hide the album from the Albums view, but the images will still be visible in timeline. You can show the album again from the settings menu.'),
            actions: [
              DialogBottomButton(
                  text: 'Cancel',
                  onTap: () => {
                        if (Navigator.canPop(context)) {Navigator.pop(context)}
                      },
                  style: mainTextStyle(TextStyleType.creditsClose)),
              DialogBottomButton(
                  text: 'Hide',
                  onTap: () => {
                        Provider.of<AppStatus>(context, listen: false)
                            .addHiddenAblum([albumInfo.pathEntity.id]),
                        if (Navigator.canPop(context)) {Navigator.pop(context)}
                      },
                  style: mainTextStyle(TextStyleType.creditsClose))
            ],
          );
        });
  }

  void tapChangeThumbnail(BuildContext context) async {
    await openImageSelection(context, albumInfo);
  }

  Future<void> tapRenameAlbum(BuildContext context) async {
    final sample = await albumInfo.thumbnailAsset.file;
    if (sample == null || !context.mounted) return;
    final parentDir = sample.parent;
    final ctrl = TextEditingController(text: albumInfo.pathEntity.name);

    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color.fromRGBO(24, 28, 30, 1),
        title: Text("RENAME ALBUM",
            style: mainTextStyle(TextStyleType.alertTitle)),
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

    if (newName == null ||
        newName.isEmpty ||
        newName == albumInfo.pathEntity.name) return;

    try {
      final newPath = '${parentDir.parent.path}/$newName';
      if (await Directory(newPath).exists()) {
        Fluttertoast.showToast(msg: "A folder with that name already exists");
        return;
      }
      await parentDir.rename(newPath);
      await NativeGallery.scanFile(newPath);
      if (context.mounted) {
        await Provider.of<AlbumInfoList>(context, listen: false)
            .refreshAlbums();
      }
      Fluttertoast.showToast(msg: "Renamed album to $newName");
    } catch (e) {
      Fluttertoast.showToast(msg: "Rename failed: $e");
    }
  }

  Future<void> tapNomediaHide(BuildContext context) async {
    final sample = await albumInfo.thumbnailAsset.file;
    if (sample == null) return;
    final ok = await NativeGallery.setNomedia(sample.parent.path, true);
    if (ok) {
      Fluttertoast.showToast(msg: "Added .nomedia to hide folder system-wide");
      if (context.mounted) {
        Provider.of<AlbumInfoList>(context, listen: false).refreshAlbums();
      }
    } else {
      Fluttertoast.showToast(msg: "Could not create .nomedia");
    }
  }

  Future<void> tapDeleteAlbum(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color.fromRGBO(24, 28, 30, 1),
        title: Text("DELETE ALBUM?",
            style: mainTextStyle(TextStyleType.alertTitle)),
        content: Text(
          "Delete '${albumInfo.pathEntity.name}' and its ${albumInfo.assetCount} item(s)?",
          style: mainTextStyle(TextStyleType.settingsPageDescription),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child:
                Text("CANCEL", style: mainTextStyle(TextStyleType.buttonText)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("DELETE",
                style: TextStyle(
                    color: Colors.redAccent, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final all = await albumInfo.pathEntity
        .getAssetListRange(start: 0, end: albumInfo.assetCount);
    final deleted = await confirmDelete(all, true);
    if (deleted.isNotEmpty && context.mounted) {
      Provider.of<AppStatus>(context, listen: false).removeFavorite(deleted);
      Provider.of<AlbumInfoList>(context, listen: false).refreshAlbums();
      Fluttertoast.showToast(msg: "Moved album items to Trash");
    }
  }

  Future<void> showPopupMenu(BuildContext context, Offset offset) async {
    showMenu(
        context: context,
        position: RelativeRect.fromLTRB(
          offset.dx,
          offset.dy,
          MediaQuery.of(context).size.width - offset.dx,
          MediaQuery.of(context).size.height - offset.dy,
        ),
        items: AlbumWidgetMenu.values
            .map((item) => PopupMenuItem<AlbumWidgetMenu>(
                  value: item,
                  onTap: () async {
                    switch (item) {
                      case AlbumWidgetMenu.pinAlbum:
                        Provider.of<AppStatus>(context, listen: false)
                            .togglePinnedAlbum(albumInfo.pathEntity.id);
                        break;
                      case AlbumWidgetMenu.hideAlbum:
                        tapHideAlbum(context);
                        break;
                      case AlbumWidgetMenu.changeThumbnail:
                        tapChangeThumbnail(context);
                        break;
                      case AlbumWidgetMenu.renameAlbum:
                        tapRenameAlbum(context);
                        break;
                      case AlbumWidgetMenu.nomediaHide:
                        tapNomediaHide(context);
                        break;
                      case AlbumWidgetMenu.deleteAlbum:
                        tapDeleteAlbum(context);
                        break;
                    }
                  },
                  child: Text(item.text,
                      style: mainTextStyle(TextStyleType.widgetMenuText)),
                ))
            .toList());
  }

  @override
  Widget build(BuildContext context) {
    final isPinned = Provider.of<AppStatus>(context, listen: true)
        .isAlbumPinned(albumInfo.pathEntity.id);

    return Column(
      key: ValueKey(albumInfo.pathEntity.id),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Stack(
          children: <Widget>[
            ThumbnailWidget(
                asset: albumInfo.thumbnailAsset,
                radius: radius,
                isOriginal: true),
            if (isPinned)
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.push_pin_rounded,
                      size: 14, color: nothingRed),
                ),
              ),
            Positioned.fill(
              child: Material(
                  color: Colors.transparent,
                  child: GestureDetector(
                    child: InkWell(
                      customBorder: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.all(Radius.circular(radius))),
                      onTap: () {
                        openAlbum(context, albumInfo);
                      },
                    ),
                    onLongPressStart: (details) async {
                      final offset = details.globalPosition;
                      showPopupMenu(context, offset);
                    },
                  )),
            ),
          ],
        ),
        Padding(
          padding: numCol == 2
              ? const EdgeInsets.fromLTRB(10, 5, 0, 0)
              : const EdgeInsets.fromLTRB(5, 5, 0, 0),
          child: Text(
            "${albumInfo.pathEntity.name.toUpperCase()} (${albumInfo.assetCount})",
            overflow: TextOverflow.ellipsis,
            style: mainTextStyle(numCol == 2
                ? TextStyleType.albumTitle2
                : TextStyleType.albumTitle3),
          ),
        ),
      ],
    );
  }
}
