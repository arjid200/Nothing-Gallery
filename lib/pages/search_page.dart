import 'dart:io';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl/intl.dart';
import 'package:nothing_gallery/classes/classes.dart';
import 'package:nothing_gallery/components/components.dart';
import 'package:nothing_gallery/constants/constants.dart';
import 'package:nothing_gallery/main.dart';
import 'package:nothing_gallery/model/model.dart';
import 'package:nothing_gallery/style.dart';
import 'package:nothing_gallery/util/util.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:provider/provider.dart';

class SearchPage extends StatefulWidget {
  final List<AssetEntity> allAssets;

  const SearchPage({super.key, required this.allAssets});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _queryController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  String _query = '';
  String _smartBucket = 'NONE'; // NONE, SCREENSHOTS, RECORDINGS, GIFS, RAW, LARGE, PLACES, DUPLICATES
  List<AssetEntity> _largeFiles = [];
  bool _scanningLarge = false;

  // Places grouping
  final Map<String, List<AssetEntity>> _placesGroups = {};
  final Map<String, String> _placeNames = {};
  bool _scanningPlaces = false;

  // Duplicates grouping
  List<List<AssetEntity>> _duplicateGroups = [];
  bool _scanningDuplicates = false;

  @override
  void dispose() {
    _queryController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _scanLargeFiles() async {
    if (_scanningLarge) return;
    setState(() => _scanningLarge = true);
    final List<AssetEntity> found = [];
    for (final a in widget.allAssets) {
      if (a.type == AssetType.video && a.duration >= 30) {
        found.add(a);
        continue;
      }
      final f = await a.file;
      if (f != null && await f.exists()) {
        final len = await f.length();
        if (len >= 15 * 1024 * 1024) {
          found.add(a);
        }
      }
    }
    if (mounted) {
      setState(() {
        _largeFiles = found;
        _scanningLarge = false;
      });
    }
  }

  Future<void> _scanPlaces() async {
    if (_scanningPlaces) return;
    setState(() {
      _scanningPlaces = true;
      _placesGroups.clear();
    });

    for (final a in widget.allAssets) {
      final lat = a.latitude ?? 0.0;
      final lng = a.longitude ?? 0.0;
      if (lat == 0.0 && lng == 0.0) continue;

      final key =
          '${lat.toStringAsFixed(1)},${lng.toStringAsFixed(1)}';
      _placesGroups.putIfAbsent(key, () => []).add(a);
    }

    for (final entry in _placesGroups.entries.take(20)) {
      final sample = entry.value.first;
      final name = await NativeGallery.reverseGeocode(
          sample.latitude ?? 0.0, sample.longitude ?? 0.0);
      if (name != null && name.isNotEmpty) {
        _placeNames[entry.key] = name;
      }
    }

    if (mounted) setState(() => _scanningPlaces = false);
  }

  Future<void> _scanDuplicates() async {
    if (_scanningDuplicates) return;
    setState(() {
      _scanningDuplicates = true;
      _duplicateGroups = [];
    });

    final sorted = [...widget.allAssets]
      ..sort((a, b) => b.createDateTime.compareTo(a.createDateTime));

    final List<List<AssetEntity>> groups = [];
    List<AssetEntity> currentGroup = [];

    for (int i = 0; i < sorted.length; i++) {
      final curr = sorted[i];
      if (currentGroup.isEmpty) {
        currentGroup.add(curr);
        continue;
      }
      final prev = currentGroup.last;
      final diffSec =
          prev.createDateTime.difference(curr.createDateTime).inSeconds.abs();
      final sameDims = prev.width == curr.width && prev.height == curr.height;
      if (diffSec <= 2 && sameDims && prev.type == curr.type) {
        currentGroup.add(curr);
      } else {
        if (currentGroup.length >= 2) {
          groups.add(List.from(currentGroup));
        }
        currentGroup = [curr];
      }
    }
    if (currentGroup.length >= 2) {
      groups.add(currentGroup);
    }

    if (mounted) {
      setState(() {
        _duplicateGroups = groups;
        _scanningDuplicates = false;
      });
    }
  }

  List<AssetEntity> _filteredResults() {
    Iterable<AssetEntity> source = widget.allAssets;

    if (_smartBucket == 'SCREENSHOTS') {
      source = source.where((a) =>
          (a.title ?? '').toLowerCase().contains('screenshot') ||
          (a.relativePath ?? '').toLowerCase().contains('screenshot'));
    } else if (_smartBucket == 'RECORDINGS') {
      source = source.where((a) =>
          a.type == AssetType.video &&
          ((a.title ?? '').toLowerCase().contains('screen') ||
              (a.relativePath ?? '').toLowerCase().contains('screen')));
    } else if (_smartBucket == 'GIFS') {
      source = source
          .where((a) => (a.title ?? '').toLowerCase().endsWith('.gif'));
    } else if (_smartBucket == 'RAW') {
      source = source.where((a) {
        final t = (a.title ?? '').toLowerCase();
        return t.endsWith('.dng') || t.endsWith('.raw') || t.endsWith('.arw');
      });
    } else if (_smartBucket == 'LARGE') {
      source = _largeFiles;
    }

    final q = _query.trim().toLowerCase();
    if (q.isNotEmpty) {
      final now = DateTime.now();
      final todayStr = DateFormat('yyyy-MM-dd').format(now);
      final yesterdayStr = DateFormat('yyyy-MM-dd')
          .format(now.subtract(const Duration(days: 1)));

      source = source.where((a) {
        final title = (a.title ?? '').toLowerCase();
        final rel = (a.relativePath ?? '').toLowerCase();
        final dateStr = DateFormat('yyyy-MM-dd').format(a.createDateTime);
        final monthStr =
            DateFormat('MMMM MMM yyyy').format(a.createDateTime).toLowerCase();

        if (q == 'today') return dateStr == todayStr;
        if (q == 'yesterday') return dateStr == yesterdayStr;
        if (q == 'video' || q == 'videos') return a.type == AssetType.video;
        if (q == 'photo' || q == 'photos') return a.type == AssetType.image;

        return title.contains(q) ||
            rel.contains(q) ||
            dateStr.contains(q) ||
            monthStr.contains(q);
      });
    }

    return source.toList();
  }

  @override
  Widget build(BuildContext context) {
    final buckets = [
      ('NONE', 'ALL'),
      ('PLACES', 'PLACES'),
      ('DUPLICATES', 'BURSTS / DUPES'),
      ('SCREENSHOTS', 'SCREENSHOTS'),
      ('RECORDINGS', 'RECORDINGS'),
      ('GIFS', 'GIFS'),
      ('RAW', 'RAW'),
      ('LARGE', 'LARGE (>15MB)'),
    ];

    final filtered = _filteredResults();
    final Map<DateTime, List<AssetEntity>> dateMap = {};
    addAssetsToDateMap(dateMap, filtered);
    final sections = buildDateSections(dateMap);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        title: TextField(
          controller: _queryController,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: "Search filename, folder, 'Nov 2024', 'gif'...",
            hintStyle: TextStyle(color: Colors.white38, fontSize: 14),
            border: InputBorder.none,
          ),
          onChanged: (val) => setState(() => _query = val),
        ),
        actions: [
          if (_query.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.clear_rounded, color: Colors.white70),
              onPressed: () {
                _queryController.clear();
                setState(() => _query = '');
              },
            ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: buckets.map((b) {
                final sel = _smartBucket == b.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(b.$2),
                    selected: sel,
                    selectedColor: Colors.white,
                    backgroundColor: const Color.fromRGBO(28, 32, 34, 1),
                    labelStyle: TextStyle(
                      color: sel ? Colors.black : Colors.white70,
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                    ),
                    onSelected: (_) {
                      setState(() => _smartBucket = b.$1);
                      if (b.$1 == 'LARGE') _scanLargeFiles();
                      if (b.$1 == 'PLACES') _scanPlaces();
                      if (b.$1 == 'DUPLICATES') _scanDuplicates();
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: _smartBucket == 'PLACES'
                ? _buildPlacesBody()
                : _smartBucket == 'DUPLICATES'
                    ? _buildDuplicatesBody()
                    : (_smartBucket == 'LARGE' && _scanningLarge)
                        ? const Center(
                            child: CircularProgressIndicator(
                                color: Colors.white))
                        : DateGroupedMediaGrid(
                            controller: _scrollController,
                            sections: sections,
                            crossAxisCount: 4,
                            onRefresh: () async {},
                            emptyState: Center(
                              child: Text(
                                "NO MATCHING MEDIA",
                                style: mainTextStyle(TextStyleType.gridPageTitle)
                                    .copyWith(color: Colors.white38),
                              ),
                            ),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlacesBody() {
    if (_scanningPlaces) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }
    if (_placesGroups.isEmpty) {
      return Center(
        child: Text(
          "NO LOCATION-TAGGED PHOTOS",
          style: mainTextStyle(TextStyleType.gridPageTitle)
              .copyWith(color: Colors.white38),
        ),
      );
    }
    final entries = _placesGroups.entries.toList()
      ..sort((a, b) => b.value.length.compareTo(a.value.length));

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: entries.length,
      itemBuilder: (ctx, i) {
        final key = entries[i].key;
        final list = entries[i].value;
        final title = _placeNames[key] ?? "Location ($key)";
        return Card(
          color: const Color.fromRGBO(22, 25, 28, 1),
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: SizedBox(
              width: 52,
              height: 52,
              child: ThumbnailWidget(
                  asset: list.first, radius: 8, isOriginal: false),
            ),
            title: Text(title,
                style: mainTextStyle(TextStyleType.buttonText)
                    .copyWith(fontWeight: FontWeight.bold)),
            subtitle: Text("${list.length} item(s)",
                style: mainTextStyle(TextStyleType.albumTitle2)
                    .copyWith(color: Colors.white54)),
            trailing: const Icon(Icons.chevron_right, color: Colors.white54),
            onTap: () {
              final imgs =
                  list.where((a) => a.type == AssetType.image).toList();
              if (imgs.isNotEmpty) {
                openImagePage(context, 0, imgs.length, imgs);
              } else {
                openVideoPlayerPage(context, list.first);
              }
            },
          ),
        );
      },
    );
  }

  Widget _buildDuplicatesBody() {
    if (_scanningDuplicates) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }
    if (_duplicateGroups.isEmpty) {
      return Center(
        child: Text(
          "NO BURSTS OR DUPLICATES FOUND",
          style: mainTextStyle(TextStyleType.gridPageTitle)
              .copyWith(color: Colors.white38),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _duplicateGroups.length,
      itemBuilder: (ctx, idx) {
        final group = _duplicateGroups[idx];
        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color.fromRGBO(20, 23, 26, 1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    "${group.length} SIMILAR SHOTS • ${DateFormat('MMM d, h:mm a').format(group.first.createDateTime)}",
                    style: mainTextStyle(TextStyleType.albumTitle2)
                        .copyWith(color: Colors.white70),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () async {
                      final extras = group.sublist(1);
                      final deleted = await confirmDelete(extras, true);
                      if (deleted.isNotEmpty) {
                        Fluttertoast.showToast(
                            msg: "Moved ${deleted.length} extra shot(s) to Trash");
                        setState(() => _duplicateGroups.removeAt(idx));
                      }
                    },
                    child: const Text(
                      "KEEP BEST (TRASH REST)",
                      style: TextStyle(color: nothingRed, fontSize: 11),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 92,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: group.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (_, i) => GestureDetector(
                    onTap: () {
                      final imgs = group
                          .where((a) => a.type == AssetType.image)
                          .toList();
                      if (imgs.isNotEmpty) {
                        openImagePage(context, i.clamp(0, imgs.length - 1),
                            imgs.length, imgs);
                      }
                    },
                    child: SizedBox(
                      width: 92,
                      height: 92,
                      child: ThumbnailWidget(
                          asset: group[i], radius: 8, isOriginal: false),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
