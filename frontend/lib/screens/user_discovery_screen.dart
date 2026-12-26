import 'dart:async';
import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/horizontal_bar.dart';
import '../widgets/sc_icon.dart';
import 'follow_list_screen.dart';

/// Màn hình Khám phá mọi người: Người dùng mới, Những người bạn có thể biết, Tìm kiếm.
class UserDiscoveryScreen extends StatefulWidget {
  const UserDiscoveryScreen({super.key, required this.state});
  final AppState state;

  @override
  State<UserDiscoveryScreen> createState() => _UserDiscoveryScreenState();
}

class _UserDiscoveryScreenState extends State<UserDiscoveryScreen> {
  static const _roleFilters = [
    ('all', 'Tất cả'),
    ('chef', 'Đầu bếp'),
    ('member', 'Người yêu nấu ăn'),
    ('beginner', 'Người mới học nấu'),
    ('vegetarian', 'Món chay'),
    ('bakery', 'Làm bánh'),
    ('family', 'Món ăn gia đình'),
  ];

  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _debounce;
  bool _searching = false;
  String? _searchError;
  List<SocialUserCard> _searchResults = [];
  String _lastQuery = '';
  String _selectedRole = 'all';

  @override
  void initState() {
    super.initState();
    _selectedRole = widget.state.socialDiscoveryFilter;
    widget.state.loadSocialDiscovery(role: _selectedRole);
    widget.state.addListener(_onState);
  }

  void _onState() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.state.removeListener(_onState);
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged(String raw) {
    _debounce?.cancel();
    final q = raw.trim();
    if (q.isEmpty) {
      setState(() {
        _lastQuery = '';
        _searching = false;
        _searchError = null;
        _searchResults = [];
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () => _runSearch(q));
  }

  void _selectRole(String role) {
    if (_selectedRole == role) return;
    setState(() => _selectedRole = role);
    if (_lastQuery.isNotEmpty) {
      _runSearch(_lastQuery);
    } else {
      widget.state.loadSocialDiscovery(role: role);
    }
  }

  Future<void> _runSearch(String query) async {
    setState(() {
      _lastQuery = query;
      _searching = true;
      _searchError = null;
    });
    try {
      if (widget.state.api.isConfigured) {
        final raw = await widget.state.api.searchUsers(query, role: _selectedRole);
        if (!mounted || _lastQuery != query) return;
        _searchResults = raw
            .map((e) => SocialUserCard.fromJson(e as Map<String, dynamic>, baseUrl: widget.state.api.baseUrl))
            .toList();
      } else {
        _searchResults = widget.state.searchOfflineUsers(query, role: _selectedRole);
      }
    } catch (e) {
      if (!mounted) return;
      _searchError = e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final state = widget.state;
    final chefsCount = state.newUsers.where((u) => u.isChef).length;
    final hasDemo = state.newUsers.any((u) => u.isDemo) ||
        state.suggestedUsers.any((u) => u.isDemo) ||
        _searchResults.any((u) => u.isDemo);

    return DecorativeScaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('back'),
        ),
        title: const Text('Khám phá mọi người'),
      ),
      body: RefreshIndicator(
        color: c.primary,
        onRefresh: () async {
          if (_lastQuery.isNotEmpty) {
            await _runSearch(_lastQuery);
          } else {
            await state.loadSocialDiscovery(role: _selectedRole);
          }
        },
        child: ListView(
          key: const ValueKey('discovery-main-list'),
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 30),
          children: [
            SmartCookSearchBar(
              controller: _searchCtrl,
              hint: 'Tìm đầu bếp, @username hoặc sở trường (món chay, làm bánh)...',
              onChanged: _onSearchChanged,
            ),
            const SizedBox(height: 10),
            SmartCookHorizontalStrip(
              key: const ValueKey('discovery-role-chips'),
              height: 40,
              spacing: 8,
              selectedIndex: _roleFilters.indexWhere((f) => f.$1 == _selectedRole),
              itemCount: _roleFilters.length,
              itemBuilder: (_, idx) {
                final f = _roleFilters[idx];
                return Center(
                  child: SmartCookGlassChip(
                    label: f.$2,
                    selected: _selectedRole == f.$1,
                    onTap: () => _selectRole(f.$1),
                  ),
                );
              },
            ),
            if (hasDemo) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: c.accent.withValues(alpha: c.isDark ? 0.14 : 0.10),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.accent.withValues(alpha: 0.28)),
                ),
                child: Row(
                  children: [
                    SmartCookSvgIcon('spark', size: 15, color: c.accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Nhãn "Mẫu" đánh dấu hồ sơ đầu bếp & thành viên minh họa của SmartCook.',
                        style: t.caption.copyWith(color: c.isDark ? c.textPrimary : c.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            if (_lastQuery.isNotEmpty) ...[
              SectionTitle('Kết quả cho "$_lastQuery"'),
              const SizedBox(height: 10),
              if (_searching)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_searchError != null)
                SmartCookEmptyState(
                  title: 'Lỗi kết nối khi tìm kiếm',
                  description: _searchError!,
                  icon: 'search',
                  actionLabel: 'Thử lại',
                  onAction: () => _runSearch(_lastQuery),
                )
              else if (_searchResults.isEmpty)
                const SmartCookEmptyState(
                  title: 'Không tìm thấy người dùng',
                  description: 'Thử từ khóa khác hoặc tìm theo tên hiển thị, @username hay chuyên môn.',
                  icon: 'search',
                )
              else
                ..._searchResults.map(
                  (u) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SocialUserTile(state: state, user: u),
                  ),
                ),
            ] else if (state.discoveryLoading && state.newUsers.isEmpty && state.suggestedUsers.isEmpty) ...[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              ),
            ] else if (state.discoveryError != null && state.newUsers.isEmpty && state.suggestedUsers.isEmpty) ...[
              SmartCookEmptyState(
                title: 'Không thể tải danh sách người dùng',
                description: state.discoveryError!,
                icon: 'community',
                actionLabel: 'Thử lại',
                onAction: () => state.loadSocialDiscovery(role: _selectedRole),
              ),
            ] else ...[
              const SectionTitle('Đầu bếp & người dùng bạn có thể biết'),
              const SizedBox(height: 10),
              if (state.suggestedUsers.isEmpty)
                const SmartCookEmptyState(
                  title: 'Chưa có gợi ý trong nhóm này',
                  description: 'Thử chuyển sang bộ lọc "Tất cả" hoặc tìm kiếm theo tên và chuyên môn.',
                  icon: 'community',
                )
              else
                ...state.suggestedUsers.map(
                  (u) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SocialUserTile(state: state, user: u),
                  ),
                ),
              const SizedBox(height: 18),
              SectionTitle(
                _selectedRole == 'all'
                    ? 'Thành viên nổi bật (${state.newUsers.length}${chefsCount > 0 ? " • $chefsCount đầu bếp" : ""})'
                    : 'Thành viên phù hợp (${state.newUsers.length})',
              ),
              const SizedBox(height: 10),
              if (state.newUsers.isEmpty)
                const SmartCookEmptyState(
                  title: 'Chưa có thành viên phù hợp',
                  description: 'Kéo xuống để làm mới hoặc chọn danh mục khác.',
                  icon: 'user',
                )
              else
                ...state.newUsers.map(
                  (u) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SocialUserTile(state: state, user: u),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
