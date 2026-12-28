import 'dart:async';
import 'package:flutter/material.dart';
import 'package:nothing_gallery/components/motion_kit.dart';
import 'package:nothing_gallery/style.dart';
import 'package:photo_manager/photo_manager.dart';

class StoryPlayerPage extends StatefulWidget {
  final List<AssetEntity> items;

  const StoryPlayerPage({super.key, required this.items});

  @override
  State<StoryPlayerPage> createState() => _StoryPlayerPageState();
}

class _StoryPlayerPageState extends State<StoryPlayerPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _progressCtrl;
  int _index = 0;
  bool _paused = false;

  @override
  void initState() {
    super.initState();
    _progressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _next();
        }
      });
    _progressCtrl.forward();
  }

  void _next() {
    if (!mounted) return;
    if (_index + 1 < widget.items.length) {
      setState(() => _index++);
      _progressCtrl.forward(from: 0);
    } else {
      Navigator.pop(context);
    }
  }

  void _prev() {
    if (!mounted) return;
    if (_index > 0) {
      setState(() => _index--);
      _progressCtrl.forward(from: 0);
    } else {
      _progressCtrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _progressCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.items[_index];
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onLongPressStart: (_) {
          _paused = true;
          _progressCtrl.stop();
        },
        onLongPressEnd: (_) {
          _paused = false;
          _progressCtrl.forward();
        },
        onTapUp: (d) {
          final w = MediaQuery.of(context).size.width;
          if (d.globalPosition.dx < w * 0.35) {
            _prev();
          } else {
            _next();
          }
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Ken Burns Animated Motion Photo Frame
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 550),
              transitionBuilder: (child, anim) =>
                  FadeTransition(opacity: anim, child: child),
              child: AnimatedBuilder(
                key: ValueKey(current.id),
                animation: _progressCtrl,
                builder: (_, child) {
                  final t = _progressCtrl.value;
                  final scale = 1.0 + (t * 0.14);
                  final dx = (_index.isEven ? 1 : -1) * (t - 0.5) * 18.0;
                  return Transform.translate(
                    offset: Offset(dx, 0),
                    child: Transform.scale(scale: scale, child: child),
                  );
                },
                child: Image(
                  image: AssetEntityImageProvider(
                    current,
                    isOriginal: false,
                    thumbnailSize: const ThumbnailSize(1440, 1440),
                  ),
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                ),
              ),
            ),
            // Story progress bars
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                    child: AnimatedBuilder(
                      animation: _progressCtrl,
                      builder: (_, __) => Row(
                        children: List.generate(widget.items.length, (i) {
                          double v = 0;
                          if (i < _index) v = 1;
                          if (i == _index) v = _progressCtrl.value;
                          return Expanded(
                            child: Container(
                              height: 3,
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              decoration: BoxDecoration(
                                color: Colors.white24,
                                borderRadius: BorderRadius.circular(2),
                              ),
                              child: FractionallySizedBox(
                                alignment: Alignment.centerLeft,
                                widthFactor: v.clamp(0.0, 1.0),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: i == _index ? nothingRed : Colors.white,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        Text(
                          current.title ?? 'STORY',
                          style: mainTextStyle(TextStyleType.buttonText),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.white),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
