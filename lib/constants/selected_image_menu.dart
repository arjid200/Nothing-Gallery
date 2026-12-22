enum SelectedImageMenu {
  moveTo(text: 'MOVE TO'),
  copyTo(text: 'COPY TO'),
  favorite(text: 'TOGGLE FAVORITE'),
  lock(text: 'LOCK (HIDE)'),
  shareNoExif(text: 'SHARE (STRIP EXIF)'),
  collage(text: 'CREATE COLLAGE'),
  exportPdf(text: 'EXPORT AS PDF'),
  story(text: 'PLAY STORY / REEL'),
  compare(text: 'COMPARE (2 PHOTOS)'),
  compress(text: 'COMPRESS / RESIZE'),
  batchRename(text: 'BATCH RENAME');

  const SelectedImageMenu({required this.text});
  final String text;
}
