import 'dart:io';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:nothing_gallery/classes/classes.dart';
import 'package:nothing_gallery/constants/constants.dart';
import 'package:nothing_gallery/main.dart';
import 'package:nothing_gallery/style.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:video_player/video_player.dart';

class VideoTrimmerPage extends StatefulWidget {
  final AssetEntity video;
  final File videoFile;

  const VideoTrimmerPage({
    super.key,
    required this.video,
    required this.videoFile,
  });

  @override
  State<VideoTrimmerPage> createState() => _VideoTrimmerPageState();
}

class _VideoTrimmerPageState extends State<VideoTrimmerPage> {
  late VideoPlayerController _controller;
  bool _initialized = false;
  bool _saving = false;
  bool _muteAudio = false;
  double _startMs = 0;
  double _endMs = 1000;
  double _durationMs = 1000;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.file(widget.videoFile)
      ..initialize().then((_) {
        if (!mounted) return;
        final total = _controller.value.duration.inMilliseconds.toDouble();
        setState(() {
          _durationMs = total > 0 ? total : 1000;
          _startMs = 0;
          _endMs = _durationMs;
          _initialized = true;
        });
        _controller.play();
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _fmt(double ms) {
    final d = Duration(milliseconds: ms.round());
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _exportTrimmed() async {
    if (_saving) return;
    setState(() => _saving = true);

    final String parentDir = widget.videoFile.parent.path;
    final String baseName = widget.videoFile.path
        .split(Platform.pathSeparator)
        .last
        .replaceAll(RegExp(r'\.[^.]+$'), '');
    final String destPath =
        '$parentDir/${baseName}_trim_${DateTime.now().millisecondsSinceEpoch}.mp4';

    final ok = await NativeGallery.trimVideo(
      path: widget.videoFile.path,
      startMs: _startMs.round(),
      endMs: _endMs.round(),
      muteAudio: _muteAudio,
      destPath: destPath,
    );

    if (mounted) setState(() => _saving = false);

    if (ok) {
      eventController.sink.add(Event(EventType.assetMoved, []));
      Fluttertoast.showToast(msg: "Saved trimmed video");
      if (mounted) Navigator.pop(context, destPath);
    } else {
      Fluttertoast.showToast(msg: "Failed to trim video");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text("TRIM & MUTE", style: mainTextStyle(TextStyleType.gridPageTitle)),
        actions: [
          TextButton(
            onPressed: _initialized && !_saving ? _exportTrimmed : null,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: nothingRed),
                  )
                : Text(
                    "EXPORT",
                    style: mainTextStyle(TextStyleType.buttonText).copyWith(
                      color: nothingRed,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
        ],
      ),
      body: !_initialized
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : Column(
              children: [
                Expanded(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: _controller.value.aspectRatio,
                      child: VideoPlayer(_controller),
                    ),
                  ),
                ),
                Container(
                  color: const Color.fromRGBO(18, 20, 22, 1),
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "START: ${_fmt(_startMs)}",
                              style: mainTextStyle(TextStyleType.buttonText),
                            ),
                            Text(
                              "LENGTH: ${_fmt(_endMs - _startMs)}",
                              style: mainTextStyle(TextStyleType.buttonText)
                                  .copyWith(color: nothingRed),
                            ),
                            Text(
                              "END: ${_fmt(_endMs)}",
                              style: mainTextStyle(TextStyleType.buttonText),
                            ),
                          ],
                        ),
                        RangeSlider(
                          values: RangeValues(_startMs, _endMs),
                          min: 0,
                          max: _durationMs,
                          activeColor: nothingRed,
                          inactiveColor: Colors.white24,
                          onChanged: (vals) {
                            if (vals.end - vals.start < 500) return;
                            setState(() {
                              _startMs = vals.start;
                              _endMs = vals.end;
                            });
                            _controller.seekTo(
                                Duration(milliseconds: vals.start.round()));
                          },
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                              icon: Icon(
                                _controller.value.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 32,
                              ),
                              onPressed: () {
                                setState(() {
                                  if (_controller.value.isPlaying) {
                                    _controller.pause();
                                  } else {
                                    _controller.play();
                                  }
                                });
                              },
                            ),
                            Row(
                              children: [
                                Icon(
                                  _muteAudio
                                      ? Icons.volume_off_rounded
                                      : Icons.volume_up_rounded,
                                  color: _muteAudio
                                      ? nothingRed
                                      : Colors.white70,
                                ),
                                const SizedBox(width: 8),
                                Text("MUTE AUDIO",
                                    style: mainTextStyle(
                                        TextStyleType.buttonText)),
                                Switch(
                                  value: _muteAudio,
                                  activeColor: nothingRed,
                                  onChanged: (v) {
                                    setState(() => _muteAudio = v);
                                    _controller.setVolume(v ? 0.0 : 1.0);
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
