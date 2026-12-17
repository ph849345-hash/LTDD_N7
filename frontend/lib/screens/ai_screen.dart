import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/app_theme.dart';
import '../services/image_capture.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/decorative_scaffold.dart';
import '../widgets/sc_icon.dart';

class AiScreen extends StatefulWidget {
  const AiScreen({super.key, required this.state});
  final AppState state;

  @override
  State<AiScreen> createState() => _AiScreenState();
}

class _AiScreenState extends State<AiScreen> {
  final input = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _picker = ImagePicker();
  List<String> _lastScannedItems = [];
  final messages = <_ChatMessage>[
    _ChatMessage(
      'ai',
      'Xin chào! Mình là Trợ lý bếp SmartCook AI.\n\nMình có thể giúp bạn:\n• Gợi ý món ăn từ nguyên liệu tủ lạnh\n• Đề xuất nguyên liệu thay thế phù hợp\n• Xử lý tình huống nấu ăn (món bị mặn, khét, chua...)\n• Nhận diện nguyên liệu từ ảnh chụp thực tế.',
    ),
  ];
  bool sending = false;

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
  void dispose() {
    input.dispose();
    _scrollController.dispose();
    super.dispose();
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
      'allergies': widget.state.allFamilyAllergies.toList(),
      'dislikes': widget.state.allFamilyDislikes.toList(),
      'audiences': widget.state.allFamilySpecialAudiences.toList(),
    };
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

    if (q.contains('sơ chế')) {
      return '🔪 Mẹo sơ chế nhanh:\n'
          '• Cá/hải sản: rửa muối + gừng hoặc rượu trắng 5 phút để khử tanh.\n'
          '• Thịt heo/bò: chần sơ hoặc thấm khô rồi thái ngang thớ cho mềm.\n'
          '• Rau củ: ngâm nước muối loãng 10 phút, để ráo trước khi xào nấu.${notes.toString()}';
    }
    if (q.contains('mặn') || q.contains('cháy') || q.contains('khét') || q.contains('cứu')) {
      return '🛟 Cách cứu món nhanh:\n'
          '• Bị mặn: thả vài lát khoai tây/đậu hũ đun 5 phút hoặc thêm nước sôi + chút chanh.\n'
          '• Bị cháy/khét: đổi sang nồi sạch (không cạo đáy), thêm vài lát hành/gừng để át mùi.${notes.toString()}';
    }
    if (q.contains('thay thế')) {
      return '🔄 Gợi ý thay thế tiết kiệm:\n'
          '• Thịt bò → Thịt heo nạc hoặc ức gà (giảm ~35%).\n'
          '• Cá hồi → Cá basa hoặc cá thu (giảm ~50%).\n'
          '• Kem tươi → Sữa tươi không đường + chút bơ.${notes.toString()}';
    }
    if (q.contains('ngân sách') || q.contains('tiết kiệm')) {
      final perDay = (budget / 7).round();
      return '💰 Gợi ý theo ngân sách tuần $budget đ ($members người ≈ $perDay đ/ngày):\n'
          '• Ưu tiên đạm hợp túi tiền: trứng, đậu hũ, thịt heo nạc, cá basa.\n'
          '• Dùng rau củ theo mùa kết hợp nguyên liệu sẵn có trong tủ lạnh.${notes.toString()}';
    }
    if (q.contains('gia đình') || q.contains('thực đơn')) {
      return '👨‍👩‍👧 Thực đơn gợi ý cho gia đình $members người (ngân sách $budget đ/tuần):\n'
          '• Sáng: cháo/bún/trứng ốp la nhanh gọn.\n'
          '• Trưa & Tối: 1 món mặn + 1 canh + rau xào/luộc cân bằng dinh dưỡng.${notes.toString()}';
    }
    if (q.contains('vừa quét') || q.contains('nguyên liệu') || q.contains('tủ lạnh') || q.contains('hôm nay')) {
      final list = _lastScannedItems.isNotEmpty && q.contains('vừa quét')
          ? _lastScannedItems
          : safeNames;
      final preview = list.isEmpty ? 'trứng, cà chua, rau xanh' : list.take(5).join(', ');
      final expNote = expiring.isNotEmpty ? '\n⏰ Ưu tiên dùng sớm: ${expiring.join(', ')}.' : '';
      return '🍳 Gợi ý cho $members người từ nguyên liệu ($preview):$expNote\n'
          '1. Trứng chiên cà chua & hành lá (15 phút)\n'
          '2. Canh rau củ nấu thịt/đậu hũ thanh mát (20 phút)\n'
          '3. Món xào thập cẩm lửa lớn giữ độ giòn (12 phút)${notes.toString()}';
    }
    return 'Mình là Trợ lý bếp AI SmartCook! Với tủ lạnh hiện có ${safeNames.length} nguyên liệu cho $members người, bạn có thể chọn nhanh các gợi ý bên dưới để mình tư vấn chi tiết hơn.${notes.toString()}';
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? input.text).trim();
    if (text.isEmpty || sending) return;

    setState(() {
      messages.add(_ChatMessage('user', text));
      input.clear();
      sending = true;
    });
    _scrollToBottom();

    if (!widget.state.api.isConfigured) {
      final reply = _localFallbackReply(text);
      if (mounted) {
        setState(() {
          messages.add(_ChatMessage('ai', reply));
          sending = false;
        });
        _scrollToBottom();
      }
      return;
    }

    try {
      final res = await widget.state.api.chatWithAi(
        text,
        context: _buildAiContext(),
      );
      final answer = (res['reply'] ?? res['message'] ?? _localFallbackReply(text)).toString();
      if (mounted) {
        setState(() {
          messages.add(_ChatMessage('ai', answer));
          sending = false;
        });
        _scrollToBottom();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          messages.add(_ChatMessage('ai', _localFallbackReply(text)));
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
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Wrap(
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
        ),
      ),
    );
    if (source == null || !mounted) return;
    final picked = await pickSmartCookImage(
      context,
      _picker,
      source: source,
      imageQuality: 80,
      maxWidth: 1400,
    );
    if (picked == null) return;

    setState(() {
      messages.add(_ChatMessage('user', 'Đã gửi ảnh nguyên liệu để AI phân tích.'));
      sending = true;
    });
    _scrollToBottom();

    try {
      final items = await widget.state.recognizeIngredients(picked);
      final summary = items.isEmpty
          ? 'Chưa nhận diện được nguyên liệu rõ ràng từ ảnh.'
          : 'Mình nhận thấy trong ảnh có:\n${items.map((e) => '• ${e.name} (${e.quantity} ${e.unit})').join('\n')}\n\nBạn có thể hỏi mình công thức phù hợp từ các nguyên liệu này!';
      if (mounted) {
        setState(() {
          if (items.isNotEmpty) {
            _lastScannedItems = items.map((e) => e.name).toList();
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
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: ScTag(widget.state.demoMode ? 'AI LOCAL' : 'AI SPRING BOOT'),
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
                      maxWidth: MediaQuery.sizeOf(context).width * 0.82,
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
                        Text(
                          m.text,
                          style: t.bodyMedium.copyWith(
                            color: isUser ? c.buttonPrimaryFg : c.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('GỢI Ý CÂU HỎI NHANH', style: t.caption.copyWith(letterSpacing: 0.7)),
                const SizedBox(height: 6),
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
                      backgroundColor: c.surface,
                      side: BorderSide(color: c.divider),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(top: BorderSide(color: c.divider)),
              ),
              child: Row(
                children: [
                  InkWell(
                    onTap: sending ? null : _uploadIngredientPhoto,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: c.surfaceSecondary,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.divider),
                      ),
                      child: Center(
                        child: SmartCookSvgIcon('image', color: c.primary, size: 20),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: input,
                      autocorrect: false,
                      minLines: 1,
                      maxLines: 4,
                      enableSuggestions: false,
                      textCapitalization: TextCapitalization.sentences,
                      style: t.bodyMedium,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Hỏi cách nấu, mẹo vặt, thay nguyên liệu...',
                        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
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
  _ChatMessage(this.role, this.text);
  final String role;
  final String text;
}
