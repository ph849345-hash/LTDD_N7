import 'dart:async';
import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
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
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _debounce;
  bool _searching = false;
  String? _searchError;
  List<SocialUserCard> _searchResults = [];
  String _lastQuery = '';

  @override
  void initState() {
    super.initState();
    widget.state.loadSocialDiscovery();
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
    _debounce = Timer(const Duration(milliseconds: 360), () => _runSearch(q));
  }

  Future<void> _runSearch(String query) async {
    setState(() {
      _lastQuery = query;
      _searching = true;
      _searchError = null;
    });
    try {
      if (widget.state.api.isConfigured) {
        final raw = await widget.state.api.searchUsers(query);
        if (!mounted || _lastQuery != query) return;
        _searchResults = raw
            .map((e) => SocialUserCard.fromJson(e as Map<String, dynamic>, baseUrl: widget.state.api.baseUrl))
            .toList();
      } else {
        _searchResults = [];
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
            await state.loadSocialDiscovery();
          }
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 30),
          children: [
            SmartCookSearchBar(
              controller: _searchCtrl,
              hint: 'Tìm kiếm đầu bếp theo tên hoặc @tài_khoản...',
              onChanged: _onSearchChanged,
            ),
            const SizedBox(height: 16),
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
                  description: 'Thử từ khóa khác hoặc tìm theo tên hiển thị / @username.',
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
                onAction: () => state.loadSocialDiscovery(),
              ),
            ] else ...[
              if (!state.api.isConfigured)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: SmartCookCard(
                    backgroundColor: c.primarySoft.withValues(alpha: 0.6),
                    padding: const EdgeInsets.all(14),
                    borderRadius: SmartCookRadius.md,
                    child: Text(
                      'Kết nối Backend Spring Boot để xem danh sách người dùng đăng ký thực tế, gợi ý kết nối và theo dõi hai chiều.',
                      style: t.bodySmall.copyWith(color: c.isDark ? c.textPrimary : c.primaryDeep),
                    ),
                  ),
                ),
              const SectionTitle('Những người bạn có thể biết'),
              const SizedBox(height: 10),
              if (state.suggestedUsers.isEmpty)
                const SmartCookEmptyState(
                  title: 'Chưa có gợi ý mới',
                  description: 'Khi có thêm thành viên mới tham gia SmartCook hoặc chưa được theo dõi, hệ thống sẽ gợi ý tại đây.',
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
              const SectionTitle('Người dùng mới tham gia'),
              const SizedBox(height: 10),
              if (state.newUsers.isEmpty)
                const SmartCookEmptyState(
                  title: 'Chưa có người dùng mới',
                  description: 'Kéo xuống để làm mới danh sách thành viên mới nhất.',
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
