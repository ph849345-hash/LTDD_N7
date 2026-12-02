import 'dart:async';
import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../widgets/common.dart';
import '../widgets/sc_icon.dart';

/// Chế độ hướng dẫn nấu ăn toàn màn hình với ảnh từng bước và bộ đếm thời gian.
class StepCookingScreen extends StatefulWidget {
  const StepCookingScreen({super.key, required this.recipe});
  final Recipe recipe;

  @override
  State<StepCookingScreen> createState() => _StepCookingScreenState();
}

class _StepCookingScreenState extends State<StepCookingScreen> {
  int currentStep = 0;
  Timer? _timer;
  int _secondsLeft = 300;
  bool _isRunning = false;

  @override
  void initState() {
    super.initState();
    _resetTimerForStep();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _resetTimerForStep() {
    _timer?.cancel();
    setState(() {
      _isRunning = false;
      _secondsLeft = (currentStep + 1) * 120;
    });
  }

  void _toggleTimer() {
    if (_isRunning) {
      _timer?.cancel();
      setState(() => _isRunning = false);
    } else {
      setState(() => _isRunning = true);
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (_secondsLeft > 0) {
          setState(() => _secondsLeft--);
        } else {
          t.cancel();
          setState(() => _isRunning = false);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Đã hết thời gian cho Bước ${currentStep + 1}!')),
            );
          }
        }
      });
    }
  }

  void _nextStep() {
    if (currentStep < widget.recipe.steps.length - 1) {
      setState(() => currentStep++);
      _resetTimerForStep();
    } else {
      _showCompletionDialog();
    }
  }

  void _prevStep() {
    if (currentStep > 0) {
      setState(() => currentStep--);
      _resetTimerForStep();
    }
  }

  void _showCompletionDialog() {
    final c = context.scColors;
    final t = context.scText;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            SmartCookSvgIcon('chef-hat', color: c.primary, size: 24),
            const SizedBox(width: 10),
            const Text('Chúc mừng bạn!'),
          ],
        ),
        content: Text(
          'Bạn đã hoàn thành món "${widget.recipe.name}". Hãy chụp ảnh thành phẩm và chia sẻ cùng cộng đồng nhé!',
          style: t.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: Text('Hoàn tất', style: t.label.copyWith(color: c.primary)),
          ),
        ],
      ),
    );
  }

  String _formatTime(int totalSeconds) {
    final m = totalSeconds ~/ 60;
    final s = totalSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final totalSteps = widget.recipe.steps.length;
    final progress = (currentStep + 1) / totalSteps;
    final stepText = widget.recipe.steps[currentStep];
    final stepImgPath = SmartCookAssetResolver.stepImage(currentStep, stepText);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('close', size: 20),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.recipe.name, style: t.h3),
            Text('Bước ${currentStep + 1} / $totalSteps', style: t.caption),
          ],
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 7,
                  backgroundColor: c.divider,
                  color: c.primary,
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ListView(
                  children: [
                    SmartCookFoodImage(
                      imagePath: stepImgPath,
                      title: 'Minh họa Bước ${currentStep + 1}',
                      height: 175,
                      width: double.infinity,
                      borderRadius: SmartCookRadius.lg,
                      fallbackIcon: 'cooking-pot',
                    ),
                    const SizedBox(height: 16),
                    SmartCookCard(
                      padding: const EdgeInsets.all(20),
                      borderRadius: SmartCookRadius.lg,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ScTag('BƯỚC ${currentStep + 1}'),
                          const SizedBox(height: 14),
                          Text(stepText, style: t.bodyLarge.copyWith(fontSize: 16)),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              SmartCookSvgIcon('lightbulb', size: 16, color: c.accent),
                              const SizedBox(width: 6),
                              Text('Mẹo đầu bếp: Kiểm soát lửa vừa và nếm thử trước khi tắt bếp.', style: t.caption),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Timer Card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: c.primaryDeep,
                        borderRadius: BorderRadius.circular(SmartCookRadius.lg),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SmartCookSvgIcon('timer', color: Colors.white, size: 18),
                              const SizedBox(width: 8),
                              Text(
                                'ĐỒNG HỒ NẤU ĂN',
                                style: t.caption.copyWith(color: Colors.white.withValues(alpha: 0.85), letterSpacing: 1.1),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _formatTime(_secondsLeft),
                            style: t.display.copyWith(
                              fontSize: 40,
                              color: Colors.white,
                              letterSpacing: 2,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _resetTimerForStep,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                  ),
                                  icon: const SmartCookSvgIcon('refresh', size: 16, color: Colors.white),
                                  label: const Text('Đặt lại'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: _toggleTimer,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: c.primaryDeep,
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                  ),
                                  icon: SmartCookSvgIcon(
                                    _isRunning ? 'pause' : 'play',
                                    size: 16,
                                    color: c.primaryDeep,
                                  ),
                                  label: Text(_isRunning ? 'Tạm dừng' : 'Bắt đầu'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: SmartCookButton(
                      label: 'Quay lại',
                      icon: 'back',
                      secondary: true,
                      onPressed: currentStep > 0 ? _prevStep : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SmartCookButton(
                      label: currentStep < totalSteps - 1 ? 'Bước tiếp theo' : 'Hoàn thành',
                      icon: currentStep < totalSteps - 1 ? 'arrow' : 'check',
                      onPressed: _nextStep,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
