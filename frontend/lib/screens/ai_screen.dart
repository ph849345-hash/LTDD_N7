import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/app_theme.dart';
import '../services/image_capture.dart';
import '../services/voice_service.dart';
import '../state/app_state.dart';
import '../widgets/ai_cards.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/horizontal_bar.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/sc_icon.dart';
import 'learning_hub_screen.dart';

class AiScreen extends StatefulWidget {
  const AiScreen({super.key, required this.state});
  final AppState state;

  @override
  State<AiScreen> createState() => _AiScreenState();
}

class _PendingImageAttachment {
  const _PendingImageAttachment({required this.file, required this.bytes});
  final XFile file;
  final Uint8List bytes;
}

class _AiScreenState extends State<AiScreen> {
  final input = TextEditingController();
  final FocusNode _inputFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _picker = ImagePicker();
  List<String> _lastScannedItems = [];
  _PendingImageAttachment? _pendingImage;
  bool _showPlusMenu = false;
  final messages = <_ChatMessage>[
    _ChatMessage(
      'ai',
      'Xin chào! Mình là Trợ lý AI SmartCook.\n\nMình có thể cùng bạn:\n• Gợi ý món ăn từ nguyên liệu tủ lạnh\n• Đề xuất nguyên liệu thay thế phù hợp\n• Xử lý sự cố nấu ăn (mặn, khét, chua...)\n• Trò chuyện, chia sẻ và quét ảnh tủ lạnh thực tế.',
      displayText:
          '👋 Xin chào! Mình là **Trợ lý AI SmartCook**.\n\n✨ Mình có thể cùng bạn:\n• 🍳 **Gợi ý món ăn** từ nguyên liệu tủ lạnh\n• 🔄 **Thay thế nguyên liệu** phù hợp khẩu vị & ngân sách\n• 🛟 **Xử lý sự cố nấu ăn** (mặn, khét, chua...)\n• 💬 **Trò chuyện tâm sự** hoặc 📸 **quét ảnh tủ lạnh** thực tế.',
    ),
  ];
  bool sending = false;
  bool _listening = false;
  bool _voiceTtsEnabled = false;
  String? _activeSessionId;
  String? _lastProvider;
  List<String> _followUpSuggestions = const [];

  static const List<String> _ecosystemShortcuts = [
    'Lập thực đơn 7 ngày cho 2 người, ưu tiên món Việt lành mạnh',
    'Sáng nay mình ăn 1 ổ bánh mì thịt và 1 ly cà phê sữa',
    'Mình muốn học làm bánh từ cơ bản',
    'Thống kê dinh dưỡng hôm nay của mình',
    'Viết bài chia sẻ món cá hồi áp chảo lên cộng đồng',
  ];

  static const List<String> _quickUseCases = [
    'Hôm nay nấu gì?',
    'Gợi ý từ nguyên liệu',
    'Nhận diện ảnh tủ lạnh',
    'Sơ chế nguyên liệu',
    'Thay thế nguyên liệu',
    'Cứu món mặn/cháy',
    'Món theo ngân sách',
    'Thực đơn gia đình',
  ];

  @override
  void initState() {
    super.initState();
    smartCookVoiceService.refreshCapabilities();
    _restoreLatestConversationIfNeeded();
  }

  @override
  void dispose() {
    smartCookVoiceService.stopSpeaking();
    input.dispose();
    _inputFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _restoreLatestConversationIfNeeded() async {
    if (!widget.state.api.isConfigured || !widget.state.isLoggedIn || _activeSessionId != null) {
      return;
    }
    try {
      final list = await widget.state.api.getAiConversations();
      if (!mounted || list.isEmpty || messages.length > 1 || _activeSessionId != null) {
        return;
      }
      final first = list.first;
      final sid = (first is Map ? (first['id'] ?? first['conversationId']) : null)?.toString();
      if (sid != null && sid.isNotEmpty) {
        await _loadConversation(sid);
      }
    } catch (_) {}
  }

  void _startNewConversation() {
    smartCookVoiceService.stopSpeaking();
    setState(() {
      _activeSessionId = null;
      _followUpSuggestions = const [];
      _lastProvider = null;
      _pendingImage = null;
      _showPlusMenu = false;
      messages
        ..clear()
        ..add(
          _ChatMessage(
            'ai',
            'Xin chào! Mình là Trợ lý AI SmartCook.\n\nMình có thể cùng bạn:\n• Gợi ý món ăn từ nguyên liệu tủ lạnh\n• Đề xuất nguyên liệu thay thế phù hợp\n• Xử lý sự cố nấu ăn (mặn, khét, chua...)\n• Trò chuyện, chia sẻ và quét ảnh tủ lạnh thực tế.',
            displayText:
                '👋 Xin chào! Mình là **Trợ lý AI SmartCook**.\n\n✨ Mình có thể cùng bạn:\n• 🍳 **Gợi ý món ăn** từ nguyên liệu tủ lạnh\n• 🔄 **Thay thế nguyên liệu** phù hợp khẩu vị & ngân sách\n• 🛟 **Xử lý sự cố nấu ăn** (mặn, khét, chua...)\n• 💬 **Trò chuyện tâm sự** hoặc 📸 **quét ảnh tủ lạnh & bữa ăn** thực tế.',
          ),
        );
    });
  }

  Future<void> _openConversationHistorySheet() async {
    if (!widget.state.api.isConfigured || !widget.state.isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đăng nhập để xem và tiếp tục lịch sử hội thoại AI trên máy chủ.')),
      );
      return;
    }
    List<dynamic> list = const [];
    try {
      list = await widget.state.api.getAiConversations();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
      return;
    }
    if (!mounted) return;
    final c = context.scColors;
    final t = context.scText;

    await SmartCookBottomSheet.show<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => LiquidGlassBox(
          level: LiquidGlassLevel.modal,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text('Lịch sử hội thoại SmartCook AI', style: t.h3)),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _startNewConversation();
                    },
                    icon: const SmartCookSvgIcon('plus', size: 15),
                    label: const Text('Tạo mới'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Text('Chưa có hội thoại nào được lưu.', style: t.bodySmall),
                )
              else
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.5),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: list.length,
                    separatorBuilder: (_, __) => Divider(color: c.divider, height: 1),
                    itemBuilder: (_, idx) {
                      final conv = Map<String, dynamic>.from(list[idx] as Map);
                      final sid = conv['id']?.toString() ?? '';
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: SmartCookSvgIcon('ai', size: 18, color: c.primary),
                        title: Text(
                          conv['title']?.toString() ?? 'Cuộc trò chuyện',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodyMedium.copyWith(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${conv['messageCount'] ?? 0} tin nhắn',
                          style: t.caption,
                        ),
                        onTap: () async {
                          Navigator.pop(ctx);
                          await _loadConversation(sid);
                        },
                        trailing: IconButton(
                          icon: SmartCookSvgIcon('trash', size: 16, color: c.error),
                          onPressed: () async {
                            try {
                              await widget.state.api.deleteAiConversation(sid);
                              list = list.where((e) => (e as Map)['id']?.toString() != sid).toList();
                              if (_activeSessionId == sid) _startNewConversation();
                              setSheetState(() {});
                            } catch (_) {}
                          },
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _loadConversation(String sessionId) async {
    setState(() {
      sending = true;
      _showPlusMenu = false;
    });
    try {
      final rawMsgs = await widget.state.api.getAiConversationMessages(sessionId);
      final restored = <_ChatMessage>[];
      for (final row in rawMsgs) {
        if (row is! Map) continue;
        final role = row['role']?.toString() == 'user' ? 'user' : 'ai';
        final plain = row['content']?.toString() ?? '';
        final rich = row['richContent']?.toString() ?? plain;
        final meta = row['metadata'] is Map ? Map<String, dynamic>.from(row['metadata'] as Map) : null;
        final cards = (meta?['cards'] as List<dynamic>?)
            ?.whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        final rawAtts = (row['imageAttachments'] as List<dynamic>?) ??
            (meta?['imageAttachments'] as List<dynamic>? ?? const []);
        final imgUrls = rawAtts
            .map((e) => e is Map ? e['url']?.toString() : e?.toString())
            .whereType<String>()
            .where((u) => u.trim().isNotEmpty)
            .toList();
        final actionPreview = row['actionPreview'] is Map
            ? Map<String, dynamic>.from(row['actionPreview'] as Map)
            : null;
        restored.add(_ChatMessage(
          role,
          plain,
          displayText: rich,
          imageUrls: imgUrls,
          cardType: meta?['cardType']?.toString(),
          cards: cards,
          actionPreview: actionPreview,
          timerSuggestion: meta?['timerSuggestion'] is Map
              ? Map<String, dynamic>.from(meta!['timerSuggestion'] as Map)
              : null,
          deepLink: meta?['deepLink']?.toString(),
        ));
      }
      if (mounted && restored.isNotEmpty) {
        setState(() {
          _activeSessionId = sessionId;
          messages
            ..clear()
            ..addAll(restored);
        });
        _scrollToBottom();
      }
    } catch (_) {}
    if (mounted) setState(() => sending = false);
  }

  Future<void> _toggleVoiceInput() async {
    if (sending) return;
    if (_listening) {
      setState(() => _listening = false);
      return;
    }
    setState(() {
      _showPlusMenu = false;
      _listening = true;
    });
    await smartCookVoiceService.refreshCapabilities();
    final outcome = await smartCookVoiceService.listenVietnameseWithFeedback();
    if (!mounted) return;
    setState(() => _listening = false);
    if (!outcome.hasText) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            outcome.errorMessage ??
                'Chưa nhận được giọng nói hoặc chưa cấp quyền Microphone. Bạn có thể thử lại hoặc nhập trực tiếp nhé!',
          ),
        ),
      );
      return;
    }
    final cleanSpoken = outcome.text!.trim();
    final current = input.text.trimRight();
    final nextText = current.isEmpty ? cleanSpoken : '$current $cleanSpoken';
    input.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: nextText.length),
    );
    _inputFocusNode.requestFocus();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Map<String, dynamic> _buildAiContext() {
    final activeFridge = widget.state.fridgeItems.where((f) => !f.isExpired).toList();
    final expiring = activeFridge
        .where((f) => f.daysLeft >= 0 && f.daysLeft <= 3)
        .map((f) => f.name)
        .toList();
    return {
      'fridge': activeFridge
          .map((f) => {
                'name': f.name,
                'quantity': f.quantity,
                'unit': f.unit,
                'daysLeft': f.daysLeft,
              })
          .toList(),
      'expiring': expiring,
      'budget': widget.state.weeklyBudget,
      'members': widget.state.familyServingCount,
      'likes': widget.state.dietaryPreferences.likes.toList(),
      'diets': widget.state.allFamilyDiets.toList(),
      'allergies': widget.state.allFamilyAllergies.toList(),
      'dislikes': widget.state.allFamilyDislikes.toList(),
      'audiences': widget.state.allFamilySpecialAudiences.toList(),
      if (_lastScannedItems.isNotEmpty) 'recentScanned': _lastScannedItems,
    };
  }

  List<Map<String, String>> _buildHistoryPayload() {
    final nonGreeting = messages.length <= 1 ? <_ChatMessage>[] : messages.sublist(1);
    final tail = nonGreeting.length > 6
        ? nonGreeting.sublist(nonGreeting.length - 6)
        : nonGreeting;
    return tail
        .map((m) => {'role': m.role, 'text': m.text})
        .toList();
  }

  String _fmtMoney(int amount) {
    final s = amount.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return '${buf.toString()} đ';
  }

  String _localFallbackReply(String rawText) {
    final q = rawText.toLowerCase();
    final activeFridge = widget.state.fridgeItems.where((f) => !f.isExpired).toList();
    final allergies = widget.state.allFamilyAllergies;
    final dislikes = widget.state.allFamilyDislikes;
    final safeNames = activeFridge
        .map((f) => f.name)
        .where((n) => !allergies.any((a) => n.toLowerCase().contains(a.toLowerCase())))
        .toList();
    final expiring = activeFridge
        .where((f) => f.daysLeft >= 0 && f.daysLeft <= 3)
        .map((f) => f.name)
        .toList();
    final members = widget.state.familyServingCount;
    final budget = widget.state.weeklyBudget;

    final notes = StringBuffer();
    if (allergies.isNotEmpty) {
      notes.write('\n⚠️ Đã tránh nguyên liệu dị ứng: ${allergies.join(', ')}.');
    }
    if (dislikes.isNotEmpty) {
      notes.write('\n🙅 Lưu ý món không thích: ${dislikes.join(', ')}.');
    }

    if (q.contains('buồn') || q.contains('mệt') || q.contains('stress') || q.contains('chán') || q.contains('áp lực')) {
      return '💛 Nghe bạn chia sẻ như vậy, mình thật sự đồng cảm và ở đây lắng nghe bạn nhé. '
          '**Không sao đâu nếu hôm nay mọi thứ hơi quá sức** — bạn cứ cho phép bản thân chậm lại và nghỉ ngơi một chút.\n\n'
          '🌿 Bạn có muốn kể thêm cho mình nghe chuyện gì làm bạn thấy buồn hoặc mệt không? ☕ Khi nào muốn khuây khỏa hay cần gợi ý món gì ấm bụng, cứ nhắn mình nhé.';
    }
    if (q.contains('sơ chế')) {
      return '🔪 **Mẹo sơ chế nhanh & sạch:**\n\n'
          '• **Cá & hải sản:** rửa với muối và vài lát gừng hoặc rượu trắng 5 phút để khử tanh.\n'
          '• **Thịt heo, bò:** rửa nhanh nước muối loãng, thấm khô rồi thái ngang thớ cho mềm.\n'
          '• **Rau củ:** ngâm nước muối loãng 10 phút, rửa sạch dưới vòi nước rồi để ráo.${notes.toString()}';
    }
    if (q.contains('mặn') || q.contains('cháy') || q.contains('khét') || q.contains('cứu')) {
      return '🛟 Cách cứu món nhanh:\n\n'
          '• **Bị mặn:** thêm vài lát khoai tây hoặc đậu hũ đun 5 phút, hoặc châm thêm nước sôi cùng chút nước cốt chanh.\n'
          '• **Bị cháy hoặc khét:** chuyển ngay phần thức ăn phía trên sang nồi sạch (không cạo đáy), thêm vài lát hành hoặc gừng để át mùi.${notes.toString()}';
    }
    if (q.contains('thay thế')) {
      return '🔄 **Gợi ý thay thế tiết kiệm:**\n\n'
          '• **Thịt bò:** thay bằng thịt heo nạc hoặc ức gà (thường tiết kiệm hơn khoảng **35%**).\n'
          '• **Cá hồi:** thay bằng cá basa hoặc cá thu (thường tiết kiệm hơn khoảng **50%**).\n'
          '• **Kem tươi:** thay bằng sữa tươi không đường nấu nhẹ với chút bơ.${notes.toString()}';
    }
    if (q.contains('ngân sách') || q.contains('tiết kiệm')) {
      final perDay = (budget / 7).round();
      return '💰 Gợi ý theo ngân sách tuần **${_fmtMoney(budget)}** ($members người ≈ **${_fmtMoney(perDay)}/ngày**):\n\n'
          '• **Đạm hợp túi tiền:** trứng, đậu hũ, cá basa, thịt heo nạc.\n'
          '• **Mẹo tiết kiệm:** kết hợp rau củ theo mùa cùng nguyên liệu sẵn có trong tủ lạnh để giảm chi phí đi chợ.${notes.toString()}';
    }
    if (q.contains('gia đình') || q.contains('thực đơn')) {
      return '👨‍👩‍👧 **Thực đơn gợi ý cho gia đình $members người** (ngân sách **${_fmtMoney(budget)}/tuần**):\n\n'
          '• **Sáng:** cháo, bún hoặc trứng ốp la nhanh gọn.\n'
          '• **Trưa & Tối:** 1 món mặn + 1 món canh + rau xào hoặc luộc cân bằng dinh dưỡng.${notes.toString()}';
    }
    if (q.contains('vừa quét') || q.contains('nguyên liệu') || q.contains('tủ lạnh') || q.contains('hôm nay nấu') || q.contains('nên nấu') || q.contains('ăn gì')) {
      final list = _lastScannedItems.isNotEmpty && q.contains('vừa quét')
          ? _lastScannedItems
          : safeNames;
      final expNote = expiring.isNotEmpty ? '\n⏰ **Ưu tiên dùng sớm:** ${expiring.join(', ')}.' : '';
      if (list.isEmpty) {
        return '🍳 Gợi ý cho $members người hôm nay:$expNote\n\n'
            'Tủ lạnh hiện đang trống nên bạn có thể tham khảo **3 món dễ mua nguyên liệu**:\n'
            '1. **Trứng chiên cà chua & hành lá** (15 phút)\n'
            '2. **Canh rau củ nấu thịt bằm hoặc đậu hũ** thanh mát (20 phút)\n'
            '3. **Rau cải xào tỏi** lửa lớn giữ độ giòn (12 phút)${notes.toString()}';
      }
      final preview = list.take(5).join(', ');
      return '🍳 Gợi ý cho $members người từ nguyên liệu hiện có (**$preview**):$expNote\n\n'
          '1. **Món mặn xào nhanh** cùng hành tỏi hoặc vài lát gừng cho dậy vị (15 phút)\n'
          '2. **Canh rau củ thanh mát** tận dụng đồ tươi trong tủ (20 phút)\n'
          '3. **Món chiên hoặc rim nhẹ** ăn kèm cơm nóng (18 phút)${notes.toString()}';
    }
    return '✨ Mình là **Trợ lý AI SmartCook**! Tủ lạnh hiện có **${safeNames.length} nguyên liệu** phù hợp cho $members người. Bạn có thể trò chuyện thoải mái hoặc chọn nhanh các gợi ý bên dưới.${notes.toString()}';
  }

  Future<void> _send([String? preset]) async {
    final pending = preset == null ? _pendingImage : null;
    final rawText = (preset ?? input.text).trim();
    if ((rawText.isEmpty && pending == null) || sending) return;

    final effectiveText = rawText.isEmpty ? 'Phân tích hình ảnh mình vừa gửi' : rawText;
    final historyPayload = _buildHistoryPayload();

    final userMsgIndex = messages.length;
    setState(() {
      messages.add(_ChatMessage(
        'user',
        effectiveText,
        imageBytes: pending?.bytes,
      ));
      if (preset == null) {
        input.clear();
        _pendingImage = null;
      }
      _showPlusMenu = false;
      sending = true;
    });
    _scrollToBottom();

    if (!widget.state.api.isConfigured) {
      final reply = pending != null
          ? '📷 Đã nhận hình ảnh trong chế độ Demo Local. Kết nối Backend Spring Boot để phân tích ảnh bằng AI Vision nhé!'
          : _localFallbackReply(effectiveText);
      if (mounted) {
        setState(() {
          messages.add(_ChatMessage('ai', reply));
          _lastProvider = 'local';
          _followUpSuggestions = const [];
          sending = false;
        });
        _scrollToBottom();
      }
      return;
    }

    try {
      List<String>? uploadedUrls;
      if (pending != null) {
        final uploadRes = await widget.state.api.uploadAiChatImage(pending.file);
        final imgUrl = uploadRes['imageUrl']?.toString();
        if (imgUrl != null && imgUrl.isNotEmpty) {
          uploadedUrls = [imgUrl];
          if (mounted && userMsgIndex < messages.length) {
            setState(() {
              messages[userMsgIndex] = messages[userMsgIndex].copyWith(imageUrls: uploadedUrls);
            });
          }
        }
      }

      final res = await widget.state.api.chatWithAi(
        effectiveText,
        context: _buildAiContext(),
        history: historyPayload,
        sessionId: _activeSessionId,
        imageUrls: uploadedUrls,
      );
      final answer = (res['reply'] ?? res['message'] ?? _localFallbackReply(effectiveText)).toString();
      final richAnswer = (res['richReply'] ?? answer).toString();
      final provider = res['provider']?.toString();
      final sid = (res['sessionId'] ?? res['conversationId'])?.toString();
      final cardType = res['cardType']?.toString();
      final cards = (res['cards'] as List<dynamic>?)
          ?.whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final actionPreview = res['actionPreview'] is Map
          ? Map<String, dynamic>.from(res['actionPreview'] as Map)
          : null;
      final timerSuggestion = res['timerSuggestion'] is Map
          ? Map<String, dynamic>.from(res['timerSuggestion'] as Map)
          : null;
      final deepLink = res['deepLink']?.toString();
      final dynamicChips = (res['suggestions'] as List<dynamic>? ?? [])
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .take(3)
          .toList();
      if (mounted) {
        setState(() {
          if (sid != null && sid.isNotEmpty) _activeSessionId = sid;
          messages.add(_ChatMessage(
            'ai',
            answer,
            displayText: richAnswer,
            cardType: cardType,
            cards: cards,
            actionPreview: actionPreview,
            timerSuggestion: timerSuggestion,
            deepLink: deepLink,
          ));
          _lastProvider = provider;
          _followUpSuggestions = dynamicChips;
          sending = false;
        });
        _scrollToBottom();
        if (_voiceTtsEnabled) {
          smartCookVoiceService.speak(answer);
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          messages.add(_ChatMessage('ai', _localFallbackReply(effectiveText)));
          _lastProvider = 'local';
          _followUpSuggestions = const [];
          sending = false;
        });
        _scrollToBottom();
      }
    }
  }

  Future<void> _pickChatAttachmentImage(ImageSource source) async {
    if (sending) return;
    setState(() => _showPlusMenu = false);
    final picked = await pickSmartCookImage(
      context,
      _picker,
      source: source,
      imageQuality: 88,
      maxWidth: 1600,
    );
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    setState(() {
      _pendingImage = _PendingImageAttachment(file: picked, bytes: bytes);
    });
    _inputFocusNode.requestFocus();
  }

  Future<void> _openPhotoModeChooser() async {
    if (sending) return;
    setState(() => _showPlusMenu = false);
    final c = context.scColors;
    final t = context.scText;
    final action = await SmartCookBottomSheet.show<String>(
      context: context,
      wrapWithGlassFrame: true,
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 14),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: SmartCookSvgIcon('image', color: c.primary),
            title: Text('Chọn ảnh từ thư viện (đính kèm vào chat)', style: t.label),
            subtitle: Text('Xem trước ảnh, có thể hỏi kèm nội dung trước khi gửi', style: t.caption),
            onTap: () => Navigator.pop(ctx, 'gallery_attach'),
          ),
          ListTile(
            leading: SmartCookSvgIcon('camera', color: c.primary),
            title: Text('Chụp ảnh mới bằng Camera (đính kèm vào chat)', style: t.label),
            subtitle: Text('Xem trước ảnh món ăn/nguyên liệu trước khi gửi', style: t.caption),
            onTap: () => Navigator.pop(ctx, 'camera_attach'),
          ),
          Divider(color: c.divider, height: 1),
          ListTile(
            leading: SmartCookSvgIcon('fridge', color: c.primary),
            title: Text('Quét nguyên liệu tủ lạnh', style: t.label),
            subtitle: Text('Nhận diện thực phẩm tươi/sắp hỏng & lưu nhanh vào tủ', style: t.caption),
            onTap: () => Navigator.pop(ctx, 'fridge'),
          ),
          ListTile(
            leading: SmartCookSvgIcon('heart-pulse', color: c.primary),
            title: Text('Quét ảnh bữa ăn (tính Calo & Macro)', style: t.label),
            subtitle: Text('Ước tính dinh dưỡng và tạo thẻ Nhật ký ăn uống', style: t.caption),
            onTap: () => Navigator.pop(ctx, 'meal'),
          ),
        ],
      ),
    );
    if (action == 'gallery_attach') {
      await _pickChatAttachmentImage(ImageSource.gallery);
    } else if (action == 'camera_attach') {
      await _pickChatAttachmentImage(ImageSource.camera);
    } else if (action == 'fridge') {
      await _uploadIngredientPhoto();
    } else if (action == 'meal') {
      await _uploadMealNutritionPhoto();
    }
  }

  Future<void> _uploadMealNutritionPhoto() async {
    if (sending) return;
    final c = context.scColors;
    final t = context.scText;
    final source = await SmartCookBottomSheet.show<ImageSource>(
      context: context,
      wrapWithGlassFrame: true,
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 14),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: SmartCookSvgIcon('camera', color: c.primary),
            title: Text('Chụp ảnh món ăn vừa nấu', style: t.label),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: SmartCookSvgIcon('image', color: c.primary),
            title: Text('Chọn ảnh món ăn từ thư viện', style: t.label),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
        ],
      ),
    );
    if (source == null || !mounted) return;
    final picked = await pickSmartCookImage(
      context,
      _picker,
      source: source,
      imageQuality: 88,
      maxWidth: 1600,
    );
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;

    final userMsgIdx = messages.length;
    setState(() {
      messages.add(_ChatMessage(
        'user',
        'Đã gửi ảnh bữa ăn để AI ước tính dinh dưỡng.',
        imageBytes: bytes,
      ));
      sending = true;
    });
    _scrollToBottom();

    if (!widget.state.api.isConfigured || !widget.state.isLoggedIn) {
      if (mounted) {
        setState(() {
          messages.add(_ChatMessage(
            'ai',
            'Để phân tích ảnh bữa ăn thành phẩm bằng Vision AI và lưu vào Nhật ký dinh dưỡng, hãy kết nối máy chủ SmartCook Backend.',
          ));
          sending = false;
        });
        _scrollToBottom();
      }
      return;
    }

    try {
      final res = await widget.state.api.recognizeMealNutrition(
        picked,
        sessionId: _activeSessionId,
        userMessage: 'Đã gửi ảnh bữa ăn để AI ước tính dinh dưỡng.',
      );
      final sid = res['sessionId']?.toString();
      final savedUrl = res['imageUrl']?.toString();
      final dish = res['dishName']?.toString() ?? 'Bữa ăn vừa chụp';
      final disclaimer = res['disclaimer']?.toString() ??
          'Số liệu dinh dưỡng từ ảnh là ước tính tham khảo theo khẩu phần tiêu chuẩn.';
      final actionPreview = res['actionPreview'] is Map
          ? Map<String, dynamic>.from(res['actionPreview'] as Map)
          : null;
      final totals = res['totals'] is Map ? Map<String, dynamic>.from(res['totals'] as Map) : {};
      final rich = '🍽️ **Nhận diện món ăn:** **$dish**\n'
          '• Năng lượng ước tính: **${totals['calories'] ?? 0} kcal** • Đạm **${totals['protein'] ?? 0}g** • Carb **${totals['carb'] ?? 0}g** • Béo **${totals['fat'] ?? 0}g**\n'
          '⚠️ *$disclaimer*\n👇 Bạn hãy chỉnh khẩu phần và bấm **Lưu Nhật Ký** bên dưới nếu muốn ghi nhận nhé!';
      if (mounted) {
        setState(() {
          if (sid != null && sid.isNotEmpty) _activeSessionId = sid;
          if (savedUrl != null && savedUrl.isNotEmpty && userMsgIdx < messages.length) {
            messages[userMsgIdx] = messages[userMsgIdx].copyWith(imageUrls: [savedUrl]);
          }
          messages.add(_ChatMessage(
            'ai',
            rich.replaceAll('**', ''),
            displayText: rich,
            actionPreview: actionPreview,
          ));
          sending = false;
        });
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          messages.add(_ChatMessage('ai', 'Chưa phân tích được ảnh bữa ăn: ${e.toString().replaceFirst('Exception: ', '')}'));
          sending = false;
        });
        _scrollToBottom();
      }
    }
  }

  Future<void> _uploadIngredientPhoto() async {
    if (sending) return;
    final c = context.scColors;
    final t = context.scText;
    final source = await SmartCookBottomSheet.show<ImageSource>(
      context: context,
      wrapWithGlassFrame: true,
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 14),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: SmartCookSvgIcon('camera', color: c.primary),
            title: Text('Chụp ảnh nguyên liệu bằng Camera', style: t.label),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: SmartCookSvgIcon('image', color: c.primary),
            title: Text('Chọn ảnh từ thư viện', style: t.label),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
        ],
      ),
    );
    if (source == null || !mounted) return;
    final picked = await pickSmartCookImage(
      context,
      _picker,
      source: source,
      imageQuality: 88,
      maxWidth: 1800,
    );
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;

    final userMsgIdx = messages.length;
    setState(() {
      messages.add(_ChatMessage(
        'user',
        'Đã gửi ảnh nguyên liệu để AI phân tích.',
        imageBytes: bytes,
      ));
      sending = true;
    });
    _scrollToBottom();

    try {
      String? sid;
      String? savedUrl;
      Map<String, dynamic>? actionPreview;
      List<dynamic> rawSuggested = const [];

      if (widget.state.api.isConfigured && widget.state.isLoggedIn) {
        final res = await widget.state.api.recognizeIngredients(
          picked,
          stagePreview: true,
          persistToChat: true,
          sessionId: _activeSessionId,
          userMessage: 'Đã gửi ảnh nguyên liệu để AI phân tích.',
        );
        sid = res['sessionId']?.toString();
        savedUrl = res['imageUrl']?.toString();
        if (res['actionPreview'] is Map) {
          actionPreview = Map<String, dynamic>.from(res['actionPreview'] as Map);
        }
        rawSuggested = res['suggestedItems'] as List<dynamic>? ?? [];
        final items = rawSuggested
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        final edible = items.where((e) => e['edible'] != false).toList();
        final summary = items.isEmpty
            ? 'Chưa nhận diện được nguyên liệu rõ ràng từ ảnh.'
            : '🥬 **Mình nhận thấy trong ảnh có:**\n${items.map((e) {
                final fs = e['freshnessStatus']?.toString() ?? 'tuoi';
                final tag = fs == 'hong'
                    ? ' *[Có dấu hiệu hỏng - không nên dùng]*'
                    : (fs == 'sap_hong' ? ' *[Sắp hỏng - nên dùng ngay]*' : '');
                return '• **${e['name']}** (${e['quantity']} ${e['unit']})$tag';
              }).join('\n')}\n\nBạn có thể hỏi mình cách nấu ngay với ${edible.isEmpty ? 'các món phù hợp' : 'những món còn ăn được'} này!';
        if (mounted) {
          setState(() {
            if (sid != null && sid.isNotEmpty) _activeSessionId = sid;
            if (savedUrl != null && savedUrl.isNotEmpty && userMsgIdx < messages.length) {
              messages[userMsgIdx] = messages[userMsgIdx].copyWith(imageUrls: [savedUrl]);
            }
            if (edible.isNotEmpty) {
              _lastScannedItems = edible.map((e) => e['name'].toString()).toList();
            }
            messages.add(_ChatMessage(
              'ai',
              summary.replaceAll('**', '').replaceAll('*', ''),
              displayText: summary,
              actionPreview: actionPreview,
            ));
            sending = false;
          });
          _scrollToBottom();
        }
        return;
      }

      final items = await widget.state.recognizeIngredients(picked);
      final edible = items.where((e) => !e.isSpoiled).toList();
      final summary = items.isEmpty
          ? 'Chưa nhận diện được nguyên liệu rõ ràng từ ảnh.'
          : 'Mình nhận thấy trong ảnh có:\n${items.map((e) {
              final tag = e.isSpoiled
                  ? ' [Có dấu hiệu hỏng - không nên dùng]'
                  : (e.isNearlySpoiled || e.isExpiringSoon ? ' [Sắp hỏng - nên dùng ngay]' : '');
              return '• ${e.name} (${e.quantity} ${e.unit})$tag';
            }).join('\n')}\n\nBạn có thể hỏi mình cách nấu ngay với ${edible.isEmpty ? 'các món phù hợp' : 'những món còn ăn được'} này!';
      if (mounted) {
        setState(() {
          if (edible.isNotEmpty) {
            _lastScannedItems = edible.map((e) => e.name).toList();
          }
          messages.add(_ChatMessage('ai', summary));
          sending = false;
        });
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          messages.add(_ChatMessage('ai', 'Không thể phân tích ảnh lúc này: ${e.toString().replaceFirst('Exception: ', '')}'));
          sending = false;
        });
        _scrollToBottom();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;

    return DecorativeScaffold(
      decorationOpacity: 0.55,
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('back'),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Trợ lý bếp AI', style: t.h3),
            Text('Tư vấn công thức & xử lý món ăn', style: t.caption),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Cuộc trò chuyện mới',
            constraints: const BoxConstraints(),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            onPressed: sending ? null : _startNewConversation,
            icon: SmartCookSvgIcon('plus', size: 18, color: c.textPrimary),
          ),
          IconButton(
            tooltip: 'Lịch sử hội thoại AI',
            constraints: const BoxConstraints(),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            onPressed: _openConversationHistorySheet,
            icon: SmartCookSvgIcon('recipe', size: 18, color: c.textPrimary),
          ),
          IconButton(
            tooltip: _voiceTtsEnabled ? 'Tắt đọc câu trả lời' : 'Bật đọc câu trả lời bằng giọng nói',
            constraints: const BoxConstraints(),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            onPressed: () {
              setState(() => _voiceTtsEnabled = !_voiceTtsEnabled);
              if (!_voiceTtsEnabled) smartCookVoiceService.stopSpeaking();
            },
            icon: SmartCookSvgIcon(
              'play',
              size: 17,
              color: _voiceTtsEnabled ? c.primary : c.textSecondary,
            ),
          ),
          IconButton(
            tooltip: 'Lộ trình học nấu ăn',
            constraints: const BoxConstraints(),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            onPressed: () => Navigator.push(
              context,
              smartCookPageRoute(context, LearningHubScreen(state: widget.state)),
            ),
            icon: SmartCookSvgIcon('badge-check', size: 18, color: c.primary),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ScTag(
              widget.state.demoMode
                  ? 'AI LOCAL'
                  : (_lastProvider == 'gemini'
                      ? 'GEMINI AI'
                      : (_lastProvider == 'fallback' ? 'AI FALLBACK' : 'AI SPRING BOOT')),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 6, 16, 4),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: c.primarySoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                SmartCookSvgIcon('ai', size: 18, color: c.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Mọi API Key AI được quản lý an toàn tại Backend Spring Boot.',
                    style: t.caption.copyWith(color: c.primaryDeep),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () {
                if (_showPlusMenu) {
                  setState(() => _showPlusMenu = false);
                }
                FocusScope.of(context).unfocus();
              },
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(16),
                itemCount: messages.length,
                itemBuilder: (context, i) {
                  final m = messages[i];
                  final isUser = m.role == 'user';
                  return Align(
                    alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.sizeOf(context).width * 0.85,
                      ),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isUser ? c.primary : c.surface,
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(18),
                          topRight: const Radius.circular(18),
                          bottomLeft: Radius.circular(isUser ? 18 : 4),
                          bottomRight: Radius.circular(isUser ? 4 : 18),
                        ),
                        border: isUser ? null : Border.all(color: c.divider),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!isUser) ...[
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SmartCookSvgIcon('chef-hat', size: 14, color: c.primary),
                                const SizedBox(width: 5),
                                Text('SmartCook AI', style: t.caption.copyWith(color: c.primary)),
                              ],
                            ),
                            const SizedBox(height: 6),
                          ],
                          if (isUser && (m.imageBytes != null || m.imageUrls.isNotEmpty)) ...[
                            for (final idx in List.generate(
                              m.imageUrls.isNotEmpty ? m.imageUrls.length : 1,
                              (k) => k,
                            ))
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: SmartCookFoodImage(
                                  imagePath: idx < m.imageUrls.length
                                      ? (widget.state.api.resolveMediaUrl(m.imageUrls[idx]) ?? m.imageUrls[idx])
                                      : '',
                                  imageBytes: idx == 0 ? m.imageBytes : null,
                                  title: 'Ảnh người dùng gửi',
                                  width: 220,
                                  height: 150,
                                  borderRadius: 12,
                                  showAiBadge: false,
                                ),
                              ),
                          ],
                          isUser
                              ? Text(
                                  m.text,
                                  style: t.bodyMedium.copyWith(
                                    color: c.buttonPrimaryFg,
                                    height: 1.4,
                                  ),
                                )
                              : FormattedAiMessage(text: m.displayText),
                          if (!isUser &&
                              (m.cards?.isNotEmpty == true ||
                                  m.timerSuggestion != null ||
                                  m.deepLink != null))
                            AiResponseCardsSection(
                              state: widget.state,
                              cardType: m.cardType,
                              cards: m.cards ?? const [],
                              timerSuggestion: m.timerSuggestion,
                              deepLink: m.deepLink,
                              onSendQuickMessage: _send,
                            ),
                          if (!isUser && m.actionPreview != null)
                            AiActionPreviewCard(
                              state: widget.state,
                              actionPreview: m.actionPreview!,
                              onActionUpdated: (updated) {
                                setState(() {
                                  messages[i] = m.copyWith(actionPreview: updated);
                                });
                              },
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          if (sending)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: c.primary),
                  ),
                  const SizedBox(width: 10),
                  Text('AI đang phân tích...', style: t.bodySmall),
                ],
              ),
            ),
          if (MediaQuery.viewInsetsOf(context).bottom <= 100)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('GỢI Ý CÂU HỎI NHANH', style: t.caption.copyWith(letterSpacing: 0.7)),
                  const SizedBox(height: 6),
                  if (_followUpSuggestions.isNotEmpty) ...[
                    SmartCookHorizontalStrip.children(
                      spacing: 6,
                      children: _followUpSuggestions
                          .map(
                            (s) => ActionChip(
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              avatar: SmartCookSvgIcon('ai', size: 14, color: c.primary),
                              label: Text(
                                s,
                                style: t.caption.copyWith(
                                  color: c.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              backgroundColor: c.primarySoft,
                              side: BorderSide(color: c.primary.withValues(alpha: 0.35)),
                              onPressed: sending ? null : () => _send(s),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 6),
                  ],
                  if (_lastScannedItems.isNotEmpty) ...[
                    SizedBox(
                      width: double.infinity,
                      child: ActionChip(
                        avatar: SmartCookSvgIcon('spark', size: 15, color: c.primary),
                        label: Text(
                          'Nấu gì với các nguyên liệu vừa quét?',
                          style: t.caption.copyWith(color: c.primary, fontWeight: FontWeight.w700),
                        ),
                        backgroundColor: c.primarySoft,
                        side: BorderSide(color: c.primary.withValues(alpha: 0.4)),
                        onPressed: sending
                            ? null
                            : () => _send(
                                  'Nấu gì với các nguyên liệu vừa quét: ${_lastScannedItems.join(', ')}',
                                ),
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  SmartCookHorizontalStrip(
                    height: 36,
                    spacing: 6,
                    itemCount: _ecosystemShortcuts.length,
                    itemBuilder: (_, idx) {
                      final prompt = _ecosystemShortcuts[idx];
                      final shortLabel = switch (idx) {
                        0 => '📅 Lập thực đơn tuần AI',
                        1 => '🍽️ Ghi nhận bữa ăn',
                        2 => '🎓 Học nấu ăn & Quiz',
                        3 => '📊 Thống kê Calo hôm nay',
                        _ => '✍️ Soạn bài cộng đồng',
                      };
                      return Center(
                        child: ActionChip(
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          label: Text(shortLabel, style: t.caption.copyWith(color: c.primaryDeep, fontWeight: FontWeight.w600)),
                          backgroundColor: c.primarySoft,
                          side: BorderSide(color: c.primary.withValues(alpha: 0.25)),
                          onPressed: sending ? null : () => _send(prompt),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _quickUseCases.map((label) {
                      return ActionChip(
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        label: Text(label, style: t.caption.copyWith(color: c.textPrimary)),
                        onPressed: sending
                            ? null
                            : () {
                                if (label == 'Nhận diện ảnh tủ lạnh') {
                                  _uploadIngredientPhoto();
                                } else {
                                  _send(label);
                                }
                              },
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          if (_showPlusMenu)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
              child: LiquidGlassBox(
                key: const Key('ai_plus_panel'),
                level: LiquidGlassLevel.premium,
                borderRadius: BorderRadius.circular(18),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      leading: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: c.primarySoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(
                          child: SmartCookSvgIcon('image', size: 18, color: c.primary),
                        ),
                      ),
                      title: Text('Hình ảnh', style: t.label.copyWith(fontWeight: FontWeight.w700)),
                      subtitle: Text('Thư viện, Camera, Quét tủ lạnh hoặc Bữa ăn', style: t.caption),
                      onTap: sending ? null : _openPhotoModeChooser,
                    ),
                    Divider(color: c.divider, height: 1),
                    ListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      leading: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: c.primarySoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(
                          child: SmartCookSvgIcon('mic', size: 18, color: c.primary),
                        ),
                      ),
                      title: Text('Micro', style: t.label.copyWith(fontWeight: FontWeight.w700)),
                      subtitle: Text('Chuyển giọng nói thành văn bản để bạn chỉnh trước khi gửi', style: t.caption),
                      onTap: sending ? null : _toggleVoiceInput,
                    ),
                  ],
                ),
              ),
            ),
          if (_listening)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: c.primarySoft,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: c.primary.withValues(alpha: 0.45)),
                ),
                child: Row(
                  children: [
                    SmartCookSvgIcon('mic', size: 16, color: c.primaryDeep),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Đang thu âm giọng nói tiếng Việt... Nói xong bạn có thể sửa lại trước khi gửi.',
                        style: t.caption.copyWith(color: c.primaryDeep, fontWeight: FontWeight.w600),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _listening = false),
                      style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                      child: const Text('Dừng'),
                    ),
                  ],
                ),
              ),
            ),
          SafeArea(
            top: false,
            child: LiquidGlassBox(
              level: LiquidGlassLevel.floating,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_pendingImage != null)
                    LiquidGlassBox(
                      key: const Key('ai_pending_image_preview'),
                      level: LiquidGlassLevel.subtle,
                      useBackdropFilter: false,
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(8),
                      borderRadius: BorderRadius.circular(14),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.memory(
                              _pendingImage!.bytes,
                              width: 52,
                              height: 52,
                              cacheWidth: 144,
                              cacheHeight: 144,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Ảnh đính kèm sẵn sàng gửi', style: t.caption.copyWith(fontWeight: FontWeight.w700)),
                                Text('Nhập câu hỏi hoặc bấm Gửi ngay', style: t.caption),
                              ],
                            ),
                          ),
                          IconButton(
                            key: const Key('ai_remove_pending_image'),
                            tooltip: 'Xóa ảnh đính kèm',
                            visualDensity: VisualDensity.compact,
                            onPressed: () => setState(() => _pendingImage = null),
                            icon: SmartCookSvgIcon('close', size: 16, color: c.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  Row(
                    children: [
                      Tooltip(
                        message: 'Thêm ảnh hoặc giọng nói',
                        child: InkWell(
                          key: const Key('ai_plus_button'),
                          onTap: sending
                              ? null
                              : () => setState(() => _showPlusMenu = !_showPlusMenu),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: _showPlusMenu || _listening ? c.primarySoft : c.surfaceSecondary,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: _showPlusMenu || _listening ? c.primary : c.divider,
                              ),
                            ),
                            child: Center(
                              child: SmartCookSvgIcon(
                                _showPlusMenu ? 'close' : 'plus',
                                color: c.primary,
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: input,
                          focusNode: _inputFocusNode,
                          autocorrect: false,
                          minLines: 1,
                          maxLines: 4,
                          enableSuggestions: false,
                          textCapitalization: TextCapitalization.sentences,
                          style: t.bodyMedium,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(),
                          decoration: const InputDecoration(
                            hintText: 'Hỏi cách nấu, mẹo vặt, thực đơn, món ăn...',
                            contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Tooltip(
                        message: 'Gửi tin nhắn',
                        child: InkWell(
                          key: const Key('ai_send_button'),
                          onTap: sending ? null : () => _send(),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: sending ? c.textSecondary : c.primary,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Center(
                              child: SmartCookSvgIcon('send', color: c.buttonPrimaryFg, size: 19),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatMessage {
  _ChatMessage(
    this.role,
    this.text, {
    String? displayText,
    this.imageUrls = const [],
    this.imageBytes,
    this.cardType,
    this.cards,
    this.actionPreview,
    this.timerSuggestion,
    this.deepLink,
  }) : displayText = displayText ?? text;

  final String role;
  final String text;
  final String displayText;
  final List<String> imageUrls;
  final Uint8List? imageBytes;
  final String? cardType;
  final List<Map<String, dynamic>>? cards;
  final Map<String, dynamic>? actionPreview;
  final Map<String, dynamic>? timerSuggestion;
  final String? deepLink;

  _ChatMessage copyWith({
    Map<String, dynamic>? actionPreview,
    List<String>? imageUrls,
    Uint8List? imageBytes,
  }) {
    return _ChatMessage(
      role,
      text,
      displayText: displayText,
      imageUrls: imageUrls ?? this.imageUrls,
      imageBytes: imageBytes ?? this.imageBytes,
      cardType: cardType,
      cards: cards,
      actionPreview: actionPreview ?? this.actionPreview,
      timerSuggestion: timerSuggestion,
      deepLink: deepLink,
    );
  }
}
