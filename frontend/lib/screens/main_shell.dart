import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../core/app_theme.dart';
import '../state/app_state.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/floating_cooking_timer_bar.dart';
import '../widgets/offline_sync_banner.dart';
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
  late final ValueNotifier<int> _tabNotifier;
  late final ValueNotifier<bool> _smartNavNotifier;
  late final ValueNotifier<int> _pendingSyncNotifier;
  late final List<Widget> _pages;
  int _selectedTab = 0;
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
    _tabNotifier = ValueNotifier<int>(_selectedTab);
    _smartNavNotifier = ValueNotifier<bool>(widget.state.smartNavEnabled);
    _pendingSyncNotifier = ValueNotifier<int>(widget.state.pendingOfflineOpsCount);
    _pageController = PageController(initialPage: _selectedTab);
    _pages = [
      HomeScreen(state: widget.state),
      FridgeScreen(state: widget.state),
      PlannerScreen(state: widget.state),
      CommunityScreen(state: widget.state),
      ProfileScreen(state: widget.state),
    ];
    widget.state.addListener(_onStateChanged);
  }

  void _onStateChanged() {
    if (!mounted) return;
    final nextSmartNav = widget.state.smartNavEnabled;
    if (nextSmartNav != _smartNavNotifier.value) {
      _smartNavNotifier.value = nextSmartNav;
    }
    final nextPending = widget.state.pendingOfflineOpsCount;
    if (nextPending != _pendingSyncNotifier.value) {
      if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (mounted && nextPending != _pendingSyncNotifier.value) {
            _pendingSyncNotifier.value = nextPending;
          }
        });
      } else {
        _pendingSyncNotifier.value = nextPending;
      }
    }

    final target = widget.state.selectedTab;
    if (target != _selectedTab) {
      _selectedTab = target;
      _tabNotifier.value = target;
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
      final motion = mounted ? SmartCookMotionScope.read(context) : null;
      if (motion != null && !motion.enabled) {
        _pageController.jumpToPage(index);
      } else {
        await _pageController.animateToPage(
          index,
          duration: const Duration(milliseconds: 280),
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
    _tabNotifier.dispose();
    _smartNavNotifier.dispose();
    _pendingSyncNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
            children: _pages,
          ),
        ),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ValueListenableBuilder<int>(
            valueListenable: _pendingSyncNotifier,
            builder: (context, pendingCount, _) =>
                pendingCount > 0 ? OfflineSyncBanner(state: widget.state) : const SizedBox.shrink(),
          ),
          FloatingCookingTimerBar(state: widget.state),
          AnimatedBuilder(
            animation: Listenable.merge([_tabNotifier, _smartNavNotifier]),
            builder: (context, _) => SmartCookBottomNavigation(
              items: _navItems,
              currentIndex: _tabNotifier.value,
              smartExpandable: _smartNavNotifier.value,
              onTap: (idx) {
                if (widget.state.selectedTab != idx) {
                  widget.state.setTab(idx);
                } else if (_animatingTarget == null) {
                  _animateTo(idx);
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}
