enum SharedPrefKeys {
  // Settings
  initialScreen(text: "initialScreenIndex", type: int, onNull: 1),
  pinShortcuts(text: "pinShortcuts", type: bool, onNull: false),
  albumsColCount(text: "albumsColCount", type: int, onNull: 2),
  amoledBlack(text: "amoledBlack", type: bool, onNull: true),
  dotMatrixHeaders(text: "dotMatrixHeaders", type: bool, onNull: false),
  trashRetentionDays(text: "trashRetentionDays", type: int, onNull: 30),
  biometricEnabled(text: "biometricEnabled", type: bool, onNull: true),
  autoLockVault(text: "autoLockVault", type: bool, onNull: true),

  // Timeline & Grid
  timelineColCount(text: "timelineColCount", type: int, onNull: 4),
  imageGridPageNumCol(text: "imageGridPageNumCol", type: int, onNull: 4),
  excludedTimelineAlbums(
      text: "excludedTimelineAlbums", type: List<String>, onNull: []),

  // ImagePage
  useTrashBin(text: "useTrashBin", type: bool, onNull: true),
  favoriteIds(text: "favoriteIds", type: List<String>, onNull: []),

  // AlbumsPage
  hiddenAlbums(text: "hiddenAlbums", type: List<String>, onNull: []),
  pinnedAlbums(text: "pinnedAlbums", type: List<String>, onNull: []),
  sortOption(text: "sortOption", type: int, onNull: 0),
  customSorting(text: "customSorting", type: List<String>, onNull: []),
  perAlbumSort(
      text: "perAlbumSort",
      type: Map<String, dynamic>,
      onNull: <String, dynamic>{}),
  customThumbnails(
      text: "customThumbnails",
      type: Map<String, dynamic>,
      onNull: <String, dynamic>{});

  const SharedPrefKeys(
      {required this.text, required this.type, required this.onNull});

  final String text;
  final Type type;
  final dynamic onNull;
}
