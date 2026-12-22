import 'package:flutter/material.dart';
import 'package:nothing_gallery/classes/classes.dart';
import 'package:nothing_gallery/constants/constants.dart';
import 'package:nothing_gallery/main.dart';
import 'package:photo_manager/photo_manager.dart';

class AppStatus extends ChangeNotifier {
  int _activeTab = InitialScreen.albums.tabIndex;
  List<String> _favoriteIds = [];
  List<String> _hiddenAblums = [];
  List<String> _pinnedAlbums = [];
  List<String> _excludedTimelineAlbums = [];
  List<String> _customSorting = [];
  Map<String, dynamic> _customThumbnails = {};
  Map<String, dynamic> _perAlbumSort = {};
  bool _amoledBlack = true;
  bool _dotMatrixHeaders = false;
  bool _biometricEnabled = true;
  bool _autoLockVault = true;
  int _trashRetentionDays = 30;
  int _timelineColCount = 4;
  bool _loading = false;
  bool _isPickMode = false;

  int get activeTab => _activeTab;
  bool get loading => _loading;
  bool get isPickMode => _isPickMode;
  List<String> get favoriteIds => _favoriteIds;
  List<String> get hiddenAblums => _hiddenAblums;
  List<String> get pinnedAlbums => _pinnedAlbums;
  List<String> get excludedTimelineAlbums => _excludedTimelineAlbums;
  List<String> get customSorting => _customSorting;
  Map<String, dynamic> get customThumbnails => _customThumbnails;
  Map<String, dynamic> get perAlbumSort => _perAlbumSort;
  bool get amoledBlack => _amoledBlack;
  bool get dotMatrixHeaders => _dotMatrixHeaders;
  bool get biometricEnabled => _biometricEnabled;
  bool get autoLockVault => _autoLockVault;
  int get trashRetentionDays => _trashRetentionDays;
  int get timelineColCount => _timelineColCount;

  void initialize() {
    _activeTab = sharedPref.get(SharedPrefKeys.initialScreen);
    _favoriteIds =
        List<String>.from(sharedPref.get(SharedPrefKeys.favoriteIds));
    _hiddenAblums =
        List<String>.from(sharedPref.get(SharedPrefKeys.hiddenAlbums));
    _pinnedAlbums =
        List<String>.from(sharedPref.get(SharedPrefKeys.pinnedAlbums));
    _excludedTimelineAlbums = List<String>.from(
        sharedPref.get(SharedPrefKeys.excludedTimelineAlbums));
    _customSorting =
        List<String>.from(sharedPref.get(SharedPrefKeys.customSorting));
    _customThumbnails = Map<String, dynamic>.from(
        sharedPref.get(SharedPrefKeys.customThumbnails));
    _perAlbumSort = Map<String, dynamic>.from(
        sharedPref.get(SharedPrefKeys.perAlbumSort));
    _amoledBlack = sharedPref.get(SharedPrefKeys.amoledBlack);
    _dotMatrixHeaders = sharedPref.get(SharedPrefKeys.dotMatrixHeaders);
    _biometricEnabled = sharedPref.get(SharedPrefKeys.biometricEnabled);
    _autoLockVault = sharedPref.get(SharedPrefKeys.autoLockVault);
    _trashRetentionDays = sharedPref.get(SharedPrefKeys.trashRetentionDays);
    _timelineColCount = sharedPref.get(SharedPrefKeys.timelineColCount);
    notifyListeners();
    validateFavorites();
  }

  void validateFavorites() async {
    List<String> toRemove = [];
    for (String id in _favoriteIds) {
      final AssetEntity? asset = await AssetEntity.fromId(id);
      if (asset == null) {
        toRemove.add(id);
      }
    }
    if (toRemove.isNotEmpty) {
      removeFavorite(toRemove);
    }
  }

  void setCustomSorting(List<String> order) {
    _customSorting = order;
    sharedPref.set(SharedPrefKeys.customSorting, _customSorting);
    notifyListeners();
  }

  void addFavorite(List<String> ids) {
    _favoriteIds = {..._favoriteIds, ...ids}.toList();
    sharedPref.set(SharedPrefKeys.favoriteIds, _favoriteIds);
    notifyListeners();
  }

  void removeFavorite(List<String> ids) {
    _favoriteIds = _favoriteIds.toSet().difference(ids.toSet()).toList();
    sharedPref.set(SharedPrefKeys.favoriteIds, _favoriteIds);
    notifyListeners();
    eventController.sink.add(Event(EventType.favoriteRemoved, ids));
  }

  void setCustomThumbnail(String albumId, String assetId) {
    _customThumbnails[albumId] = assetId;
    sharedPref.set(SharedPrefKeys.customThumbnails, _customThumbnails);
    notifyListeners();
  }

  void removeCustomThumbnail(String albumId) {
    _customThumbnails.remove(albumId);
    sharedPref.set(SharedPrefKeys.customThumbnails, _customThumbnails);
    notifyListeners();
  }

  void addHiddenAblum(List<String> ids) {
    _hiddenAblums = {..._hiddenAblums, ...ids}.toList();
    sharedPref.set(SharedPrefKeys.hiddenAlbums, _hiddenAblums);
    notifyListeners();
  }

  void removeHiddenAlbum(List<String> ids) {
    _hiddenAblums = _hiddenAblums.toSet().difference(ids.toSet()).toList();
    sharedPref.set(SharedPrefKeys.hiddenAlbums, _hiddenAblums);
    notifyListeners();
  }

  void togglePinnedAlbum(String albumId) {
    if (_pinnedAlbums.contains(albumId)) {
      _pinnedAlbums.remove(albumId);
    } else {
      _pinnedAlbums.add(albumId);
    }
    sharedPref.set(SharedPrefKeys.pinnedAlbums, _pinnedAlbums);
    notifyListeners();
  }

  bool isAlbumPinned(String albumId) => _pinnedAlbums.contains(albumId);

  void toggleExcludedTimelineAlbum(String albumId) {
    if (_excludedTimelineAlbums.contains(albumId)) {
      _excludedTimelineAlbums.remove(albumId);
    } else {
      _excludedTimelineAlbums.add(albumId);
    }
    sharedPref.set(
        SharedPrefKeys.excludedTimelineAlbums, _excludedTimelineAlbums);
    notifyListeners();
  }

  void setAmoledBlack(bool value) {
    _amoledBlack = value;
    sharedPref.set(SharedPrefKeys.amoledBlack, value);
    notifyListeners();
  }

  void setDotMatrixHeaders(bool value) {
    _dotMatrixHeaders = value;
    sharedPref.set(SharedPrefKeys.dotMatrixHeaders, value);
    notifyListeners();
  }

  void setBiometricEnabled(bool value) {
    _biometricEnabled = value;
    sharedPref.set(SharedPrefKeys.biometricEnabled, value);
    notifyListeners();
  }

  void setAutoLockVault(bool value) {
    _autoLockVault = value;
    sharedPref.set(SharedPrefKeys.autoLockVault, value);
    notifyListeners();
  }

  void setTrashRetentionDays(int days) {
    _trashRetentionDays = days;
    sharedPref.set(SharedPrefKeys.trashRetentionDays, days);
    notifyListeners();
  }

  void setTimelineColCount(int count) {
    _timelineColCount = count;
    sharedPref.set(SharedPrefKeys.timelineColCount, count);
    notifyListeners();
  }

  String getAlbumSort(String albumId) =>
      (_perAlbumSort[albumId] as String?) ?? 'newest';

  void setAlbumSort(String albumId, String sortKey) {
    _perAlbumSort[albumId] = sortKey;
    sharedPref.set(SharedPrefKeys.perAlbumSort, _perAlbumSort);
    notifyListeners();
  }

  void setLoading(bool loading) {
    _loading = loading;
    notifyListeners();
  }

  void setPickMode(bool value) {
    _isPickMode = value;
    notifyListeners();
  }

  bool isFavorite(String id) {
    return _favoriteIds.contains(id);
  }

  void setActiveTab(int i) {
    _activeTab = i;
    notifyListeners();
  }
}
