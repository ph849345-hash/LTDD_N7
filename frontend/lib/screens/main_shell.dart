import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../state/app_state.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/smartcook_bottom_nav.dart';
import 'home_screen.dart';
import 'fridge_screen.dart';
import 'planner_screen.dart';
import 'community_screen.dart';
import 'profile_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.state});
  final AppState state;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late final PageController _pageController;
  late int _selectedTab;
  int? _animatingTarget;
  int _navEpoch = 0;

  static const _navItems = [
    SmartCookNavItem(icon: 'explore', label: 'Khám phá'),
    SmartCookNavItem(icon: 'fridge', label: 'Tủ lạnh'),
    SmartCookNavItem(icon: 'calendar', label: 'Thực đơn'),
    SmartCookNavItem(icon: 'community', label: 'Cộng đồng'),
    SmartCookNavItem(icon: 'user', label: 'Cá nhân'),
  ];

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.state.selectedTab;
    _pageController = PageController(initialPage: _selectedTab);
    widget.state.addListener(_onStateChanged);
  }

  void _onStateChanged() {
    if (!mounted) return;
    final target = widget.state.selectedTab;
    if (target != _selectedTab) {
      setState(() => _selectedTab = target);
    }
    if (!_pageController.hasClients) return;
    final pos = _pageController.position;
    if (!pos.hasViewportDimension || !pos.hasContentDimensions) return;
    final currentPage = _pageController.page?.round() ?? _selectedTab;
    if (target != currentPage && _animatingTarget != target) {
      _animateTo(target);
    }
  }

  Future<void> _animateTo(int index) async {
    if (!_pageController.hasClients) return;
    final epoch = ++_navEpoch;
    _animatingTarget = index;
    try {
      final motion = mounted ? SmartCookMotionScope.of(context) : null;
      if (motion != null && !motion.enabled) {
        _pageController.jumpToPage(index);
      } else {
        await _pageController.animateToPage(
          index,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      }
    } finally {
      if (_navEpoch == epoch) {
        _animatingTarget = null;
      }
    }
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(state: widget.state),
      FridgeScreen(state: widget.state),
      PlannerScreen(state: widget.state),
      CommunityScreen(state: widget.state),
      ProfileScreen(state: widget.state),
    ];

    return DecorativeScaffold(
      extendBody: true,
      showDecoration: true,
      decorationOpacity: 0.72,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: PageView(
            controller: _pageController,
            physics: const BouncingScrollPhysics(),
            onPageChanged: (idx) {
              if (_animatingTarget == null && widget.state.selectedTab != idx) {
                widget.state.setTab(idx);
              }
            },
            children: pages,
          ),
        ),
      ),
      bottomNavigationBar: SmartCookBottomNavigation(
        items: _navItems,
        currentIndex: _selectedTab,
        smartExpandable: widget.state.smartNavEnabled,
        onTap: (idx) {
          if (widget.state.selectedTab != idx) {
            widget.state.setTab(idx);
          } else if (_animatingTarget == null) {
            _animateTo(idx);
          }
        },
      ),
    );
  }
}
