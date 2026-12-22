import 'dart:io';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:nothing_gallery/classes/classes.dart';
import 'package:nothing_gallery/components/components.dart';
import 'package:nothing_gallery/constants/constants.dart';
import 'package:nothing_gallery/main.dart';
import 'package:nothing_gallery/pages/local_media_viewer.dart';
import 'package:nothing_gallery/style.dart';

class LockedPage extends StatefulWidget {
  const LockedPage({super.key});

  @override
  State<LockedPage> createState() => _LockedPageState();
}

class _LockedPageState extends LifecycleListenerState<LockedPage> {
  bool isUnlocked = false;
  bool hasExistingPin = false;
  bool isSettingPin = false;
  bool canUseBiometric = false;
  String enteredPin = '';
  String setupPinFirst = '';

  List<LockedItem> lockedItems = [];
  Set<String> selectedIds = {};
  bool isSelectionMode = false;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    checkPinStatus();
  }

  Future<void> checkPinStatus() async {
    final hasPin = await LockedManager.hasPin();
    final bioAvailable = await NativeGallery.canAuthenticateBiometric();
    bool bioPref = true;
    try {
      bioPref = sharedPref.get(SharedPrefKeys.biometricEnabled) == true;
    } catch (_) {}

    if (mounted) {
      setState(() {
        hasExistingPin = hasPin;
        isSettingPin = !hasPin;
        canUseBiometric = hasPin && bioAvailable && bioPref;
        isLoading = false;
      });
    }

    if (hasPin && bioAvailable && bioPref) {
      _tryBiometric();
    }
  }

  Future<void> _tryBiometric() async {
    final ok = await NativeGallery.authenticateBiometric();
    if (ok && mounted) {
      setState(() => isUnlocked = true);
      await loadLockedItems();
    }
  }

  Future<void> loadLockedItems() async {
    setState(() => isLoading = true);
    final items = await LockedManager.getLockedItems();
    if (mounted) {
      setState(() {
        lockedItems = items;
        selectedIds.clear();
        isSelectionMode = false;
        isLoading = false;
      });
    }
  }

  void onNumberPress(String digit) async {
    if (enteredPin.length >= 4) return;
    setState(() {
      enteredPin += digit;
    });

    if (enteredPin.length == 4) {
      if (isSettingPin) {
        if (setupPinFirst.isEmpty) {
          setState(() {
            setupPinFirst = enteredPin;
            enteredPin = '';
          });
        } else {
          if (enteredPin == setupPinFirst) {
            await LockedManager.setPin(enteredPin);
            Fluttertoast.showToast(msg: "PIN set successfully");
            setState(() {
              isUnlocked = true;
              isSettingPin = false;
              setupPinFirst = '';
              enteredPin = '';
            });
            await loadLockedItems();
          } else {
            Fluttertoast.showToast(msg: "PINs did not match, try again");
            setState(() {
              setupPinFirst = '';
              enteredPin = '';
            });
          }
        }
      } else {
        final valid = await LockedManager.verifyPin(enteredPin);
        if (valid) {
          setState(() {
            isUnlocked = true;
            enteredPin = '';
          });
          await loadLockedItems();
        } else {
          Fluttertoast.showToast(msg: "Incorrect PIN");
          setState(() {
            enteredPin = '';
          });
        }
      }
    }
  }

  void onBackspace() {
    if (enteredPin.isNotEmpty) {
      setState(() {
        enteredPin = enteredPin.substring(0, enteredPin.length - 1);
      });
    }
  }

  void toggleSelection(String id) {
    setState(() {
      if (selectedIds.contains(id)) {
        selectedIds.remove(id);
        if (selectedIds.isEmpty) isSelectionMode = false;
      } else {
        selectedIds.add(id);
        isSelectionMode = true;
      }
    });
  }

  Future<void> unlockSelected() async {
    final targets =
        lockedItems.where((i) => selectedIds.contains(i.id)).toList();
    if (targets.isEmpty) return;

    int unlocked = 0;
    for (final item in targets) {
      final ok = await LockedManager.unlockItem(item);
      if (ok) unlocked++;
    }

    if (unlocked > 0) {
      eventController.sink.add(Event(EventType.assetMoved, []));
    }

    Fluttertoast.showToast(
      msg: "Restored $unlocked item(s) to Gallery",
      toastLength: Toast.LENGTH_SHORT,
    );
    await loadLockedItems();
  }

  Future<void> deleteSelectedPermanently() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color.fromRGBO(24, 28, 30, 1),
        title: Text(
          "DELETE PERMANENTLY",
          style: mainTextStyle(TextStyleType.alertTitle),
        ),
        content: Text(
          "Delete ${selectedIds.length} locked item(s) permanently?",
          style: mainTextStyle(TextStyleType.settingsPageDescription),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text("CANCEL", style: mainTextStyle(TextStyleType.buttonText)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("DELETE",
                style: TextStyle(
                    color: Colors.redAccent, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final targets =
          lockedItems.where((i) => selectedIds.contains(i.id)).toList();
      for (final item in targets) {
        await LockedManager.deleteLockedItem(item);
      }
      Fluttertoast.showToast(msg: "Deleted permanently");
      await loadLockedItems();
    }
  }

  void openPreview(int index) {
    final viewerItems = lockedItems
        .map((e) => LocalMediaItem(
              id: e.id,
              filename: e.filename,
              localPath: e.localPath,
              isVideo: e.isVideo,
            ))
        .toList();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => LocalMediaViewerPage(
          items: viewerItems,
          initialIndex: index,
          primaryActionLabel: "UNLOCK",
          primaryActionIcon: Icons.lock_open,
          onPrimaryAction: (local) async {
            final match = lockedItems.firstWhere((t) => t.id == local.id);
            final success = await LockedManager.unlockItem(match);
            if (success) {
              eventController.sink.add(Event(EventType.assetMoved, []));
              Fluttertoast.showToast(msg: "Unlocked to Gallery");
              loadLockedItems();
            }
          },
          onDeleteAction: (local) async {
            final match = lockedItems.firstWhere((t) => t.id == local.id);
            await LockedManager.deleteLockedItem(match);
            Fluttertoast.showToast(msg: "Deleted permanently");
            loadLockedItems();
          },
        ),
      ),
    );
  }

  Widget _buildPinScreen() {
    String titleText = "ENTER PIN";
    if (isSettingPin) {
      titleText = setupPinFirst.isEmpty ? "SET 4-DIGIT PIN" : "CONFIRM PIN";
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.lock_outline, size: 50, color: Colors.white),
            const SizedBox(height: 20),
            Text(
              titleText,
              style: mainTextStyle(TextStyleType.pageTitle),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(4, (i) {
                final filled = i < enteredPin.length;
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: filled ? Colors.redAccent : Colors.transparent,
                    border: Border.all(
                      color: filled ? Colors.redAccent : Colors.white38,
                      width: 2,
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 40),
            Column(
              children: [
                for (var row in [
                  ['1', '2', '3'],
                  ['4', '5', '6'],
                  ['7', '8', '9'],
                  [canUseBiometric ? 'bio' : '', '0', 'back'],
                ])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: row.map((key) {
                        if (key.isEmpty) {
                          return const SizedBox(width: 70, height: 70);
                        }
                        if (key == 'bio') {
                          return SizedBox(
                            width: 70,
                            height: 70,
                            child: IconButton(
                              tooltip: "Biometric Unlock",
                              icon: const Icon(Icons.fingerprint_rounded,
                                  size: 32, color: nothingRed),
                              onPressed: _tryBiometric,
                            ),
                          );
                        }
                        if (key == 'back') {
                          return SizedBox(
                            width: 70,
                            height: 70,
                            child: IconButton(
                              icon: const Icon(Icons.backspace_outlined,
                                  color: Colors.white),
                              onPressed: onBackspace,
                            ),
                          );
                        }
                        return SizedBox(
                          width: 70,
                          height: 70,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Colors.white12),
                              shape: const CircleBorder(),
                              backgroundColor:
                                  const Color.fromRGBO(24, 28, 30, 0.8),
                            ),
                            onPressed: () => onNumberPress(key),
                            child: Text(
                              key,
                              style: const TextStyle(
                                fontSize: 24,
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!isUnlocked) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          elevation: 0,
        ),
        body: _buildPinScreen(),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isSelectionMode
                  ? "${selectedIds.length} SELECTED"
                  : "LOCKED FOLDER",
              style: mainTextStyle(TextStyleType.pageTitle),
            ),
            if (!isSelectionMode)
              Text(
                "Hidden from gallery and external apps",
                style: mainTextStyle(TextStyleType.albumTitle3)
                    .copyWith(color: Colors.white54),
              ),
          ],
        ),
        actions: [
          if (isSelectionMode)
            IconButton(
              icon: const Icon(Icons.select_all),
              onPressed: () {
                setState(() {
                  if (selectedIds.length == lockedItems.length) {
                    selectedIds.clear();
                    isSelectionMode = false;
                  } else {
                    selectedIds = lockedItems.map((e) => e.id).toSet();
                  }
                });
              },
            )
          else
            PopupMenuButton<String>(
              color: const Color.fromRGBO(30, 30, 30, 1),
              onSelected: (val) {
                if (val == 'change_pin') {
                  setState(() {
                    isUnlocked = false;
                    isSettingPin = true;
                    setupPinFirst = '';
                    enteredPin = '';
                  });
                } else if (val == 'lock_now') {
                  setState(() {
                    isUnlocked = false;
                    enteredPin = '';
                  });
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'change_pin',
                  child: Text("Change 4-Digit PIN",
                      style: mainTextStyle(TextStyleType.popUpMenu)),
                ),
                PopupMenuItem(
                  value: 'lock_now',
                  child: Text("Lock Vault Now",
                      style: mainTextStyle(TextStyleType.popUpMenu)),
                ),
              ],
            ),
        ],
      ),
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Colors.white))
          : lockedItems.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const MotionPulseRing(
                        child: Icon(Icons.lock_open,
                            size: 48, color: Colors.white54),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        "NO LOCKED ITEMS",
                        style: mainTextStyle(TextStyleType.gridPageTitle)
                            .copyWith(color: Colors.white38),
                      ),
                    ],
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(4),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 4,
                    mainAxisSpacing: 4,
                  ),
                  itemCount: lockedItems.length,
                  itemBuilder: (ctx, index) {
                    final item = lockedItems[index];
                    final isSelected = selectedIds.contains(item.id);

                    return GestureDetector(
                      onLongPress: () => toggleSelection(item.id),
                      onTap: () {
                        if (isSelectionMode) {
                          toggleSelection(item.id);
                        } else {
                          openPreview(index);
                        }
                      },
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: Image.file(
                              File(item.localPath),
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                color: Colors.grey[900],
                                child: Icon(
                                  item.isVideo
                                      ? Icons.videocam_outlined
                                      : Icons.broken_image,
                                  color: Colors.white38,
                                ),
                              ),
                            ),
                          ),
                          if (item.isVideo)
                            const Positioned(
                              bottom: 4,
                              right: 4,
                              child: Icon(Icons.play_circle_fill,
                                  color: Colors.white70, size: 20),
                            ),
                          if (isSelected)
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.4),
                                border:
                                    Border.all(color: Colors.white, width: 2),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Center(
                                child: Icon(Icons.check_circle,
                                    color: Colors.white, size: 28),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
      bottomNavigationBar: isSelectionMode
          ? Container(
              color: const Color.fromRGBO(24, 28, 30, 1),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: SafeArea(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    TextButton.icon(
                      onPressed: unlockSelected,
                      icon: const Icon(Icons.lock_open, color: Colors.white),
                      label: Text("UNLOCK (${selectedIds.length})",
                          style: mainTextStyle(TextStyleType.buttonText)),
                    ),
                    TextButton.icon(
                      onPressed: deleteSelectedPermanently,
                      icon: const Icon(Icons.delete_forever,
                          color: Colors.redAccent),
                      label: Text(
                        "DELETE FOREVER",
                        style: TextStyle(
                          color: Colors.redAccent,
                          fontFamily:
                              mainTextStyle(TextStyleType.buttonText).fontFamily,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : null,
    );
  }

  @override
  void onDetached() {}

  @override
  void onHidden() {}

  @override
  void onInactive() {}

  @override
  void onPaused() {
    bool autoLock = true;
    try {
      autoLock = sharedPref.get(SharedPrefKeys.autoLockVault) == true;
    } catch (_) {}
    if (autoLock && isUnlocked && mounted) {
      setState(() {
        isUnlocked = false;
        enteredPin = '';
      });
    }
  }

  @override
  void onResumed() {}
}
