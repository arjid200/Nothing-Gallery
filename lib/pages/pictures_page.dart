import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nothing_gallery/classes/classes.dart';
import 'package:nothing_gallery/pages/pages.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:provider/provider.dart';

import 'package:nothing_gallery/style.dart';
import 'package:nothing_gallery/main.dart';
import 'package:nothing_gallery/util/util.dart';
import 'package:nothing_gallery/components/components.dart';
import 'package:nothing_gallery/constants/constants.dart';
import 'package:nothing_gallery/model/model.dart';

class PicturesWidget extends StatefulWidget {
  const PicturesWidget({super.key});

  @override
  State createState() => _PicturesState();
}

class _PicturesState extends LifecycleListenerState<PicturesWidget>
    with AutomaticKeepAliveClientMixin {
  late AlbumInfo recent;
  List<AssetEntity> assets = [];
  List<AssetEntity> images = [];

  Map<DateTime, List<AssetEntity>> dateMap = {};
  int totalCount = 0;
  String activeFilter = 'ALL';
  bool _isLoadingImages = false;
  bool _showScrollToTop = false;

  int startingIndex = 0;

  final ScrollController _scrollController = ScrollController();
  StreamSubscription? eventSubscription;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      final show = _scrollController.hasClients && _scrollController.offset > 600;
      if (show != _showScrollToTop && mounted) {
        setState(() => _showScrollToTop = show);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final albumInfoList = Provider.of<AlbumInfoList>(context, listen: false);
      final appStatus = Provider.of<AppStatus>(context, listen: false);

      recent = albumInfoList.recent!;
      totalCount = recent.assetCount;

      getImages();

      eventSubscription =
          eventController.stream.asBroadcastStream().listen((event) {
        switch (validateEventType(event)) {
          case EventType.assetDeleted:
            final List<String> deletedIds = List<String>.from(event.details);
            final List<AssetEntity> deletedAssets = assets
                .where((image) => deletedIds.contains(image.id))
                .toList();

            removeIdsFromDateMap(dateMap, deletedIds);

            if (mounted) {
              setState(() {
                assets.removeWhere((image) => deletedIds.contains(image.id));
                images.removeWhere((image) => deletedIds.contains(image.id));
                totalCount = (totalCount - deletedAssets.length)
                    .clamp(0, 1 << 30);
              });
            }
            break;
          case EventType.assetMoved:
            updateTimeline();
            break;
          case EventType.videoOpen:
            if (appStatus.activeTab == InitialScreen.timeline.tabIndex) {
              openVideoPlayerPage(context, event.details);
            }
            break;
          case EventType.pictureOpen:
            if (appStatus.activeTab == InitialScreen.timeline.tabIndex) {
              final sections = _computeSections(appStatus,
                  Provider.of<AlbumInfoList>(context, listen: false));
              final orderedImages = collectOrderedImages(sections);
              final int idx = orderedImages.indexWhere(
                  (img) => img.id == (event.details as AssetEntity).id);
              if (idx != -1) {
                openImagePage(
                    context, idx, orderedImages.length, orderedImages);
              } else {
                openImagePage(context, images.indexOf(event.details),
                    images.length, images);
              }
            }
            break;
          default:
        }
      });
    });
  }

  @override
  void dispose() {
    eventSubscription?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> checkNewAssets() async {
    if (assets.isEmpty) {
      await getImages();
      return;
    }

    final AssetEntity lastLoaded = assets[0];
    List<AssetEntity> newAssets = [];
    int currPage = 0;

    while (newAssets.where((asset) => asset.id == lastLoaded.id).isEmpty) {
      if (newAssets.isNotEmpty) {
        assets.insertAll(0, newAssets);
        images.insertAll(
            0, newAssets.where((asset) => asset.type == AssetType.image));
        addAssetsToDateMap(dateMap, newAssets);
        if (mounted) setState(() {});
      }
      newAssets = await loadAssets(recent.pathEntity, currPage++, size: 80);
      if (newAssets.isEmpty) return;
    }

    final int prevLoc = newAssets.indexWhere((asset) => asset.id == lastLoaded.id);
    newAssets = newAssets.sublist(0, prevLoc);

    if (newAssets.isEmpty) return;

    assets.insertAll(0, newAssets);
    images.insertAll(
        0, newAssets.where((asset) => asset.type == AssetType.image));
    addAssetsToDateMap(dateMap, newAssets);
    images.sort((a, b) => b.createDateTime.compareTo(a.createDateTime));
    if (mounted) setState(() {});
  }

  Future<void> checkRemovedAssets() async {
    int cursor = 0;
    final Set<String> currentAssetIds = {};
    List<AssetEntity> batch = [];

    do {
      batch = await loadAssetsRange(recent.pathEntity, cursor, 500);
      cursor += batch.length;
      for (final asset in batch) {
        currentAssetIds.add(asset.id);
      }
    } while (batch.isNotEmpty);

    final List<String> removedIds = assets
        .where((asset) => !currentAssetIds.contains(asset.id))
        .map((asset) => asset.id)
        .toList();

    if (removedIds.isEmpty) return;

    removeIdsFromDateMap(dateMap, removedIds);
    if (mounted) {
      setState(() {
        assets.removeWhere((image) => removedIds.contains(image.id));
        images.removeWhere((image) => removedIds.contains(image.id));
      });
    }
  }

  Future<void> getImages() async {
    if (_isLoadingImages) return;
    _isLoadingImages = true;

    try {
      int cursor = 0;
      bool firstBatch = true;

      while (assets.length < recent.assetCount) {
        final int batchSize = firstBatch ? 120 : 800;
        firstBatch = false;

        final List<AssetEntity> newAssets =
            await loadAssetsRange(recent.pathEntity, cursor, batchSize);
        if (newAssets.isEmpty) break;
        cursor += newAssets.length;

        assets.addAll(newAssets);
        images.addAll(
            newAssets.where((asset) => asset.type == AssetType.image));
        addAssetsToDateMap(dateMap, newAssets);

        if (mounted) setState(() {});
        await Future.delayed(const Duration(milliseconds: 16));
      }
      images.sort((a, b) => b.createDateTime.compareTo(a.createDateTime));
    } finally {
      _isLoadingImages = false;
    }
  }

  Future<void> updateTimeline() async {
    final albumInfoList = Provider.of<AlbumInfoList>(context, listen: false);
    final int prevCount = totalCount;
    await albumInfoList.refreshRecent();
    if (albumInfoList.recent == null) {
      return;
    }
    recent = albumInfoList.recent!;
    totalCount = recent.assetCount;

    if (totalCount < prevCount) {
      await checkRemovedAssets();
    }
    if (totalCount != prevCount || assets.isEmpty) {
      await checkNewAssets();
    }
  }

  List<DateSection> _computeSections(
      AppStatus appStatus, AlbumInfoList albumInfoList) {
    final excludedNames = albumInfoList.albums
        .where((a) => appStatus.excludedTimelineAlbums.contains(a.pathEntity.id))
        .map((a) => a.pathEntity.name.toLowerCase())
        .toSet();

    bool Function(AssetEntity)? predicate;
    predicate = (a) {
      if (excludedNames.isNotEmpty) {
        final rel = (a.relativePath ?? '').toLowerCase();
        for (final name in excludedNames) {
          if (rel.contains(name)) return false;
        }
      }
      if (activeFilter == 'PHOTOS') {
        return a.type == AssetType.image;
      } else if (activeFilter == 'VIDEOS') {
        return a.type == AssetType.video;
      } else if (activeFilter == 'SCREENSHOTS') {
        return (a.title ?? '').toLowerCase().contains('screenshot') ||
            (a.relativePath ?? '').toLowerCase().contains('screenshot');
      } else if (activeFilter == 'FAVORITES') {
        return appStatus.isFavorite(a.id);
      }
      return true;
    };
    return buildDateSections(dateMap, filter: predicate);
  }

  Widget picturesPageWrapper(ImageSelection imageSelection, Widget child) {
    return GestureDetector(
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: Scaffold(
            body: WillPopScope(
                onWillPop: () async {
                  if (imageSelection.selectionMode) {
                    imageSelection.endSelection();
                    return false;
                  }
                  return true;
                },
                child: SafeArea(child: child))));
  }

  Widget _buildMemoriesStrip() {
    if (activeFilter != 'ALL' || images.length < 10) {
      return const SizedBox.shrink();
    }
    final now = DateTime.now();
    var memories = images
        .where((a) =>
            a.createDateTime.month == now.month &&
            a.createDateTime.day == now.day &&
            a.createDateTime.year < now.year)
        .take(10)
        .toList();
    String title = "ON THIS DAY";
    if (memories.isEmpty) {
      memories = images.take(8).toList();
      title = "RECENT HIGHLIGHTS";
    }
    if (memories.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 86,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Row(
              children: [
                Text(
                  title,
                  style: mainTextStyle(TextStyleType.albumTitle3).copyWith(
                      color: nothingRed,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MotionPageRoute(page: StoryPlayerPage(items: memories)),
                    );
                  },
                  child: Row(
                    children: [
                      const Icon(Icons.play_arrow_rounded,
                          size: 14, color: Colors.white70),
                      Text(
                        "PLAY STORY",
                        style: mainTextStyle(TextStyleType.albumTitle3)
                            .copyWith(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: memories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final item = memories[i];
                return MotionStaggeredItem(
                  index: i,
                  child: MotionSpringPress(
                    onTap: () =>
                        openImagePage(context, i, memories.length, memories),
                    child: SizedBox(
                      width: 62,
                      height: 62,
                      child: ThumbnailWidget(
                          asset: item, radius: 10, isOriginal: false),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterPills(AppStatus appStatus) {
    const filters = ['ALL', 'PHOTOS', 'VIDEOS', 'SCREENSHOTS', 'FAVORITES'];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: filters.map((filter) {
          final isSelected = activeFilter == filter;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () {
                if (activeFilter != filter) {
                  setState(() => activeFilter = filter);
                  if (_scrollController.hasClients) {
                    _scrollController.jumpTo(0);
                  }
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: isSelected
                      ? Colors.white
                      : const Color.fromRGBO(28, 32, 34, 1),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isSelected ? Colors.white : Colors.white12,
                    width: 1,
                  ),
                ),
                child: Text(
                  filter,
                  style: mainTextStyle(TextStyleType.buttonText).copyWith(
                    fontSize: 12,
                    fontWeight:
                        isSelected ? FontWeight.bold : FontWeight.normal,
                    color: isSelected ? Colors.black : Colors.white70,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    final bool selectionMode =
        context.select<ImageSelection, bool>((s) => s.selectionMode);
    final int timelineColCount =
        context.select<AppStatus, int>((s) => s.timelineColCount);
    final appStatus = Provider.of<AppStatus>(context, listen: false);
    final albumInfoList = Provider.of<AlbumInfoList>(context, listen: false);
    final imageSelection = Provider.of<ImageSelection>(context, listen: false);

    context.select<AppStatus, int>((s) =>
        s.excludedTimelineAlbums.length ^
        (activeFilter == 'FAVORITES' ? s.favoriteIds.length : 0));

    final List<DateSection> sections =
        _computeSections(appStatus, albumInfoList);

    return picturesPageWrapper(
        imageSelection,
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 6),
              child: Row(
                children: [
                  Text(
                    'TIMELINE',
                    style: mainTextStyle(TextStyleType.pageTitle),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    icon: Icon(
                      timelineColCount == 4
                          ? Icons.grid_view_rounded
                          : timelineColCount == 3
                              ? Icons.view_comfy_alt_outlined
                              : timelineColCount == 5
                                  ? Icons.apps_rounded
                                  : Icons.view_column_outlined,
                      size: 20,
                      color: Colors.white70,
                    ),
                    tooltip: "Grid columns: $timelineColCount",
                    onPressed: () {
                      final next =
                          timelineColCount >= 5 ? 2 : timelineColCount + 1;
                      appStatus.setTimelineColCount(next);
                    },
                  ),
                  const Spacer(),
                  if (selectionMode)
                    SelectionMenu(
                      assets: assets,
                      showMore: true,
                      currentAlbum: null,
                    )
                  else
                    IconButton(
                      tooltip: "Search, Places & Cleanup",
                      icon: const Icon(Icons.search_rounded,
                          color: Colors.white),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MotionPageRoute(
                            page: SearchPage(allAssets: assets),
                          ),
                        );
                      },
                    ),
                ],
              )),
          _buildFilterPills(appStatus),
          _buildMemoriesStrip(),
          Expanded(
            child: Stack(
              children: [
                DateGroupedMediaGrid(
                  controller: _scrollController,
                  sections: sections,
                  crossAxisCount: timelineColCount,
                  onColumnCountChanged: (next) =>
                      appStatus.setTimelineColCount(next),
                  onRefresh: updateTimeline,
                  emptyState: activeFilter != 'ALL'
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const MotionPulseRing(
                                child: Icon(Icons.photo_library_outlined,
                                    size: 42, color: Colors.white54),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'NO $activeFilter FOUND',
                                style: mainTextStyle(TextStyleType.gridPageTitle)
                                    .copyWith(color: Colors.white38),
                              ),
                            ],
                          ),
                        )
                      : null,
                ),
                Positioned(
                  right: 16,
                  bottom: 18,
                  child: AnimatedScale(
                    scale: _showScrollToTop ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 220),
                    curve: MotionCurves.springBack,
                    child: FloatingActionButton.small(
                      heroTag: 'timeline_top_fab',
                      backgroundColor: const Color.fromRGBO(28, 32, 36, 0.94),
                      foregroundColor: Colors.white,
                      onPressed: () {
                        _scrollController.animateTo(
                          0,
                          duration: const Duration(milliseconds: 480),
                          curve: MotionCurves.easeOutExpo,
                        );
                      },
                      child: const Icon(Icons.keyboard_arrow_up_rounded),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ]));
  }

  @override
  bool get wantKeepAlive => true;

  @override
  void onDetached() {}

  @override
  void onHidden() {}

  @override
  void onInactive() {}

  @override
  void onPaused() {}

  @override
  void onResumed() async {
    updateTimeline();
  }
}
