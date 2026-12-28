import 'dart:async';
import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:photo_view/photo_view.dart';
import 'package:video_player/video_player.dart';

import 'package:nothing_gallery/classes/classes.dart';
import 'package:nothing_gallery/model/model.dart';
import 'package:nothing_gallery/pages/pages.dart';
import 'package:provider/provider.dart';

late SharedPref sharedPref;
late StreamController<Event> eventController;
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  PaintingBinding.instance.imageCache.maximumSize = 2500;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 256 << 20;
  sharedPref = await SharedPref.create();
  eventController = StreamController<Event>.broadcast();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
        providers: [
          ChangeNotifierProvider<AlbumInfoList>(create: (_) => AlbumInfoList()),
          ChangeNotifierProvider<AppStatus>(create: (_) => AppStatus()),
          ChangeNotifierProvider<ImageSelection>(
            create: (_) => ImageSelection(),
          )
        ],
        child: Consumer<AppStatus>(
          builder: (context, appStatus, _) => MaterialApp(
              debugShowCheckedModeBanner: false,
              title: 'Nothing Gallery',
              theme: FlexThemeData.dark(
                useMaterial3: true,
                scheme: FlexScheme.hippieBlue,
                darkIsTrueBlack: appStatus.amoledBlack,
              ),
              home: const MainApp()),
        ));
  }
}

class MainApp extends StatefulWidget {
  const MainApp({super.key});

  @override
  State<MainApp> createState() => _MainState();
}

class _MainState extends State<MainApp> {
  bool permissionGranted = false;
  bool permissionChecked = false;
  bool initialized = false;

  @override
  void initState() {
    super.initState();
    checkPermission();
  }

  Future<void> initialize() async {
    await FlutterDisplayMode.setHighRefreshRate();
  }

  Future<void> checkPermission() async {
    await initialize();
    bool permitted = false;
    var androidInfo = await DeviceInfoPlugin().androidInfo;
    final PermissionState ps = await PhotoManager.requestPermissionExtend();

    if (androidInfo.version.sdkInt <= 32) {
      permitted = await Permission.storage.isGranted;
    } else {
      permitted = await Permission.mediaLibrary.request().isGranted &&
          await Permission.photos.request().isGranted &&
          await Permission.videos.request().isGranted;
    }

    if (permitted || ps.isAuth) {
      setState(() {
        permissionChecked = permissionGranted = true;
        WidgetsBinding.instance.addPostFrameCallback((timeStamp) async {
          final appStatus = Provider.of<AppStatus>(context, listen: false);
          appStatus.initialize();
          final intentInfo = await NativeGallery.getInitialIntent();
          final String? action = intentInfo['action'] as String?;
          final String? resolvedPath = intentInfo['resolvedPath'] as String?;
          final String? mimeType = intentInfo['mimeType'] as String?;
          if (action == 'android.intent.action.PICK' ||
              action == 'android.intent.action.GET_CONTENT') {
            appStatus.setPickMode(true);
          }
          if (resolvedPath != null &&
              await File(resolvedPath).exists() &&
              mounted) {
            Navigator.of(context).pushReplacement(MaterialPageRoute(
              builder: (_) => _ExternalIntentViewer(
                filePath: resolvedPath,
                isVideo: (mimeType ?? '').startsWith('video/'),
              ),
            ));
            return;
          }
          await Provider.of<AlbumInfoList>(context, listen: false)
              .refreshAlbums();

          if (mounted) {
            setState(() {
              initialized = true;
            });
          }
        });
      });
    } else {
      setState(() {
        permissionChecked = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (permissionChecked) {
      if (!permissionGranted) {
        // No Permission
        SchedulerBinding.instance.addPostFrameCallback((_) {
          Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(
                builder: (context) => const PermissionCheckPage(),
              ),
              (Route<dynamic> route) => false);
        });
      } else if (initialized) {
        // Permission & loaded
        SchedulerBinding.instance.addPostFrameCallback((_) {
          Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(
            builder: (context) {
              return const HomeWidget();
            },
          ), (Route<dynamic> route) => false);
        });
      }
    }

    return Scaffold(
        body: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
          Padding(
              padding: const EdgeInsets.all(10),
              child: Center(
                  child: SizedBox(
                      height: 150,
                      width: 150,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(300.0),
                        child:
                            const Image(image: AssetImage('assets/icon.png')),
                      ))))
        ]));
  }
}

class _ExternalIntentViewer extends StatefulWidget {
  final String filePath;
  final bool isVideo;

  const _ExternalIntentViewer({
    required this.filePath,
    required this.isVideo,
  });

  @override
  State<_ExternalIntentViewer> createState() => _ExternalIntentViewerState();
}

class _ExternalIntentViewerState extends State<_ExternalIntentViewer> {
  VideoPlayerController? _vc;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    if (widget.isVideo) {
      _vc = VideoPlayerController.file(File(widget.filePath))
        ..initialize().then((_) {
          if (mounted) {
            setState(() => _ready = true);
            _vc?.play();
          }
        });
    }
  }

  @override
  void dispose() {
    _vc?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text(widget.filePath.split('/').last),
      ),
      body: widget.isVideo
          ? (_ready && _vc != null
              ? Center(
                  child: AspectRatio(
                    aspectRatio: _vc!.value.aspectRatio,
                    child: VideoPlayer(_vc!),
                  ),
                )
              : const Center(
                  child: CircularProgressIndicator(color: Colors.white)))
          : PhotoView(
              backgroundDecoration: const BoxDecoration(color: Colors.black),
              imageProvider: FileImage(File(widget.filePath)),
            ),
    );
  }
}
