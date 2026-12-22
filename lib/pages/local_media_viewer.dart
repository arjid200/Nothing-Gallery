import 'dart:io';
import 'package:flutter/material.dart';
import 'package:nothing_gallery/style.dart';
import 'package:photo_view/photo_view.dart';
import 'package:video_player/video_player.dart';

class LocalMediaItem {
  final String id;
  final String filename;
  final String localPath;
  final bool isVideo;

  const LocalMediaItem({
    required this.id,
    required this.filename,
    required this.localPath,
    required this.isVideo,
  });
}

class LocalMediaViewerPage extends StatefulWidget {
  final List<LocalMediaItem> items;
  final int initialIndex;
  final String primaryActionLabel;
  final IconData primaryActionIcon;
  final Future<void> Function(LocalMediaItem item) onPrimaryAction;
  final Future<void> Function(LocalMediaItem item) onDeleteAction;

  const LocalMediaViewerPage({
    super.key,
    required this.items,
    required this.initialIndex,
    required this.primaryActionLabel,
    required this.primaryActionIcon,
    required this.onPrimaryAction,
    required this.onDeleteAction,
  });

  @override
  State<LocalMediaViewerPage> createState() => _LocalMediaViewerPageState();
}

class _LocalMediaViewerPageState extends State<LocalMediaViewerPage> {
  late PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.items[_currentIndex];
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              current.filename,
              style: mainTextStyle(TextStyleType.buttonText),
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              "${_currentIndex + 1} / ${widget.items.length}",
              style: mainTextStyle(TextStyleType.albumTitle2)
                  .copyWith(color: Colors.white54),
            ),
          ],
        ),
      ),
      body: PageView.builder(
        controller: _pageController,
        itemCount: widget.items.length,
        onPageChanged: (i) => setState(() => _currentIndex = i),
        itemBuilder: (ctx, i) {
          final item = widget.items[i];
          if (item.isVideo) {
            return _LocalVideoTile(path: item.localPath);
          }
          return PhotoView(
            backgroundDecoration: const BoxDecoration(color: Colors.black),
            imageProvider: FileImage(File(item.localPath)),
            minScale: PhotoViewComputedScale.contained,
            errorBuilder: (_, __, ___) => const Center(
              child: Icon(Icons.broken_image, color: Colors.white54, size: 60),
            ),
          );
        },
      ),
      bottomNavigationBar: Container(
        color: const Color.fromRGBO(24, 28, 30, 1),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
        child: SafeArea(
          top: false,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              TextButton.icon(
                onPressed: () async {
                  Navigator.pop(context);
                  await widget.onPrimaryAction(current);
                },
                icon: Icon(widget.primaryActionIcon, color: Colors.white),
                label: Text(widget.primaryActionLabel,
                    style: mainTextStyle(TextStyleType.buttonText)),
              ),
              TextButton.icon(
                onPressed: () async {
                  Navigator.pop(context);
                  await widget.onDeleteAction(current);
                },
                icon: const Icon(Icons.delete_forever, color: Colors.redAccent),
                label: const Text(
                  "DELETE",
                  style: TextStyle(color: Colors.redAccent),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LocalVideoTile extends StatefulWidget {
  final String path;
  const _LocalVideoTile({required this.path});

  @override
  State<_LocalVideoTile> createState() => _LocalVideoTileState();
}

class _LocalVideoTileState extends State<_LocalVideoTile> {
  late VideoPlayerController _controller;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.file(File(widget.path))
      ..initialize().then((_) {
        if (mounted) {
          setState(() => _ready = true);
          _controller.play();
        }
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Center(
          child: CircularProgressIndicator(color: Colors.white));
    }
    return GestureDetector(
      onTap: () {
        setState(() {
          if (_controller.value.isPlaying) {
            _controller.pause();
          } else {
            _controller.play();
          }
        });
      },
      child: Stack(
        alignment: Alignment.center,
        children: [
          AspectRatio(
            aspectRatio: _controller.value.aspectRatio,
            child: VideoPlayer(_controller),
          ),
          if (!_controller.value.isPlaying)
            const Icon(Icons.play_circle_filled,
                color: Colors.white70, size: 64),
        ],
      ),
    );
  }
}
