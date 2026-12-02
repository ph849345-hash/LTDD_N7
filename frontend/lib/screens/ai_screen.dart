import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/app_theme.dart';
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
  final messages = <_ChatMessage>[
    _ChatMessage(
      'ai',
      'Xin chào! Mình là Trợ lý bếp SmartCook AI.\n\nMình có thể giúp bạn:\n• Gợi ý món ăn từ nguyên liệu tủ lạnh\n• Đề xuất nguyên liệu thay thế phù hợp\n• Xử lý tình huống nấu ăn (món bị mặn, khét, chua...)\n• Nhận diện nguyên liệu từ ảnh chụp thực tế.',
    ),
  ];
  bool sending = false;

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

  Future<void> _send([String? preset]) async {
    final text = (preset ?? input.text).trim();
    if (text.isEmpty || sending) return;

    setState(() {
      messages.add(_ChatMessage('user', text));
      input.clear();
      sending = true;
    });
    _scrollToBottom();

    try {
      final res = await widget.state.api.chatWithAi(text);
      final answer = (res['reply'] ?? res['message'] ?? 'Tôi có thể hỗ trợ gì thêm cho căn bếp của bạn?').toString();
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
          messages.add(_ChatMessage(
            'ai',
            'Không thể kết nối máy chủ AI lúc này. Mẹo nhanh: hãy kiểm tra độ tươi của nguyên liệu và luôn nêm gia vị từng chút một nhé!',
          ));
          sending = false;
        });
        _scrollToBottom();
      }
    }
  }

  Future<void> _uploadIngredientPhoto() async {
    if (sending) return;
    final picked = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 80, maxWidth: 1400);
    if (picked == null) return;

    setState(() {
      messages.add(_ChatMessage('user', 'Đã gửi ảnh nguyên liệu để AI phân tích.'));
      sending = true;
    });
    _scrollToBottom();

    try {
      final items = await widget.state.recognizeIngredients(File(picked.path));
      final summary = items.isEmpty
          ? 'Chưa nhận diện được nguyên liệu rõ ràng từ ảnh.'
          : 'Mình nhận thấy trong ảnh có:\n${items.map((e) => '• ${e.name} (${e.quantity} ${e.unit})').join('\n')}\n\nBạn có thể hỏi mình công thức phù hợp từ các nguyên liệu này!';
      if (mounted) {
        setState(() {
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
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    'Tủ lạnh có gì nấu nấy',
                    'Cứu canh bị mặn',
                    'Thay kem béo bằng gì?',
                    'Bảo quản rau tươi lâu',
                  ]
                      .map(
                        (e) => ActionChip(
                          label: Text(e, style: t.caption.copyWith(color: c.textPrimary)),
                          onPressed: sending ? null : () => _send(e),
                          backgroundColor: c.surface,
                          side: BorderSide(color: c.divider),
                        ),
                      )
                      .toList(),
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
