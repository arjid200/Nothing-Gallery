# Nothing Gallery (Enhanced Edition — v1.0.0)

[![Release](https://img.shields.io/github/v/release/arjid200/Nothing-Gallery?color=red&label=Latest%20Release)](https://github.com/arjid200/Nothing-Gallery/releases/latest)
[![Build Release APK](https://github.com/arjid200/Nothing-Gallery/actions/workflows/build-apk.yml/badge.svg)](https://github.com/arjid200/Nothing-Gallery/actions/workflows/build-apk.yml)
[![License](https://img.shields.io/github/license/arjid200/Nothing-Gallery?color=%23247EE0)](LICENSE)

<img src="https://raw.githubusercontent.com/jerichoi224/Nothing-Gallery/main/images/feature_art.png">

An enhanced, high-performance fork of [Nothing-Gallery by jerichoi224](https://github.com/jerichoi224/Nothing-Gallery), rebuilt with a **Motion / Anime.js-inspired spring animation engine**, built-in **Photo & Video Editor**, **Search / Places / Duplicate Finder**, **Biometric Vault**, **Google Photos-style Fast Scroller**, and **Pro Batch Tools**.

---

## ⚡ What's New Compared to the Original

| Feature | Original (`jerichoi224`) | Enhanced Fork (`arjid200` v1.0.0) |
| :--- | :--- | :--- |
| **Motion & Gooey Animations** | ❌ Basic Material transitions | ✅ **Gooey liquid nav bar**, spring press physics, staggered entrances, shimmer placeholders, **heart particle burst**, dot-matrix wave, drag-down dismiss physics |
| **Photo & Video Editor** | ❌ None | ✅ **Full Photo Editor** (Crop, Rotate/Flip, Adjust sliders, 7 Filters, Markup, Privacy Blur, Text, **Nothing Camera Watermark**) + **Lossless Video Trimmer & Mute** |
| **Search, Places & Cleanup** | ❌ None | ✅ **Global Search** (filename, folder, date, type), **Places** GPS grouping, **Bursts & Duplicates Finder**, **Storage Analyzer** |
| **Compare & Story Player** | ❌ None | ✅ **Before/After Split Slider & Synced Pinch-Zoom Compare** + **Ken Burns Story / Reel Player** + **"On This Day" Memories** |
| **Fast Scroller** | ❌ None | ✅ **Google Photos-style semi-circle thumb scroller** with floating date pill & haptics across Timeline, Albums, Videos & Favorites |
| **Album Sorting & Mgmt** | ❌ Flat unordered grid | ✅ **Date-grouped & date-sorted**, Create/Rename/Pin/Delete albums, `.nomedia` hide, per-album Sort & Filter |
| **Recycle Bin / Trash** | ❌ None | ✅ **Dedicated Trash** with configurable retention (`7/14/30/60d`), days-left badge, swipe + video preview, & **native MediaStore / Google Photos sync** |
| **Restore Folder Integrity** | ❌ N/A | ✅ **In-place untrash / MediaScanner** restoring files directly to their original folders (`DCIM/Camera`, `Download`, etc.) |
| **Private / Locked Vault** | ❌ None | ✅ **Nothing OS dot-matrix 4-digit PIN + Biometric (Fingerprint/Face) unlock**, Change PIN, Auto-lock on background, swipe + video preview |
| **EXIF & RGB Histogram** | ❌ Basic title only | ✅ **Live 32-bin RGB Histogram**, Camera Make/Model, Aperture, Shutter, ISO, Focal Length, Flash, Color Space, Reverse Geocoding & Maps launcher |
| **Batch Pro Tools** | ❌ Move / Share / Delete only | ✅ **Copy To**, **Export as PDF**, **Create Collage**, **Batch Compress/Resize**, **Batch Rename**, **Share (Strip EXIF)**, **Select All / Tap-Day Select** |
| **Viewer & Video Player** | ❌ Basic viewer & player | ✅ **Set Wallpaper**, **Open/Edit With...**, Slideshow, Rotate View, double-tap `±10s`, Brightness/Volume swipe, Speed (`0.5x–2x`), Frame Grab, Screen Lock |
| **System Intents & UI** | ❌ Launcher-only | ✅ **`ACTION_VIEW` / `ACTION_PICK` / `ACTION_GET_CONTENT`**, **Pinch-to-Zoom Grid (`2–5` cols)**, AMOLED Pure Black, Dot-Matrix Headers |

---

## ✨ Feature Highlights

### 1. Motion & Gooey Animation Engine (`MotionKit`)
- **Gooey Liquid Bottom Navigation Bar**: Spring-overshoot sliding pill indicator with glowing Nothing-red dot and haptic ticks.
- **Elastic Spring Physics (`MotionSpringPress`)**: True `SpringSimulation` press-down & rebound on albums and Memory tiles.
- **Heart Particle Burst**: Favoriting a photo triggers a 12-particle radial burst with an elastic heart pop.
- **Staggered Entrances & Thumbnail Shimmer**: Anime.js-style staggered grid/list reveals and dark-mode shimmer placeholders while thumbnails decode.
- **Interactive Drag-Down Physics**: Dragging down on a full-screen photo smoothly scales, translates, and fades the background following your finger.

### 2. Built-In Photo & Video Editor
- **Crop & Transform**: Freeform, `1:1`, `4:3`, `16:9`, `9:16` aspect ratios, 90° rotate, horizontal/vertical flip.
- **Adjust & Filters**: Real-time Brightness, Contrast, Saturation, Warmth, Vignette + 7 filters (`NOTHING MONO`, `MATTE FILM`, `VIVID`, `WARM`, `COOL`, `NOIR`).
- **Markup, Blur, Text & Watermark**: Freehand pen, privacy blur brush, draggable text overlays, and optional `SHOT ON NOTHING GALLERY` camera watermark frame.
- **Video Trimmer & Mute**: Fast lossless native `MediaExtractor` + `MediaMuxer` trimming and audio mute export.

### 3. Search, Places, Memories & Storage Analyzer
- **Global Search**: Filter by filename, folder, date (`"Nov 2024"`, `"today"`, `"yesterday"`), or type (`SCREENSHOTS`, `RECORDINGS`, `GIFS`, `RAW`, `LARGE`).
- **Places View**: Automatically groups GPS-tagged photos by area with reverse-geocoded place names.
- **Bursts & Duplicates Finder**: Detects burst shots and near-identical photos with one-tap *"Keep Best (Trash Rest)"*.
- **Storage Analyzer**: Segmented storage breakdown bar + Top 30 largest files with one-tap cleanup.
- **Memories ("On This Day")**: Horizontal Timeline strip highlighting photos from this day in previous years with **PLAY STORY**.

### 4. Google Photos-Style Fast Scroller & Date-Sorted Albums
- Draggable right-edge semi-circle handle across **Timeline**, **Every Album**, **Videos**, and **Favorites** with a floating date pill (`● Nov 11` / `● Oct 28, 2024`) and haptic ticks.
- **Pinch-to-Zoom** directly on Timeline or Album grids to switch between `2`, `3`, `4`, and `5` columns.

### 5. Trash, Google Photos Sync & Biometric Locked Vault
- **Native MediaStore Trash Sync**: Permanent deletion invokes `MediaStore.createDeleteRequest` so deleted items are immediately removed from Google Photos Bin as well; restoring untrashes files directly back into their original folders.
- **Biometric Locked Vault**: Protect private media with a 4-digit PIN + **Fingerprint / Face unlock**, **Auto-Lock on background**, and full swipe/video playback inside the vault.

---

## 📲 Download & Installation

👉 **[Download Latest APK (v1.0.0) from Releases](https://github.com/arjid200/Nothing-Gallery/releases/latest)**

*Self-signed universal release APK — supports Android 11+ (API 30+).*

---

## 🛠️ Automated Build (GitHub Actions)

Every code commit to `main` triggers `.github/workflows/build-apk.yml` (Java 17 Temurin + Flutter `3.13.9`) to compile a clean release `.apk`.

---

## 📄 License & Credits

- Original project by [jerichoi224](https://github.com/jerichoi224/Nothing-Gallery).
- Enhanced features, Motion/Gooey animation engine, editors, search, native trash sync & biometric vault by [arjid200](https://github.com/arjid200/Nothing-Gallery).
- Distributed under the [GNU General Public License v3.0](LICENSE).
