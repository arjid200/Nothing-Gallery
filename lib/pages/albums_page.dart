import 'dart:async';
import 'dart:io';
import 'package:provider/provider.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';

import 'package:nothing_gallery/main.dart';
import 'package:nothing_gallery/pages/pages.dart';
import 'package:nothing_gallery/style.dart';
import 'package:nothing_gallery/classes/classes.dart';
import 'package:nothing_gallery/components/components.dart';
import 'package:nothing_gallery/model/model.dart';
import 'package:nothing_gallery/constants/constants.dart';
import 'package:nothing_gallery/util/util.dart';

@immutable
class AlbumsWidget extends StatefulWidget {
  const AlbumsWidget({super.key});

  @override
  State createState() => _AlbumsState();
}

class _AlbumsState extends LifecycleListenerState<AlbumsWidget>
    with AutomaticKeepAliveClientMixin {
  StreamSubscription? eventSubscription;
  bool pinShortcuts = false;
  SortOption sortOption = SortOption.recent;
  int albumsCol = 2;

  @override
  void initState() {
    super.initState();
    getPref();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final albumInfoList = Provider.of<AlbumInfoList>(context, listen: false);
      eventSubscription =
          eventController.stream.asBroadcastStream().listen((event) {
        switch (validateEventType(event)) {
          case EventType.settingsChanged:
            getPref();
            break;
          case EventType.assetDeleted:
          case EventType.assetMoved:
            albumInfoList.refreshAlbums();
            break;

          default:
        }
      });
    });
  }

  @override
  void dispose() {
    eventSubscription?.cancel();
    super.dispose();
  }

  void getPref() {
    setState(() {
      sortOption = SortOption.values.firstWhere(
          (option) => option.id == sharedPref.get(SharedPrefKeys.sortOption));
      pinShortcuts = sharedPref.get(SharedPrefKeys.pinShortcuts);
      albumsCol = sharedPref.get(SharedPrefKeys.albumsColCount);
    });
  }

  List<Widget> shortcuts() {
    return [
      Consumer<AppStatus>(builder: (context, appStatus, child) {
        return WideIconButton(
            text: "FAVORITES",
            hideIcon: false,
            iconData: appStatus.favoriteIds.isEmpty
                ? Icons.favorite_border_rounded
                : Icons.favorite_rounded,
            onTapHandler: () {
              if (appStatus.favoriteIds.isEmpty) {
                Fluttertoast.showToast(
                  msg: "No favorites were found.",
                  toastLength: Toast.LENGTH_SHORT,
                );
              } else {
                openFavoritePage(context);
              }
            });
      }),
      WideIconButton(
        text: "VIDEOS",
        hideIcon: false,
        iconData: Icons.video_library_rounded,
        onTapHandler: () {
          openVideoPage(context);
        },
      ),
      WideIconButton(
        text: "TRASH",
        hideIcon: false,
        iconData: Icons.delete_outline_rounded,
        onTapHandler: () {
          openTrashPage(context);
        },
      ),
      WideIconButton(
        text: "LOCKED",
        hideIcon: false,
        iconData: Icons.lock_outline_rounded,
        onTapHandler: () {
          openLockedPage(context);
        },
      ),
    ];
  }

  Widget sortMenu() {
    return PopupMenuButton<SortOption>(
        tooltip: '',
        offset: const Offset(0, 40),
        color: Colors.black,
        onSelected: (SortOption option) {
          sharedPref.set(SharedPrefKeys.sortOption, option.id);
          if (option == SortOption.custom) {
            Fluttertoast.showToast(
                msg: "You can set the order from settings",
                toastLength: Toast.LENGTH_SHORT);
          }
          setState(() {
            sortOption = option;
          });
        },
        child: const InkWell(
          child: Icon(Icons.filter_list_rounded, size: 26),
        ),
        itemBuilder: (BuildContext context) {
          return [
            for (final value in SortOption.values)
              PopupMenuItem(
                  value: value,
                  child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(children: [
                        Text(value.text,
                            textAlign: TextAlign.center,
                            style: mainTextStyle(TextStyleType.popUpMenu)),
                        const Spacer(),
                        sortOption == value
                            ? const Icon(Icons.check,
                                color: Colors.white60, size: 20)
                            : Container()
                      ])))
          ];
        });
  }

  List<AlbumInfo> sortAlbums(List<AlbumInfo> albums) {
    switch (sortOption) {
      case SortOption.nameDescend:
        albums.sort((a, b) => b.pathEntity.name.compareTo(a.pathEntity.name));
        break;
      case SortOption.nameAscend:
        albums.sort((b, a) => b.pathEntity.name.compareTo(a.pathEntity.name));
        break;
      case SortOption.old:
        albums.sort((b, a) =>
            b.preloadImages[0].createDateTime.millisecondsSinceEpoch.compareTo(
                a.preloadImages[0].createDateTime.millisecondsSinceEpoch));
        break;
      case SortOption.custom:
        List<AlbumInfo> prevList = List<AlbumInfo>.from(albums);
        albums.clear();
        List<String> customOrder =
            Provider.of<AppStatus>(context, listen: true).customSorting;

        for (String id in customOrder) {
          int idx = prevList.indexWhere((album) => album.pathEntity.id == id);
          if (idx == -1) continue;
          AlbumInfo album = prevList.removeAt(idx);
          albums.add(album);
        }
        albums = List.from(albums)..addAll(prevList);
        break;
      case SortOption.recent:
      default:
        albums.sort((a, b) =>
            b.preloadImages[0].createDateTime.millisecondsSinceEpoch.compareTo(
                a.preloadImages[0].createDateTime.millisecondsSinceEpoch));
    }
    final pinnedIds = Provider.of<AppStatus>(context, listen: true).pinnedAlbums;
    if (pinnedIds.isNotEmpty) {
      final pinned = albums
          .where((a) => pinnedIds.contains(a.pathEntity.id))
          .toList();
      final unpinned = albums
          .where((a) => !pinnedIds.contains(a.pathEntity.id))
          .toList();
      return [...pinned, ...unpinned];
    }
    return albums;
  }

  Future<void> _createNewEmptyAlbum() async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color.fromRGBO(24, 28, 30, 1),
        title:
            Text("NEW ALBUM", style: mainTextStyle(TextStyleType.alertTitle)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: "Folder name in DCIM...",
            hintStyle: TextStyle(color: Colors.white38),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child:
                Text("CANCEL", style: mainTextStyle(TextStyleType.buttonText)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: Text("CREATE",
                style: mainTextStyle(TextStyleType.buttonText)
                    .copyWith(color: nothingRed)),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    final dir = Directory('/storage/emulated/0/DCIM/$name');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    Fluttertoast.showToast(
        msg: "Created folder DCIM/$name (move/copy photos into it)");
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return GestureDetector(
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: Scaffold(body: SafeArea(child:
            Consumer<AlbumInfoList>(builder: (context, albumInfoList, child) {
          List<AlbumInfo> albums = sortAlbums(albumInfoList.albums);

          albums.removeWhere((album) =>
              Provider.of<AppStatus>(context, listen: true)
                  .hiddenAblums
                  .contains(album.pathEntity.id));

          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
                    child: Row(
                      children: [
                        Text(
                          'ALBUMS',
                          style: mainTextStyle(TextStyleType.pageTitle),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: "Storage Analyzer",
                          icon: const Icon(Icons.pie_chart_outline_rounded,
                              size: 21),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MotionPageRoute(
                                  page: const StorageAnalyzerPage()),
                            );
                          },
                        ),
                        IconButton(
                          tooltip: "Create New Album",
                          icon: const Icon(Icons.create_new_folder_outlined,
                              size: 22),
                          onPressed: _createNewEmptyAlbum,
                        ),
                        const SizedBox(width: 4),
                        sortMenu()
                      ],
                    )),
                pinShortcuts
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
                        child: GridView.count(
                          crossAxisCount: 2,
                          childAspectRatio: 2.5,
                          crossAxisSpacing: 15,
                          mainAxisSpacing: 15,
                          shrinkWrap: true,
                          children: shortcuts(),
                        ),
                      )
                    : Container(),
                Expanded(
                    child: RefreshIndicator(
                        color: Colors.red,
                        onRefresh: () async {
                          await albumInfoList.refreshAlbums();
                          return;
                        },
                        child: CustomScrollView(
                          primary: false,
                          slivers: <Widget>[
                            SliverPadding(
                                padding: pinShortcuts
                                    ? const EdgeInsets.all(0)
                                    : const EdgeInsets.fromLTRB(10, 20, 10, 10),
                                sliver: SliverGrid.count(
                                    crossAxisSpacing: 15,
                                    mainAxisSpacing: 15,
                                    crossAxisCount: 2,
                                    childAspectRatio: 2.5,
                                    children: pinShortcuts ? [] : shortcuts())),
                            SliverPadding(
                                padding: const EdgeInsets.all(10),
                                sliver: SliverGrid.count(
                                    crossAxisSpacing: albumsCol == 2 ? 15 : 10,
                                    mainAxisSpacing: albumsCol == 2 ? 15 : 10,
                                    crossAxisCount: albumsCol,
                                    childAspectRatio: 0.85,
                                    children: albums
                                        .asMap()
                                        .entries
                                        .map((entry) => MotionStaggeredItem(
                                              index: entry.key,
                                              child: AlbumWidget(
                                                albumInfo: entry.value,
                                                numCol: albumsCol,
                                              ),
                                            ))
                                        .toList())),
                          ],
                        )))
              ]);
        }))));
  }

  @override
  void onDetached() {
    // TODO: implement onDetached
  }

  @override
  void onInactive() {
    // TODO: implement onInactive
  }

  @override
  void onPaused() {
    // TODO: implement onPaused
  }

  @override
  void onResumed() {
    Provider.of<AlbumInfoList>(context, listen: false).refreshAlbums();
    pinShortcuts = sharedPref.get(SharedPrefKeys.pinShortcuts);
  }

  @override
  void onHidden() {
    // TODO: implement onHidden
  }

  @override
  // TODO: implement wantKeepAlive
  bool get wantKeepAlive => true;
}
