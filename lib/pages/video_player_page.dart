// ignore: file_names
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:audio_video_progress_bar/audio_video_progress_bar.dart';
import 'package:flutter/services.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:nothing_gallery/classes/classes.dart';
import 'package:nothing_gallery/components/components.dart';
import 'package:nothing_gallery/constants/constants.dart';
import 'package:nothing_gallery/main.dart';
import 'package:nothing_gallery/model/model.dart';
import 'package:nothing_gallery/pages/pages.dart';
import 'package:nothing_gallery/util/util.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';

import 'package:nothing_gallery/style.dart';

class VideoPlayerPageWidget extends StatefulWidget {
  final AssetEntity video;

  const VideoPlayerPageWidget({super.key, required this.video});

  @override
  State createState() => _VideoPlayerPageWidgetState();
}

class _VideoPlayerPageWidgetState extends State<VideoPlayerPageWidget> {
  late VideoPlayerController _controller;
  File? _videoFile;
  bool decorationVisible = true;
  bool initialized = false;
  bool isLooping = false;
  bool isMuted = false;
  bool isScreenLocked = false;
  bool fillScreen = false;
  double playbackSpeed = 1.0;
  double _dimOverlay = 0.0; // 0..0.75 brightness gesture dim
  double _volume = 1.0;
  String? _seekIndicatorText;
  Timer? _seekIndicatorTimer;
  late Duration progress;
  Timer? progressBarTimer;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    loadVideo();
  }

  @override
  dispose() {
    progressBarTimer?.cancel();
    _seekIndicatorTimer?.cancel();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);
    if (initialized) {
      _controller.dispose();
    }
    toggleStatusBar(true);
    super.dispose();
  }

  Future<void> loadVideo() async {
    File? videoFile = await widget.video.file.then((value) {
      if (value == null) {
        if (mounted && Navigator.canPop(context)) Navigator.pop(context);
        return null;
      } else {
        return value;
      }
    });

    if (videoFile == null) return;
    _videoFile = videoFile;

    _controller = VideoPlayerController.file(videoFile)
      ..initialize().then((_) {
        if (!mounted) return;
        progress = _controller.value.position;
        int interval = 250;

        progressBarTimer =
            Timer.periodic(Duration(milliseconds: interval), (Timer t) {
          if (mounted && _controller.value.isPlaying) {
            setState(() {
              progress = _controller.value.position;
            });
          }
        });

        setState(() {
          initialized = true;
        });
      });
  }

  void toggleStatusBar(bool show) {
    if (show) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
  }

  void _showSeekFeedback(String text) {
    _seekIndicatorTimer?.cancel();
    setState(() => _seekIndicatorText = text);
    _seekIndicatorTimer = Timer(const Duration(milliseconds: 800), () {
      if (mounted) setState(() => _seekIndicatorText = null);
    });
  }

  Future<void> _seekBy(int seconds) async {
    if (!initialized) return;
    final curr = _controller.value.position;
    final dur = _controller.value.duration;
    var target = curr + Duration(seconds: seconds);
    if (target < Duration.zero) target = Duration.zero;
    if (target > dur) target = dur;
    await _controller.seekTo(target);
    setState(() => progress = target);
    _showSeekFeedback(seconds > 0 ? "+${seconds}s" : "${seconds}s");
  }

  Future<void> _grabFrame() async {
    if (!initialized || _videoFile == null) return;
    final posMs = _controller.value.position.inMilliseconds;
    final parentDir = _videoFile!.parent.path;
    final destPath =
        '$parentDir/Frame_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final ok =
        await NativeGallery.grabVideoFrame(_videoFile!.path, posMs, destPath);
    if (ok) {
      eventController.sink.add(Event(EventType.assetMoved, []));
      Fluttertoast.showToast(msg: "Frame saved to album");
    } else {
      Fluttertoast.showToast(msg: "Failed to grab frame");
    }
  }

  void _cycleSpeed() {
    const speeds = [0.5, 1.0, 1.25, 1.5, 2.0];
    final nextIdx = (speeds.indexOf(playbackSpeed) + 1) % speeds.length;
    setState(() => playbackSpeed = speeds[nextIdx]);
    _controller.setPlaybackSpeed(playbackSpeed);
  }

  Widget videoPlayerWrapper(Widget child) {
    return WillPopScope(
        onWillPop: () async {
          if (Navigator.canPop(context)) Navigator.pop(context);
          return true;
        },
        child: GestureDetector(
            onTap: () {
              if (isScreenLocked) return;
              setState(() {
                decorationVisible = !decorationVisible;
                toggleStatusBar(decorationVisible);
              });
            },
            onDoubleTapDown: (details) {
              if (isScreenLocked || !initialized) return;
              final w = MediaQuery.of(context).size.width;
              if (details.globalPosition.dx < w * 0.4) {
                _seekBy(-10);
              } else if (details.globalPosition.dx > w * 0.6) {
                _seekBy(10);
              }
            },
            onVerticalDragUpdate: (details) {
              if (isScreenLocked || !initialized) return;
              final w = MediaQuery.of(context).size.width;
              final delta = -details.delta.dy / 300.0;
              if (details.globalPosition.dx < w / 2) {
                setState(() {
                  _dimOverlay = (_dimOverlay - delta).clamp(0.0, 0.75);
                });
                _showSeekFeedback(
                    "Brightness ${((1 - _dimOverlay / 0.75) * 100).round()}%");
              } else {
                _volume = (_volume + delta).clamp(0.0, 1.0);
                _controller.setVolume(_volume);
                isMuted = _volume == 0.0;
                _showSeekFeedback("Volume ${(_volume * 100).round()}%");
              }
            },
            child: child));
  }

  @override
  Widget build(BuildContext context) {
    if (!initialized) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: SpinKitFadingFour(
            color: Colors.white,
            size: 50.0,
          ),
        ),
      );
    }

    var height = MediaQuery.of(context).viewPadding.top;
    var bottom = MediaQuery.of(context).viewPadding.bottom;

    return Scaffold(
      backgroundColor: Colors.black,
      body: videoPlayerWrapper(Stack(
        alignment: Alignment.center,
        children: [
          Center(
            child: fillScreen
                ? SizedBox.expand(
                    child: FittedBox(
                      fit: BoxFit.cover,
                      child: SizedBox(
                        width: _controller.value.size.width,
                        height: _controller.value.size.height,
                        child: VideoPlayer(_controller),
                      ),
                    ),
                  )
                : AspectRatio(
                    aspectRatio: _controller.value.aspectRatio,
                    child: VideoPlayer(_controller),
                  ),
          ),
          if (_dimOverlay > 0)
            IgnorePointer(
              child: Container(color: Colors.black.withOpacity(_dimOverlay)),
            ),
          if (_seekIndicatorText != null)
            IgnorePointer(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.black87,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white24),
                ),
                child: Text(
                  _seekIndicatorText!,
                  style: mainTextStyle(TextStyleType.pageTitle),
                ),
              ),
            ),
          if (isScreenLocked)
            Positioned(
              top: height + 16,
              right: 16,
              child: IconButton(
                style: IconButton.styleFrom(backgroundColor: Colors.black54),
                icon: const Icon(Icons.lock_rounded, color: nothingRed),
                onPressed: () => setState(() => isScreenLocked = false),
              ),
            )
          else
            AnimatedOpacity(
              opacity: decorationVisible ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 250),
              child: IgnorePointer(
                ignoring: !decorationVisible,
                child: Column(
                  children: [
                    Container(
                      height: height,
                      color: const Color.fromARGB(160, 0, 0, 0),
                    ),
                    Container(
                      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                      color: const Color.fromARGB(160, 0, 0, 0),
                      child: Row(
                        children: [
                          IconButton(
                              onPressed: () {
                                if (Navigator.canPop(context)) {
                                  Navigator.pop(context);
                                }
                              },
                              icon: const Icon(Icons.arrow_back)),
                          const Spacer(),
                          TextButton(
                            onPressed: _cycleSpeed,
                            child: Text(
                              "${playbackSpeed}x",
                              style: mainTextStyle(TextStyleType.buttonText)
                                  .copyWith(fontWeight: FontWeight.bold),
                            ),
                          ),
                          IconButton(
                            tooltip: "Frame Grab",
                            icon: const Icon(Icons.camera_alt_outlined,
                                color: Colors.white70, size: 20),
                            onPressed: _grabFrame,
                          ),
                          if (_videoFile != null)
                            IconButton(
                              tooltip: "Trim / Mute",
                              icon: const Icon(Icons.content_cut_rounded,
                                  color: Colors.white70, size: 20),
                              onPressed: () async {
                                _controller.pause();
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => VideoTrimmerPage(
                                      video: widget.video,
                                      videoFile: _videoFile!,
                                    ),
                                  ),
                                );
                              },
                            ),
                          IconButton(
                            tooltip: isLooping ? "Looping On" : "Loop Video",
                            icon: Icon(
                              Icons.loop_rounded,
                              color: isLooping ? nothingRed : Colors.white70,
                              size: 20,
                            ),
                            onPressed: () {
                              setState(() => isLooping = !isLooping);
                              _controller.setLooping(isLooping);
                            },
                          ),
                          IconButton(
                            tooltip: "Share",
                            icon: const Icon(Icons.share,
                                color: Colors.white70, size: 20),
                            onPressed: () => shareFiles([widget.video]),
                          ),
                          IconButton(
                            tooltip: "Delete",
                            icon: const Icon(Icons.delete_outline,
                                color: Colors.white70, size: 20),
                            onPressed: () async {
                              bool useTrash =
                                  sharedPref.get(SharedPrefKeys.useTrashBin);
                              final deleted =
                                  await confirmDelete([widget.video], useTrash);
                              if (deleted.isNotEmpty && mounted) {
                                Provider.of<AppStatus>(context, listen: false)
                                    .removeFavorite(deleted);
                                Navigator.pop(context);
                              }
                            },
                          ),
                          IconButton(
                            tooltip: "Details & EXIF",
                            icon: const Icon(Icons.info_outline_rounded,
                                color: Colors.white70, size: 20),
                            onPressed: () =>
                                showExifDetailsSheet(context, widget.video),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    // Center Transport Controls
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.replay_10_rounded,
                              size: 36, color: Colors.white70),
                          onPressed: () => _seekBy(-10),
                        ),
                        const SizedBox(width: 24),
                        IconButton(
                          splashColor: Colors.transparent,
                          highlightColor: Colors.transparent,
                          iconSize: 64,
                          icon: Icon(
                            _controller.value.isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color: Colors.white,
                          ),
                          onPressed: () {
                            setState(() {
                              if (_controller.value.isPlaying) {
                                _controller.pause();
                              } else {
                                if (_controller.value.position >=
                                    _controller.value.duration) {
                                  _controller.seekTo(Duration.zero);
                                }
                                _controller.play();
                              }
                            });
                          },
                        ),
                        const SizedBox(width: 24),
                        IconButton(
                          icon: const Icon(Icons.forward_10_rounded,
                              size: 36, color: Colors.white70),
                          onPressed: () => _seekBy(10),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                      color: const Color.fromARGB(160, 0, 0, 0),
                      child: Column(
                        children: [
                          ProgressBar(
                            progress: progress,
                            total: _controller.value.duration,
                            progressBarColor: nothingRed,
                            baseBarColor: Colors.white.withOpacity(0.24),
                            bufferedBarColor: Colors.white.withOpacity(0.24),
                            thumbColor: Colors.white,
                            barHeight: 3.0,
                            thumbRadius: 6.0,
                            timeLabelTextStyle: mainTextStyle(
                                TextStyleType.videoPlayerDuration),
                            onSeek: (duration) {
                              _controller.seekTo(duration);
                              setState(() => progress = duration);
                            },
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton(
                                icon: Icon(
                                  isMuted
                                      ? Icons.volume_off_rounded
                                      : Icons.volume_up_rounded,
                                  color: Colors.white70,
                                  size: 20,
                                ),
                                onPressed: () {
                                  setState(() {
                                    isMuted = !isMuted;
                                    _controller.setVolume(isMuted ? 0.0 : _volume);
                                  });
                                },
                              ),
                              IconButton(
                                icon: Icon(
                                  fillScreen
                                      ? Icons.fit_screen_rounded
                                      : Icons.aspect_ratio_rounded,
                                  color: Colors.white70,
                                  size: 20,
                                ),
                                onPressed: () =>
                                    setState(() => fillScreen = !fillScreen),
                              ),
                              IconButton(
                                icon: const Icon(Icons.lock_open_rounded,
                                    color: Colors.white70, size: 20),
                                onPressed: () =>
                                    setState(() => isScreenLocked = true),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Container(
                      height: bottom,
                      color: const Color.fromARGB(160, 0, 0, 0),
                    ),
                  ],
                ),
              ),
            ),
        ],
      )),
    );
  }
}
