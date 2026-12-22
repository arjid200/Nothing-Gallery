import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nothing_gallery/components/components.dart';
import 'package:provider/provider.dart';

import 'package:nothing_gallery/style.dart';
import 'package:nothing_gallery/model/model.dart';
import 'package:nothing_gallery/pages/pages.dart';
import 'package:nothing_gallery/constants/constants.dart';
import 'package:nothing_gallery/util/util.dart';

@immutable
class HomeWidget extends StatefulWidget {
  const HomeWidget({super.key});

  @override
  State<HomeWidget> createState() => _HomeState();
}

class _HomeState extends State<HomeWidget> with SingleTickerProviderStateMixin {
  static final List<Tab> _tabs =
      HomeTabMenu.values.map((tab) => Tab(text: tab.text)).toList();

  static const double navBarHeight = 50;
  List<Widget> tabPages() => [const PicturesWidget(), const AlbumsWidget()];
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);

    _tabController = TabController(
        initialIndex: Provider.of<AppStatus>(context, listen: false).activeTab,
        length: _tabs.length,
        vsync: this);
    _tabController.addListener(_tabListener);

    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);
  }

  void _tabListener() {
    final imageSelection = Provider.of<ImageSelection>(context, listen: false);
    final appStatus = Provider.of<AppStatus>(context, listen: false);
    if (_tabController.index == 1 && imageSelection.selectionMode) {
      imageSelection.endSelection();
    }

    if (appStatus.activeTab != _tabController.index) {
      appStatus.setActiveTab(_tabController.index);
    }
  }

  Widget homePopupMenu() {
    return PopupMenuButton<HomePopupMenu>(
        tooltip: '',
        offset: const Offset(0, -63),
        color: Colors.black,
        onSelected: onHomePopupMenuSelected,
        child: const InkWell(
          child: Icon(
            Icons.list,
            size: 26,
          ),
        ),
        itemBuilder: (BuildContext context) {
          return [
            for (final value in HomePopupMenu.values)
              PopupMenuItem(
                  value: value,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      value.text,
                      textAlign: TextAlign.center,
                      style: mainTextStyle(TextStyleType.popUpMenu),
                    ),
                  ))
          ];
        });
  }

  void onHomePopupMenuSelected(HomePopupMenu item) {
    switch (item) {
      case HomePopupMenu.settings:
        openSettings(context);
        break;
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final mediaQueryData = MediaQuery.of(context);
    var bottomHeight = MediaQuery.of(context).viewPadding.bottom;

    return MediaQuery(
        data: mediaQueryData.copyWith(textScaleFactor: 1.0),
        child: DefaultTabController(
          initialIndex: 1,
          length: 2,
          child: Scaffold(
            bottomNavigationBar: Container(
                height: navBarHeight + 10 + bottomHeight,
                decoration: const BoxDecoration(
                  color: Color.fromRGBO(12, 14, 16, 0.96),
                  border: Border(
                    top: BorderSide(color: Colors.white10, width: 0.8),
                  ),
                ),
                child: Column(children: [
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        flex: 4,
                        child: AnimatedBuilder(
                          animation: _tabController,
                          builder: (context, _) {
                            final activeIdx = _tabController.index;
                            return LayoutBuilder(
                              builder: (context, constraints) {
                                final itemW = constraints.maxWidth / _tabs.length;
                                return Stack(
                                  alignment: Alignment.centerLeft,
                                  children: [
                                    // Gooey sliding pill indicator
                                    AnimatedPositioned(
                                      duration:
                                          const Duration(milliseconds: 340),
                                      curve: MotionCurves.springBack,
                                      left: activeIdx * itemW + 8,
                                      width: itemW - 16,
                                      height: 36,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: const Color.fromRGBO(
                                              30, 34, 38, 1),
                                          borderRadius:
                                              BorderRadius.circular(20),
                                          border: Border.all(
                                              color: Colors.white12, width: 1),
                                          boxShadow: [
                                            BoxShadow(
                                              color: nothingRed.withOpacity(0.18),
                                              blurRadius: 12,
                                              spreadRadius: 0,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    Row(
                                      children: List.generate(_tabs.length, (i) {
                                        final selected = activeIdx == i;
                                        return Expanded(
                                          child: MotionSpringPress(
                                            onTap: () =>
                                                _tabController.animateTo(i),
                                            child: SizedBox(
                                              height: 38,
                                              child: Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  AnimatedContainer(
                                                    duration: const Duration(
                                                        milliseconds: 220),
                                                    width: selected ? 6 : 0,
                                                    height: selected ? 6 : 0,
                                                    margin: EdgeInsets.only(
                                                        right:
                                                            selected ? 6 : 0),
                                                    decoration:
                                                        const BoxDecoration(
                                                      color: nothingRed,
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                                  Text(
                                                    HomeTabMenu.values[i].text,
                                                    style: mainTextStyle(
                                                            TextStyleType.navBar)
                                                        .copyWith(
                                                      fontWeight: selected
                                                          ? FontWeight.bold
                                                          : FontWeight.normal,
                                                      color: selected
                                                          ? Colors.white
                                                          : Colors.white54,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        );
                                      }),
                                    ),
                                  ],
                                );
                              },
                            );
                          },
                        ),
                      ),
                      Expanded(
                          flex: 1,
                          child: SizedBox(
                              height: 38, child: homePopupMenu())),
                    ],
                  ),
                  SizedBox(height: bottomHeight)
                ])),
            body: TabBarView(controller: _tabController, children: tabPages()),
          ),
        ));
  }
}
