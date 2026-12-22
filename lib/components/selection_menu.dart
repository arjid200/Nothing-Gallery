import 'dart:io';

import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:provider/provider.dart';

import 'package:nothing_gallery/classes/classes.dart';
import 'package:nothing_gallery/components/components.dart';
import 'package:nothing_gallery/constants/constants.dart';
import 'package:nothing_gallery/main.dart';
import 'package:nothing_gallery/pages/pages.dart';
import 'package:nothing_gallery/style.dart';
import 'package:nothing_gallery/util/util.dart';

import 'package:nothing_gallery/model/model.dart';

class SelectionMenu extends StatefulWidget {
  const SelectionMenu(
      {super.key,
      required this.assets,
      required this.showMore,
      required this.currentAlbum});

  final List<AssetEntity> assets;
  final bool showMore;
  final AssetPathEntity? currentAlbum;

  @override
  State createState() => _SelectionMenuState();
}

class _SelectionMenuState extends State<SelectionMenu>
    with SingleTickerProviderStateMixin {
  int index = 0;

  Future<String> createNewFolder(BuildContext context) async {
    final TextEditingController textController = TextEditingController();

    String newFolderName = "";
    double radius = 8;
    await showDialog(
        context: context,
        builder: (BuildContext context) {
          return SimpleDialog(
            title: Text('Create New Folder',
                style: mainTextStyle(TextStyleType.moveToTitle)),
            children: <Widget>[
              Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(28, 6, 28, 12),
                  child: Container(
                      decoration: BoxDecoration(
                        color: const Color.fromARGB(255, 16, 16, 16),
                        borderRadius: BorderRadius.circular(radius),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
                        child: TextField(
                          controller: textController,
                          decoration: InputDecoration(
                            hintStyle:
                                mainTextStyle(TextStyleType.newFolderHint),
                            border: InputBorder.none,
                            hintText: 'Enter folder name',
                          ),
                        ),
                      )),
                ),
                Center(
                    child: DialogBottomButton(
                        text: 'Create',
                        onTap: () => {
                              newFolderName = textController.text.trim(),
                              if (Navigator.canPop(context))
                                {Navigator.pop(context)}
                            },
                        style: mainTextStyle(TextStyleType.creditsClose)))
              ])
            ],
          );
        });

    if (newFolderName.isEmpty) return newFolderName;

    String createFolderPath = "/storage/emulated/0/DCIM/$newFolderName/";
    final dir = Directory(createFolderPath);

    if (!(await dir.exists())) {
      await dir.create(recursive: true);
    }
    return createFolderPath;
  }

  Widget albumButtonListBuilder(ScrollController controller, bool copyFiles,
      List<AssetEntity> selectedAssets) {
    double radius = 8.0;

    return Consumer<AlbumInfoList>(builder: (context, albumInfoList, child) {
      List<AlbumInfo> albumList = [...albumInfoList.albums];

      if (albumList.isNotEmpty && widget.currentAlbum != null) {
        final matchIdx = albumList.indexWhere(
            (album) => album.pathEntity.id == widget.currentAlbum!.id);
        if (matchIdx != -1) {
          final currentAlbum = albumList.removeAt(matchIdx);
          albumList.insert(0, currentAlbum);
        }
      }
      return ListView.builder(
        controller: controller,
        itemCount: albumList.length,
        itemBuilder: (_, index) {
          AlbumInfo albumInfo = albumList[index];
          bool createFolder = index == 0;
          return LeftWidgetButton(
              text: createFolder
                  ? "Create New Folder"
                  : "${albumInfo.pathEntity.name.toUpperCase()} (${albumInfo.assetCount})",
              widget: createFolder
                  ? AspectRatio(
                      aspectRatio: 1,
                      child: ClipRRect(
                          borderRadius: BorderRadius.circular(radius),
                          child: Container(
                              color: const Color.fromARGB(255, 32, 32, 32),
                              child: const Center(child: Icon(Icons.add)))))
                  : ThumbnailWidget(
                      asset: albumInfo.thumbnailAsset,
                      radius: radius,
                      isOriginal: false,
                    ),
              onTapHandler: () async {
                final appStatus =
                    Provider.of<AppStatus>(context, listen: false);
                final imageSelection =
                    Provider.of<ImageSelection>(context, listen: false);

                String destinationPath = "";

                if (createFolder) {
                  destinationPath =
                      await createNewFolder(context).then((value) {
                    if (value.isNotEmpty && Navigator.canPop(context)) {
                      Navigator.pop(context);
                    }

                    return value;
                  });
                  if (destinationPath.isEmpty) return;
                } else {
                  File? destinationFile =
                      await albumInfo.thumbnailAsset.file.then((value) {
                    if (value != null && Navigator.canPop(context)) {
                      Navigator.pop(context);
                    }
                    return value;
                  });
                  if (destinationFile == null) {
                    return;
                  }

                  destinationPath = destinationFile.path
                      .substring(0, destinationFile.path.lastIndexOf('/') + 1);
                }
                appStatus.setLoading(true);
                await moveCopyFiles(selectedAssets, copyFiles, destinationPath)
                    .then((files) {
                  appStatus.setLoading(false);
                  imageSelection.endSelection();

                  if (files.isNotEmpty) {
                    eventController.sink.add(Event(
                        EventType.assetMoved, copyFiles ? <String>[] : files));
                    Fluttertoast.showToast(
                      msg: copyFiles
                          ? "Copied ${files.length} item(s)"
                          : "Moved ${files.length} item(s)",
                    );
                  }
                });
              });
        },
      );
    });
  }

  void copyMoveAssetsPanel(
      BuildContext context, bool copyFiles, List<AssetEntity> selectedAssets) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return GestureDetector(
          onTap: () => Navigator.of(context).pop(),
          child: Container(
            color: Colors.transparent,
            child: GestureDetector(
              onTap: () {},
              child: DraggableScrollableSheet(
                initialChildSize: 0.5,
                minChildSize: 0.2,
                maxChildSize: 0.75,
                builder: (_, controller) {
                  return Container(
                    decoration: const BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(24.0),
                          topRight: Radius.circular(24.0)),
                    ),
                    child: Column(
                      children: [
                        const SizedBox(height: 32),
                        Text(copyFiles ? 'Copy To Album' : 'Move To Album',
                            style: mainTextStyle(TextStyleType.moveToTitle)),
                        const SizedBox(height: 20),
                        Expanded(
                            child: albumButtonListBuilder(
                                controller, copyFiles, selectedAssets)),
                        const SizedBox(height: 12),
                        ElevatedButton(
                            style: ElevatedButton.styleFrom(
                                surfaceTintColor: Colors.transparent,
                                backgroundColor: Colors.transparent),
                            child: Text('Cancel',
                                style: mainTextStyle(TextStyleType.buttonText)),
                            onPressed: () => Navigator.pop(context)),
                        const SizedBox(height: 12),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    bool useTrashBin = sharedPref.get(SharedPrefKeys.useTrashBin);

    return Consumer<ImageSelection>(builder: (context, imageSelection, child) {
      List<AssetEntity> selectedAssets = widget.assets
          .where((element) => imageSelection.selectedIds.contains(element.id))
          .toList();
      final bool allSelected = widget.assets.isNotEmpty &&
          imageSelection.selectedIds.length >= widget.assets.length;

      return Row(children: [
        IconButton(
          tooltip: allSelected ? "Deselect All" : "Select All",
          onPressed: () {
            if (allSelected) {
              imageSelection.endSelection();
            } else {
              imageSelection.addSelection(
                  widget.assets.map((e) => e.id).toList());
            }
          },
          icon: Icon(
            allSelected ? Icons.deselect_rounded : Icons.select_all_rounded,
          ),
        ),
        IconButton(
          tooltip: "Share",
          onPressed: () {
            shareFiles(selectedAssets);
          },
          icon: const Icon(Icons.share),
        ),
        Consumer<AppStatus>(builder: (context, appStatus, child) {
          return IconButton(
            tooltip: "Delete",
            onPressed: () async {
              List<String> deletedIds =
                  await onDelete(selectedAssets, imageSelection, useTrashBin);
              if (deletedIds.isNotEmpty) {
                appStatus.removeFavorite(deletedIds);
              }
            },
            icon: const Icon(Icons.delete),
          );
        }),
        PopupMenuButton<SelectedImageMenu>(
            tooltip: '',
            offset: const Offset(0, 50),
            color: const Color.fromRGBO(24, 28, 30, 1),
            onSelected: (SelectedImageMenu item) async {
              final appStatus = Provider.of<AppStatus>(context, listen: false);
              switch (item) {
                case SelectedImageMenu.copyTo:
                  copyMoveAssetsPanel(context, true, selectedAssets);
                  break;
                case SelectedImageMenu.moveTo:
                  copyMoveAssetsPanel(context, false, selectedAssets);
                  break;
                case SelectedImageMenu.favorite:
                  final ids = selectedAssets.map((e) => e.id).toList();
                  final allFav = ids.every((id) => appStatus.isFavorite(id));
                  if (allFav) {
                    appStatus.removeFavorite(ids);
                    Fluttertoast.showToast(msg: "Removed from Favorites");
                  } else {
                    appStatus.addFavorite(ids);
                    Fluttertoast.showToast(msg: "Added to Favorites");
                  }
                  imageSelection.endSelection();
                  break;
                case SelectedImageMenu.shareNoExif:
                  await shareFiles(selectedAssets, stripExif: true);
                  imageSelection.endSelection();
                  break;
                case SelectedImageMenu.collage:
                  await createCollageFromAssets(context, selectedAssets);
                  imageSelection.endSelection();
                  break;
                case SelectedImageMenu.exportPdf:
                  await exportAssetsToPdf(context, selectedAssets);
                  imageSelection.endSelection();
                  break;
                case SelectedImageMenu.story:
                  final imgs = selectedAssets
                      .where((a) => a.type == AssetType.image)
                      .toList();
                  if (imgs.length < 2) {
                    Fluttertoast.showToast(
                        msg: "Select at least 2 photos for a Story");
                  } else {
                    imageSelection.endSelection();
                    Navigator.push(
                      context,
                      MotionPageRoute(page: StoryPlayerPage(items: imgs)),
                    );
                  }
                  break;
                case SelectedImageMenu.compare:
                  final imgs = selectedAssets
                      .where((a) => a.type == AssetType.image)
                      .toList();
                  if (imgs.length != 2) {
                    Fluttertoast.showToast(
                        msg: "Select exactly 2 photos to compare");
                  } else {
                    imageSelection.endSelection();
                    Navigator.push(
                      context,
                      MotionPageRoute(
                        page: ComparePhotosPage(
                            first: imgs[0], second: imgs[1]),
                      ),
                    );
                  }
                  break;
                case SelectedImageMenu.compress:
                  await batchCompressPhotos(context, selectedAssets);
                  imageSelection.endSelection();
                  break;
                case SelectedImageMenu.batchRename:
                  await batchRenameAssets(context, selectedAssets);
                  imageSelection.endSelection();
                  break;
                case SelectedImageMenu.lock:
                  showDialog(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      backgroundColor: const Color.fromRGBO(24, 28, 30, 1),
                      title: Text(
                        "LOCK MEDIA",
                        style: mainTextStyle(TextStyleType.alertTitle),
                      ),
                      content: Text(
                        "Move ${selectedAssets.length} item(s) to the Locked Folder? They will be hidden from the gallery.",
                        style: mainTextStyle(
                            TextStyleType.settingsPageDescription),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: Text("CANCEL",
                              style: mainTextStyle(TextStyleType.buttonText)),
                        ),
                        TextButton(
                          onPressed: () async {
                            Navigator.pop(ctx);
                            List<String> lockedIds = [];
                            for (var asset in selectedAssets) {
                              final ok =
                                  await LockedManager.moveToLocked(asset);
                              if (ok) lockedIds.add(asset.id);
                            }
                            imageSelection.endSelection();
                            if (lockedIds.isNotEmpty) {
                              eventController.sink.add(
                                  Event(EventType.assetDeleted, lockedIds));
                              Fluttertoast.showToast(
                                  msg: "Moved to Locked Folder");
                            }
                          },
                          child: Text(
                            "LOCK",
                            style: mainTextStyle(TextStyleType.buttonText)
                                .copyWith(color: Colors.redAccent),
                          ),
                        ),
                      ],
                    ),
                  );
                  break;
              }
            },
            itemBuilder: (BuildContext context) {
              return [
                for (final value in SelectedImageMenu.values)
                  PopupMenuItem(
                      value: value,
                      child: Text(
                        value.text,
                        style: mainTextStyle(TextStyleType.popUpMenu),
                      ))
              ];
            }),
      ]);
    });
  }
}
