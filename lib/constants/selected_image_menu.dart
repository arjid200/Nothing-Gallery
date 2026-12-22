enum SelectedImageMenu {
  moveTo(text: 'MOVE TO'),
  copyTo(text: 'COPY TO'),
  favorite(text: 'TOGGLE FAVORITE'),
  lock(text: 'LOCK (HIDE)'),
  shareNoExif(text: 'SHARE (STRIP EXIF)'),
  collage(text: 'CREATE COLLAGE'),
  exportPdf(text: 'EXPORT AS PDF');

  const SelectedImageMenu({required this.text});
  final String text;
}
