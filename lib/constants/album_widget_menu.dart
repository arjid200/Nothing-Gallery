enum AlbumWidgetMenu {
  pinAlbum(text: 'PIN / UNPIN ALBUM'),
  changeThumbnail(text: 'CHANGE THUMBNAIL'),
  renameAlbum(text: 'RENAME ALBUM'),
  hideAlbum(text: 'HIDE ALBUM'),
  nomediaHide(text: 'HIDE WITH .NOMEDIA'),
  deleteAlbum(text: 'DELETE ALBUM');

  const AlbumWidgetMenu({required this.text});
  final String text;
}
