import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/app_theme.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/sc_icon.dart';

class FamilyGroupScreen extends StatefulWidget {
  const FamilyGroupScreen({super.key, required this.state});
  final AppState state;

  @override
  State<FamilyGroupScreen> createState() => _FamilyGroupScreenState();
}

class _FamilyGroupScreenState extends State<FamilyGroupScreen> {
  final _groupNameCtrl = TextEditingController(text: 'Bếp Gia đình');
  final _nicknameCtrl = TextEditingController();
  final _inviteCodeCtrl = TextEditingController();

  bool _loading = false;
  bool _busy = false;
  bool _hasGroup = false;
  Map<String, dynamic> _group = {};
  List<Map<String, dynamic>> _members = [];
  DateTime? _seenSyncAt;

  @override
  void initState() {
    super.initState();
    _seenSyncAt = widget.state.lastFamilySyncAt;
    widget.state.addListener(_onAppStateChanged);
    _loadGroup();
  }

  @override
  void dispose() {
    widget.state.removeListener(_onAppStateChanged);
    _groupNameCtrl.dispose();
    _nicknameCtrl.dispose();
    _inviteCodeCtrl.dispose();
    super.dispose();
  }

  void _onAppStateChanged() {
    if (!mounted) return;
    if (widget.state.lastFamilySyncAt != _seenSyncAt) {
      _seenSyncAt = widget.state.lastFamilySyncAt;
      _loadGroup();
    } else {
      setState(() {});
    }
  }

  Future<void> _loadGroup() async {
    if (!widget.state.api.isConfigured || !widget.state.isLoggedIn) return;
    setState(() => _loading = true);
    try {
      final res = await widget.state.kitchenApi.getFamilyGroup();
      _applyGroupResponse(res);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _applyGroupResponse(Map<String, dynamic> res) {
    if (!mounted) return;
    setState(() {
      _hasGroup = res['hasGroup'] == true;
      _group = res['group'] is Map
          ? Map<String, dynamic>.from(res['group'] as Map)
          : {};
      _members = (res['members'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    });
  }

  Future<void> _createGroup() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (widget.state.api.isConfigured && widget.state.isLoggedIn) {
        final res = await widget.state.kitchenApi.createFamilyGroup(
          name: _groupNameCtrl.text.trim(),
          nickname: _nicknameCtrl.text.trim(),
        );
        _applyGroupResponse(res);
        await widget.state.syncAllFromServer();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['message']?.toString() ?? 'Đã tạo nhóm gia đình!')),
        );
      } else {
        setState(() {
          _hasGroup = true;
          _group = {
            'name': _groupNameCtrl.text.trim().isEmpty ? 'Bếp Gia đình' : _groupNameCtrl.text.trim(),
            'inviteCode': 'SC2026',
            'isOwner': true,
            'sharedFridgeCount': widget.state.fridgeItems.length,
            'sharedShoppingCount': widget.state.shoppingItems.length,
          };
          _members = [
            {
              'name': _nicknameCtrl.text.trim().isEmpty ? widget.state.displayName : _nicknameCtrl.text.trim(),
              'role': 'OWNER',
              'isMe': true,
            },
          ];
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _joinGroup() async {
    final code = _inviteCodeCtrl.text.trim().toUpperCase();
    if (code.length < 4 || _busy) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập mã mời gồm 4–8 ký tự.')),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      if (widget.state.api.isConfigured && widget.state.isLoggedIn) {
        final res = await widget.state.kitchenApi.joinFamilyGroup(
          inviteCode: code,
          nickname: _nicknameCtrl.text.trim(),
        );
        _applyGroupResponse(res);
        await widget.state.syncAllFromServer();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['message']?.toString() ?? 'Đã tham gia nhóm gia đình!')),
        );
      } else {
        setState(() {
          _hasGroup = true;
          _group = {
            'name': 'Bếp Gia đình ($code)',
            'inviteCode': code,
            'isOwner': false,
            'sharedFridgeCount': widget.state.fridgeItems.length,
            'sharedShoppingCount': widget.state.shoppingItems.length,
          };
          _members = [
            {'name': 'Trưởng nhóm', 'role': 'OWNER', 'isMe': false},
            {
              'name': _nicknameCtrl.text.trim().isEmpty ? widget.state.displayName : _nicknameCtrl.text.trim(),
              'role': 'MEMBER',
              'isMe': true,
            },
          ];
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leaveGroup() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (widget.state.api.isConfigured && widget.state.isLoggedIn) {
        final res = await widget.state.kitchenApi.leaveFamilyGroup();
        _applyGroupResponse(res);
        await widget.state.syncAllFromServer();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['message']?.toString() ?? 'Đã rời nhóm gia đình.')),
        );
      } else {
        setState(() {
          _hasGroup = false;
          _group = {};
          _members = [];
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final inviteCode = (_group['inviteCode'] ?? '').toString();

    return DecorativeScaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('back'),
        ),
        title: const Text('Gia đình dùng chung'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
              children: [
                if (widget.state.api.isConfigured && widget.state.isLoggedIn && _hasGroup)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: LiquidGlassBox(
                      key: const ValueKey('family-live-sync-banner'),
                      level: LiquidGlassLevel.standard,
                      borderRadius: BorderRadius.circular(16),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: widget.state.familyLiveConnected
                                  ? c.success
                                  : c.primary,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.state.familyLiveConnected
                                      ? 'Đồng bộ trực tiếp (SSE Đang bật)'
                                      : 'Đồng bộ gia đình tự động',
                                  style: t.label.copyWith(fontSize: 13),
                                ),
                                if (widget.state.lastFamilySyncSummary != null ||
                                    widget.state.lastFamilySyncAt != null)
                                  Text(
                                    [
                                      if (widget.state.lastFamilySyncSummary != null)
                                        widget.state.lastFamilySyncSummary!,
                                      if (widget.state.lastFamilySyncAt != null)
                                        'Lúc ${widget.state.lastFamilySyncAt!.hour.toString().padLeft(2, '0')}:${widget.state.lastFamilySyncAt!.minute.toString().padLeft(2, '0')}:${widget.state.lastFamilySyncAt!.second.toString().padLeft(2, '0')}',
                                    ].join(' • '),
                                    style: t.caption,
                                  ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Làm mới ngay',
                            onPressed: _loading
                                ? null
                                : () {
                                    widget.state.syncAllFromServer();
                                    _loadGroup();
                                  },
                            icon: SmartCookSvgIcon('refresh', size: 18, color: c.primary),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (!widget.state.api.isConfigured || !widget.state.isLoggedIn)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SmartCookCard(
                      backgroundColor: c.warning.withValues(alpha: 0.12),
                      borderColor: c.warning.withValues(alpha: 0.4),
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        'Đăng nhập tài khoản để đồng bộ Tủ lạnh, Thực đơn & Đi chợ thời gian thực giữa nhiều điện thoại khác nhau.',
                        style: t.caption.copyWith(color: c.textPrimary),
                      ),
                    ),
                  ),
                if (!_hasGroup) ...[
                  LiquidGlassBox(
                    level: LiquidGlassLevel.standard,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Tạo nhóm gia đình mới', style: t.h3),
                        const SizedBox(height: 4),
                        Text(
                          'Hai vợ chồng hoặc bạn cùng nhà có thể dùng chung Tủ lạnh & tích chung Danh sách đi chợ.',
                          style: t.caption,
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _groupNameCtrl,
                          decoration: const InputDecoration(labelText: 'Tên nhóm (VD: Nhà mình)'),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _nicknameCtrl,
                          decoration: const InputDecoration(labelText: 'Biệt danh của bạn (không bắt buộc)'),
                        ),
                        const SizedBox(height: 14),
                        SmartCookButton(
                          key: const ValueKey('family-create-btn'),
                          label: _busy ? 'Đang tạo...' : 'Tạo nhóm & Lấy mã mời',
                          icon: 'community',
                          loading: _busy,
                          onPressed: _busy ? null : _createGroup,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SmartCookCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Tham gia bằng mã mời', style: t.h3),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _inviteCodeCtrl,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(
                            labelText: 'Nhập mã mời 6 ký tự (VD: SC4829)',
                          ),
                        ),
                        const SizedBox(height: 12),
                        SmartCookButton(
                          key: const ValueKey('family-join-btn'),
                          label: 'Tham gia nhóm',
                          icon: 'arrow',
                          secondary: true,
                          onPressed: _busy ? null : _joinGroup,
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  LiquidGlassBox(
                    level: LiquidGlassLevel.standard,
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text((_group['name'] ?? 'Nhóm gia đình').toString(), style: t.h2),
                            ),
                            ScTag('${_members.length} thành viên'),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: c.primarySoft,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: c.primary.withValues(alpha: 0.38)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Mã mời gia đình', style: t.caption.copyWith(color: c.primaryDeep)),
                                    Text(
                                      inviteCode,
                                      style: t.h2.copyWith(color: c.primaryDeep, letterSpacing: 2),
                                    ),
                                  ],
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () async {
                                  final messenger = ScaffoldMessenger.of(context);
                                  await Clipboard.setData(ClipboardData(text: inviteCode));
                                  if (!mounted) return;
                                  messenger.showSnackBar(
                                    SnackBar(content: Text('Đã sao chép mã mời $inviteCode')),
                                  );
                                },
                                icon: SmartCookSvgIcon('copy', size: 15, color: c.primary),
                                label: const Text('Sao chép'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Đang đồng bộ chung ${_group['sharedFridgeCount'] ?? 0} nguyên liệu tủ lạnh & ${_group['sharedShoppingCount'] ?? 0} món đi chợ.',
                          style: t.caption,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const SectionTitle('Thành viên đang đồng bộ'),
                  const SizedBox(height: 8),
                  ..._members.map(
                    (m) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: SmartCookCard(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            SmartCookAvatar(
                              name: (m['name'] ?? 'S').toString(),
                              imagePath: m['avatarUrl']?.toString(),
                              size: 40,
                              radius: 20,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${m['name'] ?? 'Thành viên'}${m['isMe'] == true ? ' (Bạn)' : ''}',
                                    style: t.label,
                                  ),
                                  Text(
                                    m['role'] == 'OWNER' ? 'Trưởng nhóm gia đình' : 'Thành viên dùng chung',
                                    style: t.caption,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SmartCookButton(
                    key: const ValueKey('family-leave-btn'),
                    label: 'Rời nhóm gia đình',
                    icon: 'close',
                    secondary: true,
                    onPressed: _busy ? null : _leaveGroup,
                  ),
                ],
              ],
            ),
    );
  }
}
