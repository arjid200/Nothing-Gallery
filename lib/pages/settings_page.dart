import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:nothing_gallery/style.dart';
import 'package:nothing_gallery/main.dart';
import 'package:nothing_gallery/pages/pages.dart';
import 'package:nothing_gallery/components/components.dart';
import 'package:nothing_gallery/constants/constants.dart';
import 'package:nothing_gallery/classes/classes.dart';
import 'package:nothing_gallery/util/util.dart';
import 'package:nothing_gallery/model/model.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State createState() => _SettingsState();
}

class _SettingsState extends State<SettingsPage> {
  bool initialIsTimeline = false;
  bool pinShortcuts = false;
  bool useTrashBin = true;
  int numAlbumCol = 2;
  double rowHeight = 50;
  String version = "";
  String cacheSizeLabel = "...";

  @override
  void initState() {
    super.initState();
    getInfo();
  }

  Widget switchRow(double height, String text, Function onSwitch, bool value) {
    return SizedBox(
        height: height,
        child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 12, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    text,
                    style: mainTextStyle(TextStyleType.settingsMenu),
                  ),
                ),
                Switch(
                    activeColor: nothingRed,
                    activeTrackColor: Colors.white,
                    value: value,
                    onChanged: (onChanged) {
                      onSwitch(onChanged);
                    }),
              ],
            )));
  }

  Widget inkwellRow(String text, Function onTap, {String? trailingText}) {
    return InkWell(
        onTap: () async {
          await onTap();
        },
        child: SizedBox(
            height: rowHeight,
            child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 12, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        text,
                        style: mainTextStyle(TextStyleType.settingsMenu),
                      ),
                    ),
                    if (trailingText != null) ...[
                      Text(
                        trailingText,
                        style: mainTextStyle(TextStyleType.settingsFineText),
                      ),
                      const SizedBox(width: 8),
                    ],
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 18,
                    )
                  ],
                ))));
  }

  void getInfo() async {
    initialIsTimeline = sharedPref.get(SharedPrefKeys.initialScreen) ==
        InitialScreen.timeline.tabIndex;
    pinShortcuts = sharedPref.get(SharedPrefKeys.pinShortcuts);
    numAlbumCol = sharedPref.get(SharedPrefKeys.albumsColCount);
    useTrashBin = sharedPref.get(SharedPrefKeys.useTrashBin);
    setState(() {});

    PackageInfo.fromPlatform().then((PackageInfo packageInfo) {
      if (mounted) {
        setState(() {
          version = "v${packageInfo.version}";
        });
      }
    });

    final bytes = await NativeGallery.getCacheSize();
    if (mounted) {
      setState(() {
        cacheSizeLabel =
            "${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB";
      });
    }
  }

  Widget uiInitialScreen() {
    return switchRow(rowHeight, 'Show Timeline on Start', (onChanged) {
      sharedPref.set(
          SharedPrefKeys.initialScreen,
          onChanged
              ? InitialScreen.timeline.tabIndex
              : InitialScreen.albums.tabIndex);
      setState(() {
        initialIsTimeline = onChanged;
      });
    }, initialIsTimeline);
  }

  Widget pinButtons() {
    return switchRow(rowHeight, "Pin Favorites/Videos to Top", (onChanged) {
      sharedPref.set(SharedPrefKeys.pinShortcuts, onChanged);
      eventController.sink.add(Event(EventType.settingsChanged, null));

      setState(() {
        pinShortcuts = onChanged;
      });
    }, pinShortcuts);
  }

  Widget albumColumnCount() {
    return switchRow(rowHeight, 'Use 3 Columns For Albums', (onChanged) {
      setState(() {
        numAlbumCol = onChanged ? 3 : 2;
      });

      sharedPref.set(SharedPrefKeys.albumsColCount, numAlbumCol);
      eventController.sink.add(Event(EventType.settingsChanged, null));
    }, numAlbumCol == 3);
  }

  Widget showHiddenAlbums() {
    return inkwellRow("Show Hidden Albums", () async {
      showDialog(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
                scrollable: true,
                contentPadding: const EdgeInsets.all(20),
                title: Text('Hidden Albums',
                    style: mainTextStyle(TextStyleType.alertTitle)),
                shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(20.0))),
                content: SizedBox(
                    width: double.maxFinite,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                            child: Consumer<AppStatus>(
                                builder: (context, appStatus, child) {
                              List<String> hiddenAlbums =
                                  appStatus.hiddenAblums;

                              if (hiddenAlbums.isEmpty) {
                                return Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 10),
                                    child: Text(
                                      "You have no hidden albums.",
                                      style: mainTextStyle(TextStyleType
                                          .settingsPageDescription),
                                    ));
                              }

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: Provider.of<AlbumInfoList>(context,
                                        listen: false)
                                    .albums
                                    .where((album) => hiddenAlbums
                                        .contains(album.pathEntity.id))
                                    .map((album) => Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                album.pathEntity.name
                                                    .toUpperCase(),
                                                style: mainTextStyle(
                                                    TextStyleType
                                                        .settingsPageDescription),
                                              ),
                                            ),
                                            IconButton(
                                                onPressed: () {
                                                  appStatus.removeHiddenAlbum(
                                                      [album.pathEntity.id]);
                                                },
                                                icon: const Icon(Icons.close))
                                          ],
                                        ))
                                    .toList(),
                              );
                            })),
                        const SizedBox(height: 10)
                      ],
                    )));
          });
    });
  }

  Widget excludeTimelineFolders() {
    return inkwellRow("Exclude Folders from Timeline", () async {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          backgroundColor: const Color.fromRGBO(24, 28, 30, 1),
          title: Text("Timeline Exclusions",
              style: mainTextStyle(TextStyleType.alertTitle)),
          content: Consumer2<AppStatus, AlbumInfoList>(
            builder: (_, appStatus, albumInfoList, __) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: albumInfoList.albums.map((album) {
                  final excluded = appStatus.excludedTimelineAlbums
                      .contains(album.pathEntity.id);
                  return CheckboxListTile(
                    value: excluded,
                    activeColor: nothingRed,
                    title: Text(album.pathEntity.name,
                        style: const TextStyle(color: Colors.white)),
                    onChanged: (_) => appStatus
                        .toggleExcludedTimelineAlbum(album.pathEntity.id),
                  );
                }).toList(),
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text("DONE", style: mainTextStyle(TextStyleType.buttonText)),
            ),
          ],
        ),
      );
    });
  }

  Widget setCustomSort() {
    return inkwellRow("Set Custom Album Order", () async {
      openSortingPage(context);
    });
  }

  Widget removeCustomThumbnails() {
    return inkwellRow("Remove Custom Thumbnails", () async {
      showDialog(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
                scrollable: true,
                contentPadding: const EdgeInsets.all(20),
                title: Text('Thumbnails',
                    style: mainTextStyle(TextStyleType.alertTitle)),
                shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(20.0))),
                content: SizedBox(
                    width: double.maxFinite,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                            child: Consumer<AppStatus>(
                                builder: (context, appStatus, child) {
                              List<String> customThumbnails =
                                  appStatus.customThumbnails.keys.toList();
                              if (customThumbnails.isEmpty) {
                                return Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 10),
                                    child: Text(
                                      "You have no albums with custom thumbnails.",
                                      style: mainTextStyle(TextStyleType
                                          .settingsPageDescription),
                                    ));
                              }

                              return Consumer<AlbumInfoList>(
                                  builder: (context, albumInfoList, child) {
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: albumInfoList.albums
                                      .where((album) => customThumbnails
                                          .contains(album.pathEntity.id))
                                      .map((album) => Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  album.pathEntity.name
                                                      .toUpperCase(),
                                                  style: mainTextStyle(
                                                      TextStyleType
                                                          .settingsPageDescription),
                                                ),
                                              ),
                                              IconButton(
                                                  onPressed: () {
                                                    appStatus
                                                        .removeCustomThumbnail(
                                                            album
                                                                .pathEntity.id);
                                                    albumInfoList
                                                        .changeAlbumThumbnail(
                                                            album, null);
                                                  },
                                                  icon: const Icon(Icons.close))
                                            ],
                                          ))
                                      .toList(),
                                );
                              });
                            })),
                        const SizedBox(height: 10)
                      ],
                    )));
          });
    });
  }

  Widget license() {
    return inkwellRow("License", () async {
      final Uri url = Uri.parse('https://www.gnu.org/licenses/gpl-3.0.txt');

      if (!await launchUrl(url)) {
        throw Exception('Could not launch $url');
      }
    });
  }

  Widget credits() {
    return inkwellRow("Credits", () async {
      await showDialog(
          context: context,
          builder: (BuildContext context) {
            return SimpleDialog(
              title: Text('Credits',
                  style: mainTextStyle(TextStyleType.alertTitle)),
              children: <Widget>[
                Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Develop",
                            style:
                                mainTextStyle(TextStyleType.creditsCateogry)),
                        Text("Daniel Choi & arjid200",
                            style: mainTextStyle(TextStyleType.creditsName)),
                        const SizedBox(height: 10),
                        Text("Design",
                            style:
                                mainTextStyle(TextStyleType.creditsCateogry)),
                        Text("Alkid Shuli, Daniel Choi",
                            style: mainTextStyle(TextStyleType.creditsName)),
                        const SizedBox(height: 15),
                        Center(
                            child: DialogBottomButton(
                                text: 'Close',
                                onTap: () => {
                                      if (Navigator.canPop(context))
                                        {Navigator.pop(context)}
                                    },
                                style:
                                    mainTextStyle(TextStyleType.creditsClose)))
                      ],
                    ))
              ],
            );
          });
    });
  }

  Widget versionInfo() {
    return SizedBox(
        height: rowHeight,
        child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 12, 4),
            child: Row(
              children: [
                Text(
                  "Version",
                  style: mainTextStyle(TextStyleType.settingsMenu),
                ),
                const Spacer(),
                Text(
                  version,
                  style: mainTextStyle(TextStyleType.settingsFineText),
                ),
              ],
            )));
  }

  Widget settingsWrapper(Widget child) {
    return GestureDetector(
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: Scaffold(body: SafeArea(child: child)));
  }

  Widget settingCategory(String text) {
    return Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 12, 0),
        child: Text(
          text,
          style: mainTextStyle(TextStyleType.settingCategory),
        ));
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AppStatus>(builder: (context, appStatus, _) {
      return settingsWrapper(Column(children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const SizedBox(width: 10),
            GestureDetector(
                onTap: () {
                  if (Navigator.canPop(context)) Navigator.pop(context);
                },
                child: const Icon(Icons.arrow_back)),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 20, 20, 20),
              child: Text(
                'SETTINGS',
                style: mainTextStyle(TextStyleType.settingTitle),
              ),
            ),
          ],
        ),
        Expanded(
          child: SingleChildScrollView(
              child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 12, 0, 24),
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.start,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        settingCategory("APPEARANCE"),
                        const SizedBox(height: 6),
                        uiInitialScreen(),
                        pinButtons(),
                        albumColumnCount(),
                        switchRow(rowHeight, "AMOLED Pure Black",
                            (v) => appStatus.setAmoledBlack(v),
                            appStatus.amoledBlack),
                        switchRow(rowHeight, "Nothing Dot-Matrix Headers",
                            (v) => appStatus.setDotMatrixHeaders(v),
                            appStatus.dotMatrixHeaders),
                        const SizedBox(height: 6),
                        const Divider(),
                        const SizedBox(height: 12),
                        settingCategory("TRASH & PRIVACY"),
                        const SizedBox(height: 6),
                        switchRow(rowHeight, "Use Trash Bin", (v) {
                          sharedPref.set(SharedPrefKeys.useTrashBin, v);
                          setState(() => useTrashBin = v);
                        }, useTrashBin),
                        inkwellRow(
                          "Trash Retention Period",
                          () {
                            showDialog(
                              context: context,
                              builder: (ctx) => SimpleDialog(
                                title: Text("Trash Retention",
                                    style: mainTextStyle(
                                        TextStyleType.alertTitle)),
                                children: [7, 14, 30, 60].map((d) {
                                  return SimpleDialogOption(
                                    onPressed: () {
                                      appStatus.setTrashRetentionDays(d);
                                      Navigator.pop(ctx);
                                    },
                                    child: Text("$d days",
                                        style: mainTextStyle(
                                            TextStyleType.settingsMenu)),
                                  );
                                }).toList(),
                              ),
                            );
                          },
                          trailingText: "${appStatus.trashRetentionDays} days",
                        ),
                        switchRow(rowHeight, "Biometric Unlock for Vault",
                            (v) => appStatus.setBiometricEnabled(v),
                            appStatus.biometricEnabled),
                        switchRow(rowHeight, "Auto-Lock Vault on Background",
                            (v) => appStatus.setAutoLockVault(v),
                            appStatus.autoLockVault),
                        const SizedBox(height: 6),
                        const Divider(),
                        const SizedBox(height: 12),
                        settingCategory("CUSTOMIZATION & STORAGE"),
                        const SizedBox(height: 3),
                        showHiddenAlbums(),
                        excludeTimelineFolders(),
                        removeCustomThumbnails(),
                        setCustomSort(),
                        inkwellRow(
                          "Storage Analyzer & Cleanup",
                          () {
                            Navigator.push(
                              context,
                              MotionPageRoute(
                                  page: const StorageAnalyzerPage()),
                            );
                          },
                        ),
                        inkwellRow(
                          "Clear Thumbnail Cache",
                          () async {
                            await NativeGallery.clearCache();
                            PaintingBinding.instance.imageCache.clear();
                            Fluttertoast.showToast(msg: "Cache cleared");
                            getInfo();
                          },
                          trailingText: cacheSizeLabel,
                        ),
                        const SizedBox(height: 6),
                        const Divider(),
                        const SizedBox(height: 12),
                        settingCategory("ABOUT"),
                        const SizedBox(height: 3),
                        versionInfo(),
                        credits(),
                        license(),
                      ]))),
        )
      ]));
    });
  }
}
