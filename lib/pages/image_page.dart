// ignore: file_names
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';

import 'package:nothing_gallery/main.dart';
import 'package:nothing_gallery/style.dart';
import 'package:nothing_gallery/components/components.dart';
import 'package:nothing_gallery/constants/constants.dart';
import 'package:nothing_gallery/util/util.dart';

class ImagePageWidget extends StatefulWidget {
  final int index;
  final int imageTotal;
  final PageController pageController;
  final List<AssetEntity> images;
  final bool favoritesPage;

  ImagePageWidget(
      {super.key,
      required this.images,
      required this.imageTotal,
      required this.index,
      required this.favoritesPage})
      : pageController = PageController(initialPage: index);

  @override
  State createState() => _ImagePageWidgetState();
}

class _ImagePageWidgetState extends State<ImagePageWidget>
    with SingleTickerProviderStateMixin {
  int index = 0;
  int imageTotal = 0;
  List<AssetEntity> images = [];
  bool decorationVisible = true;
  bool _isSlideshow = false;
  int _quarterTurns = 0;
  double _dragOffsetY = 0.0;
  Timer? _slideshowTimer;

  late AnimationController animationController;
  late Animation fadeAnimation;
  StreamSubscription? eventSubscription;

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(
        const SystemUiOverlayStyle(statusBarColor: Colors.transparent));
    index = widget.index;
    imageTotal = widget.imageTotal;
    images = [...widget.images];

    animationController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
    fadeAnimation = Tween(begin: 0, end: 1).animate(animationController);

    eventSubscription =
        eventController.stream.asBroadcastStream().listen((event) {
      switch (validateEventType(event)) {
        case EventType.favoriteRemoved:
          if (widget.favoritesPage && images.isNotEmpty) {
            images.removeAt(index);
            if (index >= images.length && index > 0) {
              index--;
            }
            imageTotal = images.length;
            setState(() {});
          }
          break;
        case EventType.assetMoved:
        case EventType.assetDeleted:
          if (images.isNotEmpty) {
            images.removeAt(index);
            if (index >= images.length && index > 0) {
              index--;
            }
            imageTotal = images.length;
            setState(() {});
          }
          break;
        default:
      }
    });
  }

  void toggleStatusBar(bool show) {
    if (show) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
  }

  void _toggleSlideshow() {
    if (_isSlideshow) {
      _slideshowTimer?.cancel();
      setState(() => _isSlideshow = false);
    } else {
      setState(() {
        _isSlideshow = true;
        decorationVisible = false;
      });
      toggleStatusBar(false);
      _slideshowTimer = Timer.periodic(const Duration(seconds: 3), (_) {
        if (!mounted || images.isEmpty) return;
        final nextPage = (index + 1) % images.length;
        widget.pageController.animateToPage(
          nextPage,
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeInOut,
        );
      });
    }
  }

  @override
  void dispose() {
    _slideshowTimer?.cancel();
    animationController.dispose();
    eventSubscription?.cancel();
    toggleStatusBar(true);
    super.dispose();
  }

  PhotoViewGalleryPageOptions _buildItem(BuildContext context, int index) {
    Size orientatedSize = images[index].orientatedSize;
    final double w = orientatedSize.width <= 0 ? 1080 : orientatedSize.width;
    final double h = orientatedSize.height <= 0 ? 1920 : orientatedSize.height;
    return PhotoViewGalleryPageOptions(
        minScale: min(MediaQuery.of(context).size.width / w,
            MediaQuery.of(context).size.height / h),
        imageProvider: AssetEntityImage(images[index], isOriginal: true,
            loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return AssetEntityImage(images[index], isOriginal: false);
        }).image);
  }

  Widget imagePageWrapper(Widget child) {
    final double dragProgress = (_dragOffsetY / 240.0).clamp(0.0, 1.0);
    return Scaffold(
        backgroundColor: Colors.black.withOpacity(1.0 - (dragProgress * 0.65)),
        body: WillPopScope(
            onWillPop: () async {
              if (Navigator.canPop(context)) Navigator.pop(context);
              return true;
            },
            child: GestureDetector(
                onVerticalDragUpdate: (details) {
                  if (details.delta.dy > 0 || _dragOffsetY > 0) {
                    setState(() {
                      _dragOffsetY = (_dragOffsetY + details.delta.dy)
                          .clamp(0.0, 320.0);
                    });
                  }
                },
                onVerticalDragEnd: (details) {
                  final v = details.primaryVelocity ?? 0;
                  if ((v < -280 && _dragOffsetY < 20) && images.isNotEmpty) {
                    setState(() => _dragOffsetY = 0.0);
                    showExifDetailsSheet(context, images[index]);
                  } else if (_dragOffsetY > 110 || v > 420) {
                    if (Navigator.canPop(context)) Navigator.pop(context);
                  } else {
                    setState(() => _dragOffsetY = 0.0);
                  }
                },
                onTap: () => setState(() {
                      if (_isSlideshow) {
                        _toggleSlideshow();
                      } else {
                        decorationVisible = !decorationVisible;
                        toggleStatusBar(decorationVisible);
                      }
                    }),
                child: Transform.translate(
                  offset: Offset(0, _dragOffsetY),
                  child: Transform.scale(
                    scale: 1.0 - (dragProgress * 0.16),
                    child: child,
                  ),
                ))));
  }

  @override
  Widget build(BuildContext context) {
    var height = MediaQuery.of(context).viewPadding.top;
    var bottom = MediaQuery.of(context).viewPadding.bottom;

    if (images.isEmpty) {
      Future.microtask(() {
        if (mounted && Navigator.canPop(context)) Navigator.pop(context);
      });
      return Container();
    } else {
      final current = images[index];
      final dateStr =
          DateFormat('MMM d, yyyy • h:mm a').format(current.createDateTime);
      final isGif = (current.title ?? '').toLowerCase().endsWith('.gif');

      return imagePageWrapper(Stack(children: <Widget>[
        Hero(
          tag: current.id,
          child: RotatedBox(
            quarterTurns: _quarterTurns,
            child: PhotoViewGallery.builder(
              pageController: widget.pageController,
              loadingBuilder: (context, event) {
                return Image(
                    fit: BoxFit.contain,
                    image: AssetEntityImageProvider(
                      current,
                      isOriginal: false,
                    ));
              },
              allowImplicitScrolling: true,
              itemCount: imageTotal,
              builder: _buildItem,
              onPageChanged: (newIdx) => setState(() {
                index = newIdx;
                _quarterTurns = 0;
              }),
            ),
          ),
        ),
        AnimatedOpacity(
            opacity: decorationVisible ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 250),
            child: IgnorePointer(
              ignoring: !decorationVisible,
              child: Column(
                children: [
                  Container(
                    height: height,
                    color: const Color.fromARGB(150, 0, 0, 0),
                  ),
                  Container(
                    padding: const EdgeInsets.fromLTRB(8, 6, 8, 12),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.00, 0.4, 1],
                        colors: [
                          Color.fromARGB(170, 0, 0, 0),
                          Color.fromARGB(130, 0, 0, 0),
                          Colors.transparent,
                        ],
                      ),
                    ),
                    child: Row(
                      children: [
                        IconButton(
                            onPressed: () {
                              if (Navigator.canPop(context)) {
                                Navigator.pop(context);
                              }
                            },
                            icon: const Icon(Icons.arrow_back)),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    dateStr,
                                    style: mainTextStyle(
                                            TextStyleType.buttonText)
                                        .copyWith(fontWeight: FontWeight.bold),
                                  ),
                                  if (isGif) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: nothingRed,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: const Text(
                                        "GIF",
                                        style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              Text(
                                "${index + 1}/$imageTotal • ${current.width}×${current.height}",
                                style: mainTextStyle(TextStyleType.albumTitle2)
                                    .copyWith(color: Colors.white60),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: "Rotate View",
                          onPressed: () {
                            setState(() =>
                                _quarterTurns = (_quarterTurns + 1) % 4);
                          },
                          icon: const Icon(Icons.rotate_90_degrees_cw_rounded,
                              size: 20),
                        ),
                        IconButton(
                          tooltip: "Slideshow",
                          onPressed: _toggleSlideshow,
                          icon: Icon(
                            _isSlideshow
                                ? Icons.pause_circle_outline_rounded
                                : Icons.slideshow_rounded,
                            size: 22,
                            color: _isSlideshow ? nothingRed : Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.00, 1],
                        colors: [
                          Colors.transparent,
                          Color.fromARGB(170, 0, 0, 0),
                        ],
                      ),
                    ),
                    child: SingleItemBottomMenu(
                      asset: current,
                      popOnDelete: false,
                      parentContext: context,
                      favoritesPage: widget.favoritesPage,
                    ),
                  ),
                  SizedBox(
                    height: bottom,
                  )
                ],
              ),
            ))
      ]));
    }
  }
}
