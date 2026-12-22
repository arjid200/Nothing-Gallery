import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nothing_gallery/constants/constants.dart';
import 'package:nothing_gallery/main.dart';

const Color nothingRed = Color(0xFFD71921);

enum TextStyleType {
  // HomePageWidget
  navBar(fontSize: 16, color: Colors.white),

  // AlbumWidget
  albumTitle2(fontSize: 12, color: Colors.white),
  albumTitle3(fontSize: 10, color: Colors.white),
  buttonText(fontSize: 14, color: Colors.white),
  moveToTitle(fontSize: 18, color: Colors.white),
  newFolderHint(fontSize: 14, color: Colors.white54),
  widgetMenuText(fontSize: 14, color: Colors.white),

  // GridItemWidget
  videoDuration(fontSize: 12, color: Colors.white),

  // VideoPlayerPage
  videoPlayerDuration(fontSize: 14, color: Colors.white),

  // GridPage
  gridPageTitle(fontSize: 20, color: Colors.white),

  // Common
  pageTitle(fontSize: 22, color: Colors.white),
  popUpMenu(fontSize: 14, color: Colors.white),

  // ImagePage
  picturesDateTaken(fontSize: 18, color: Colors.white),
  imageIndex(fontSize: 20, color: Colors.white),

  // SettingsPage
  settingsPageTitle(fontSize: 20, color: Colors.white),
  settingsPageDescription(fontSize: 16, color: Colors.white60),
  settingTitle(fontSize: 24, color: Colors.white),
  settingCategory(fontSize: 16, color: Colors.grey),
  settingsMenu(fontSize: 17, color: Colors.white),
  settingsFineText(fontSize: 14, color: Colors.grey),
  alertTitle(fontSize: 24, color: Colors.white),
  creditsClose(fontSize: 16, color: Colors.white),
  creditsCateogry(fontSize: 18, color: Colors.white),
  sortHelpDialogDescription(fontSize: 16, color: Colors.white54),
  creditsName(fontSize: 16, color: Colors.grey);

  const TextStyleType({required this.fontSize, required this.color});
  final double fontSize;
  final Color color;
}

TextStyle mainTextStyle(TextStyleType style) {
  bool useDotMatrix = false;
  try {
    useDotMatrix = sharedPref.get(SharedPrefKeys.dotMatrixHeaders) == true;
  } catch (_) {}

  final bool isHeader = style == TextStyleType.pageTitle ||
      style == TextStyleType.gridPageTitle ||
      style == TextStyleType.settingTitle ||
      style == TextStyleType.alertTitle;

  final String? family = (useDotMatrix && isHeader)
      ? GoogleFonts.spaceMono().fontFamily
      : GoogleFonts.spaceGrotesk().fontFamily;

  return TextStyle(
    color: style.color,
    fontSize: style.fontSize,
    fontFamily: family,
    letterSpacing: (useDotMatrix && isHeader) ? 1.8 : null,
  );
}
