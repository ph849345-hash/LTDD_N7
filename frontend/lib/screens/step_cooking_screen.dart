import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../models/nutrition_models.dart';
import '../services/kitchen_platform_service.dart';
import '../services/nutrition_api.dart';
import '../services/voice_service.dart';
import '../state/app_state.dart';
import '../widgets/ai_cards.dart';
import '../widgets/common.dart';
import '../widgets/horizontal_bar.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/sc_icon.dart';
import 'community_screen.dart';
import 'food_diary_screen.dart';

/// Chế độ hướng dẫn nấu ăn toàn màn hình với ảnh từng bước, bộ đếm thời gian,
/// tổng dinh dưỡng món ăn, tự động trừ nguyên liệu tủ lạnh & lưu Nhật ký dinh dưỡng chống trùng lặp.
class StepCookingScreen extends StatefulWidget {
  const StepCookingScreen({
    super.key,
    required this.recipe,
    this.state,
    this.servings,
    this.customIngredientsPayload,
    this.initialNutrition,
  });
  final Recipe recipe;
  final AppState? state;
  final int? servings;
  final List<Map<String, dynamic>>? customIngredientsPayload;
  final RecipeNutritionSummary? initialNutrition;

  @override
  State<StepCookingScreen> createState() => _StepCookingScreenState();
}

class _StepCookingScreenState extends State<StepCookingScreen> {
  int currentStep = 0;
  Timer? _timer;
  int _secondsLeft = 300;
  bool _isRunning = false;
  final List<_CookingTimerSlot> _parallelTimers = [];
  Timer? _parallelTicker;
  bool _keepScreenOn = true;
  bool _listeningVoice = false;
  StreamSubscription<VoiceHandsFreeEvent>? _handsFreeSub;
  bool _handsFreeActive = false;
  String? _handsFreeStatus;
  String? _lastVoiceFeedback;
  final Set<int> _completedSteps = {};
  bool _isFullScreen = false;
  late final String _cookingSessionId;
  bool _alreadyDeductedFridge = false;
  bool _alreadySavedDiary = false;
  RecipeNutritionSummary? _nutritionSummary;

  static final RegExp _durationRegex = RegExp(
    r'(\d+)\s*(?:-\s*\d+\s*)?(phút|tiếng|giờ)',
    caseSensitive: false,
  );

  String get _mainGlobalTimerId => 'cook-main-${widget.recipe.id}';

  @override
  void initState() {
    super.initState();
    _cookingSessionId = 'cook-${widget.recipe.id}-${DateTime.now().microsecondsSinceEpoch}';
    _nutritionSummary = widget.initialNutrition;
    _restoreOrInitGlobalTimers();
    _prefetchNutrition();
    smartCookKitchenPlatform.setKeepScreenOn(true);
    widget.state?.cookingTimersTick.addListener(_onGlobalTimersTick);
    _handsFreeActive = smartCookVoiceService.isHandsFreeActive;
    _handsFreeSub = smartCookVoiceService.handsFreeStream.listen((event) {
      if (!mounted) return;
      if (event.type == VoiceHandsFreeEventType.state) {
        setState(() {
          _handsFreeActive = event.active;
          _handsFreeStatus = event.status;
        });
        return;
      }
      final spoken = event.text?.trim() ?? '';
      if (spoken.isEmpty) return;
      final feedback = _applyVoiceCommand(spoken);
      setState(() {
        _lastVoiceFeedback = feedback;
      });
    });
  }

  List<Map<String, dynamic>> _effectiveIngredientsPayload() {
    if (widget.customIngredientsPayload != null && widget.customIngredientsPayload!.isNotEmpty) {
      return widget.customIngredientsPayload!;
    }
    final cookedServings = (widget.servings != null && widget.servings! > 0)
        ? widget.servings!
        : (widget.recipe.servings > 0 ? widget.recipe.servings : 1);
    final baseServings = widget.recipe.servings > 0 ? widget.recipe.servings : 1;
    return widget.recipe.ingredients
        .map((ing) => {
              'name': ing.name,
              'quantity': double.parse((ing.amount * cookedServings / baseServings).toStringAsFixed(2)),
              'unit': ing.unit,
            })
        .toList();
  }

  Future<void> _prefetchNutrition() async {
    if (_nutritionSummary != null) return;
    final cookedServings = (widget.servings != null && widget.servings! > 0)
        ? widget.servings!
        : (widget.recipe.servings > 0 ? widget.recipe.servings : 1);
    final payload = _effectiveIngredientsPayload();
    if (widget.state != null) {
      try {
        final summary = await NutritionApi(widget.state!.api).getRecipeNutrition(
          recipeId: widget.recipe.id,
          recipeName: widget.recipe.name,
          servings: cookedServings,
          ingredientsPayload: payload,
        );
        if (mounted) setState(() => _nutritionSummary = summary);
        return;
      } catch (_) {}
    }
    final local = NutritionApi.calculateOfflineRecipeNutrition(
      recipeId: widget.recipe.id,
      recipeName: widget.recipe.name,
      servings: cookedServings,
      ingredientsPayload: payload,
    );
    if (mounted) setState(() => _nutritionSummary = local);
  }

  void _restoreOrInitGlobalTimers() {
    final st = widget.state;
    if (st != null) {
      final existingMain = st.findCookingTimer(_mainGlobalTimerId);
      if (existingMain != null) {
        currentStep = (existingMain.stepIndex ?? 0).clamp(0, math.max(0, widget.recipe.steps.length - 1));
        _secondsLeft = existingMain.remainingSeconds;
        _isRunning = existingMain.isRunning;
      } else {
        _resetTimerForStep(notify: false);
      }
      for (final t in st.cookingTimers) {
        if (!t.isMainStep && t.recipe?.id == widget.recipe.id) {
          _parallelTimers.add(_CookingTimerSlot(
            id: t.id,
            label: t.label,
            totalSeconds: t.totalSeconds,
            secondsLeft: t.remainingSeconds,
            running: t.isRunning,
          ));
        }
      }
    } else {
      _resetTimerForStep(notify: false);
    }
  }

  void _onGlobalTimersTick() {
    if (!mounted || widget.state == null) return;
    final st = widget.state!;
    final mainEntry = st.findCookingTimer(_mainGlobalTimerId);
    setState(() {
      if (mainEntry != null) {
        _secondsLeft = mainEntry.remainingSeconds;
        _isRunning = mainEntry.isRunning;
      }
      for (final slot in _parallelTimers) {
        final global = st.findCookingTimer(slot.id);
        if (global != null) {
          slot.secondsLeft = global.remainingSeconds;
          slot.running = global.isRunning;
        }
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _parallelTicker?.cancel();
    widget.state?.cookingTimersTick.removeListener(_onGlobalTimersTick);
    widget.state?.stopCookingTickerIfDetached();
    _handsFreeSub?.cancel();
    if (_handsFreeActive) {
      unawaited(smartCookVoiceService.stopHandsFree());
    }
    smartCookKitchenPlatform.setKeepScreenOn(false);
    if (_isFullScreen && !kIsWeb) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    super.dispose();
  }

  int _initialSecondsForStep(int stepIndex) {
    if (stepIndex >= 0 &&
        stepIndex < widget.recipe.stepDurations.length &&
        widget.recipe.stepDurations[stepIndex] > 0) {
      return widget.recipe.stepDurations[stepIndex] * 60;
    }
    if (stepIndex < 0 || stepIndex >= widget.recipe.steps.length) {
      return (stepIndex + 1) * 120;
    }
    final text = widget.recipe.steps[stepIndex];
    final match = _durationRegex.firstMatch(text);
    if (match != null) {
      final value = int.tryParse(match.group(1) ?? '');
      final unit = (match.group(2) ?? '').toLowerCase();
      if (value != null && value > 0) {
        if (unit == 'tiếng' || unit == 'giờ') {
          return value * 3600;
        }
        return value * 60;
      }
    }
    return (stepIndex + 1) * 120;
  }

  String _stepDurationLabel(int stepIndex) {
    final secs = _initialSecondsForStep(stepIndex);
    if (secs >= 3600) {
      final hours = (secs / 3600).toStringAsFixed(secs % 3600 == 0 ? 0 : 1);
      return '~$hours giờ';
    }
    final mins = math.max(1, (secs / 60).round());
    return '~$mins phút';
  }

  String _cookingTipForStep(String stepText) {
    final s = stepText.toLowerCase();
    if (s.contains('nước chấm') ||
        (s.contains('pha') &&
            (s.contains('nước tương') ||
                s.contains('nước mắm') ||
                s.contains('chua ngọt') ||
                s.contains('chanh') ||
                s.contains('đường')))) {
      return 'Mẹo nấu ăn: Khuấy tan đường với nước tương/mắm (hoặc chút nước ấm) trước, rồi mới thêm chanh và tỏi ớt băm để tỏi ớt nổi đẹp và vị hài hòa.';
    }
    if (s.contains('sơ chế') || s.contains('rửa') || s.contains('thái') || s.contains('cắt')) {
      return 'Mẹo nấu ăn: Rửa sạch, thấm khô nguyên liệu trước khi chế biến và thái miếng đều nhau để chín đồng loạt.';
    }
    if (s.contains('ướp')) {
      return 'Mẹo nấu ăn: Ướp gia vị theo thứ tự mặn trước, dầu ăn sau để thịt cá giữ độ ẩm và thấm đều.';
    }
    if (s.contains('xào')) {
      return 'Mẹo nấu ăn: Làm nóng chảo với dầu trước, xào lửa lớn nhanh tay để rau giữ màu xanh giòn và không ra nước.';
    }
    if (s.contains('trộn')) {
      return 'Mẹo nấu ăn: Rưới sốt và trộn nhẹ tay ngay trước khi ăn để rau củ và nguyên liệu giữ độ giòn, không bị ra nước.';
    }
    if (s.contains('chiên') || s.contains('rán') || s.contains('áp chảo')) {
      return 'Mẹo nấu ăn: Thấm khô bề mặt thực phẩm trước khi cho vào chảo dầu nóng vừa để giòn đều, ít bắn dầu.';
    }
    if (s.contains('kho') || s.contains('rim')) {
      return 'Mẹo nấu ăn: Đun sôi rồi hạ lửa nhỏ liu riu, không đậy kín nắp để nước sốt sánh đậm và thấm sâu.';
    }
    if (s.contains('luộc')) {
      return 'Mẹo nấu ăn: Cho chút muối vào nước sôi; với rau xanh mở vung, với thịt luộc xong ngâm nước nguội để không thâm.';
    }
    if (s.contains('hấp')) {
      return 'Mẹo nấu ăn: Đun nước thật sôi mới cho đồ vào xửng, giữ lửa vừa và lót giấy thấm dưới nắp tránh nhỏ nước.';
    }
    if (s.contains('nướng')) {
      return 'Mẹo nấu ăn: Làm nóng lò/nồi chiên trước 5 phút ở 180°C và phết lớp dầu mỏng giúp bề mặt vàng đẹp.';
    }
    if (s.contains('hầm')) {
      return 'Mẹo nấu ăn: Chần sơ xương/thịt trước khi hầm và thường xuyên hớt bọt ở lửa nhỏ để nước dùng trong ngọt.';
    }
    if (s.contains('nêm')) {
      return 'Mẹo nấu ăn: Nêm gia vị từng chút một, nếm lại sau khi sôi 1 phút để vị cân bằng và không bị quá tay.';
    }
    if (s.contains('canh')) {
      return 'Mẹo nấu ăn: Cho rau lá vào cuối cùng khi nước canh sôi bùng rồi tắt bếp ngay để giữ trọn vitamin.';
    }
    if (s.contains('cháo')) {
      return 'Mẹo nấu ăn: Rang sơ gạo hoặc ngâm 20 phút trước khi nấu giúp hạt cháo nhanh nhừ, sánh mịn và thơm hơn.';
    }
    if (s.contains('sốt')) {
      return 'Mẹo nấu ăn: Khuấy đều tay ở lửa nhỏ khi làm sốt; có thể pha loãng chút bột năng với nước lạnh để sốt bóng mịn.';
    }
    if (s.contains('gừng') || s.contains('tỏi')) {
      return 'Mẹo nấu ăn: Phi thơm tỏi gừng ở lửa vừa tới khi dậy mùi vàng nhạt, tránh lửa quá lớn dễ làm cháy đắng.';
    }
    if (s.contains('cá')) {
      return 'Mẹo nấu ăn: Xát muối + gừng hoặc rửa nước vo gạo giúp cá sạch nhớt, hết tanh; hạn chế đảo nhiều khi cá mới vào chảo.';
    }
    if (s.contains('thịt')) {
      return 'Mẹo nấu ăn: Thái thịt ngang thớ và để thịt nghỉ 3-5 phút sau khi nấu giúp giữ nước ngọt tự nhiên.';
    }
    if (s.contains('dọn') ||
        s.contains('bày') ||
        s.contains('thưởng thức') ||
        s.contains('trình bày') ||
        s.contains('múc ra') ||
        s.contains('xếp ra')) {
      return 'Mẹo nấu ăn: Dọn món ngay khi vừa chín tới, thêm chút rau thơm hoặc tiêu xay để dậy mùi và bắt mắt hơn.';
    }
    return 'Mẹo nấu ăn: Kiểm soát lửa vừa, quan sát màu sắc và nêm nếm thử trước khi tắt bếp để món ăn đạt độ ngon nhất.';
  }

  Future<void> _toggleFullScreen() async {
    final next = !_isFullScreen;
    setState(() => _isFullScreen = next);
    if (!kIsWeb) {
      await SystemChrome.setEnabledSystemUIMode(
        next ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
      );
    }
  }

  void _jumpToStep(int index) {
    if (index < 0 || index >= widget.recipe.steps.length) return;
    setState(() => currentStep = index);
    _resetTimerForStep();
  }

  void _toggleStepCompleted(int index) {
    setState(() {
      if (_completedSteps.contains(index)) {
        _completedSteps.remove(index);
      } else {
        _completedSteps.add(index);
      }
    });
  }

  void _showStepsOverviewSheet() {
    final steps = widget.recipe.steps;
    SmartCookBottomSheet.show<void>(
      context: context,
      wrapWithGlassFrame: true,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      builder: (ctx) {
        final c = ctx.scColors;
        final t = ctx.scText;
        return SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text('Danh sách các bước', style: t.h3)),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const SmartCookSvgIcon('close', size: 18),
                  ),
                ],
              ),
              Text(
                'Đã xong ${_completedSteps.length}/${steps.length} bước • Nhấn vào bước để chuyển nhanh',
                style: t.caption,
              ),
              const SizedBox(height: 12),
              ...List.generate(steps.length, (i) {
                final done = _completedSteps.contains(i);
                final active = i == currentStep;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SmartCookCard(
                    onTap: () {
                      Navigator.pop(ctx);
                      _jumpToStep(i);
                    },
                    backgroundColor: active ? c.primarySoft : c.surface,
                    borderColor: active ? c.primary : c.divider,
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: done ? c.success : (active ? c.primary : c.surfaceSecondary),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Center(
                            child: done
                                ? const SmartCookSvgIcon('check', size: 14, color: Colors.white)
                                : Text(
                                    '${i + 1}',
                                    style: t.caption.copyWith(
                                      color: active ? c.buttonPrimaryFg : c.textPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text('Bước ${i + 1}', style: t.label),
                                  const SizedBox(width: 8),
                                  Text(_stepDurationLabel(i), style: t.caption.copyWith(color: c.primary)),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                steps[i],
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: t.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  void _showTroubleshootingSheet() {
    const rescues = <({String title, String fix})>[
      (title: 'Bị mặn', fix: 'Thêm vài lát khoai tây sống, bí hoặc đậu hũ vào đun 5 phút để hút bớt muối; có thể châm thêm nước sôi và vài giọt chanh/đường.'),
      (title: 'Bị nhạt', fix: 'Nêm thêm từng chút nước mắm, muối hoặc hạt nêm, đun sôi lại 1-2 phút cho hòa tan rồi nếm lại.'),
      (title: 'Bị chua', fix: 'Thêm chút đường phèn/đường cát, nước dừa hoặc một nhúm nhỏ muối để cân bằng lại vị chua gắt.'),
      (title: 'Bị ngọt', fix: 'Vắt thêm vài giọt nước cốt chanh hoặc giấm ăn và thêm chút nước mắm/muối để dịu vị ngọt.'),
      (title: 'Bị cay', fix: 'Thêm nước cốt dừa, sữa tươi, mật ong hoặc tăng lượng rau củ/khoai tây để làm dịu vị cay nồng.'),
      (title: 'Bị cháy/khét', fix: 'Lập tức chuyển phần thức ăn chưa cháy sang nồi sạch (không cạo đáy nồi), thêm vài lát hành tây hoặc gừng tươi để át mùi khét.'),
      (title: 'Bị nhão/nát', fix: 'Chắt bớt nước thừa, mở vung đun lửa nhỏ cho ráo mặt, không đảo mạnh mà chỉ lắc nhẹ nồi/chảo.'),
      (title: 'Bị khô', fix: 'Rưới thêm chút nước dùng nóng, bơ hoặc sốt tương ứng, đậy nắp om lửa nhỏ 2-3 phút cho mềm ẩm trở lại.'),
      (title: 'Bị tanh', fix: 'Thêm gừng đập dập, sả, rượu trắng nấu ăn, tiêu xay hoặc hành lá/thì là ở lửa lớn để bay mùi tanh.'),
      (title: 'Nước dùng đục', fix: 'Hạ lửa nhỏ liu riu, hớt sạch bọt và váng mỡ, có thể thả 1 lòng trắng trứng đánh tan vào khuấy nhẹ rồi vớt ra để làm trong nước.'),
    ];
    SmartCookBottomSheet.show<void>(
      context: context,
      wrapWithGlassFrame: true,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      builder: (ctx) {
        final c = ctx.scColors;
        final t = ctx.scText;
        return SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SmartCookSvgIcon('lightbulb', size: 20, color: c.accent),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Xử lý lỗi khi nấu', style: t.h3)),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const SmartCookSvgIcon('close', size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ...rescues.map(
                (r) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SmartCookCard(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r.title, style: t.label.copyWith(color: c.primary)),
                        const SizedBox(height: 4),
                        Text(r.fix, style: t.bodySmall.copyWith(color: c.textPrimary)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _resetTimerForStep({bool notify = true}) {
    _timer?.cancel();
    final nextSeconds = _initialSecondsForStep(currentStep);
    widget.state?.resetCookingTimer(_mainGlobalTimerId, newSeconds: nextSeconds);
    if (!notify) {
      _isRunning = false;
      _secondsLeft = nextSeconds;
      return;
    }
    setState(() {
      _isRunning = false;
      _secondsLeft = nextSeconds;
    });
  }

  void _toggleTimer() {
    final st = widget.state;
    if (st != null) {
      final existing = st.findCookingTimer(_mainGlobalTimerId);
      if (existing != null && existing.stepIndex == currentStep) {
        st.pauseOrResumeCookingTimer(_mainGlobalTimerId);
      } else {
        final target = _secondsLeft > 0 ? _secondsLeft : _initialSecondsForStep(currentStep);
        st.removeCookingTimer(_mainGlobalTimerId);
        st.startCookingTimer(
          id: _mainGlobalTimerId,
          recipe: widget.recipe,
          label: 'Bước ${currentStep + 1}: ${widget.recipe.name}',
          totalSeconds: target,
          isMainStep: true,
          stepIndex: currentStep,
        );
      }
      _onGlobalTimersTick();
      return;
    }
    if (_isRunning) {
      _timer?.cancel();
      setState(() => _isRunning = false);
    } else {
      setState(() => _isRunning = true);
      if (!kIsWeb && _secondsLeft >= 10) {
        unawaited(smartCookKitchenPlatform.scheduleReminderAfter(
          id: 9301,
          delaySeconds: _secondsLeft,
          title: 'Hết giờ Bước ${currentStep + 1}!',
          body: '${widget.recipe.name}: kiểm tra món ăn trên bếp ngay.',
        ));
      }
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (_secondsLeft > 0) {
          setState(() => _secondsLeft--);
        } else {
          t.cancel();
          setState(() => _isRunning = false);
          smartCookKitchenPlatform.triggerTimerDoneAlert(
            title: 'Hết giờ Bước ${currentStep + 1}!',
            body: '${widget.recipe.name}: kiểm tra món ăn trên bếp ngay.',
          );
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Đã hết thời gian cho Bước ${currentStep + 1}!')),
            );
          }
        }
      });
    }
  }

  void _ensureParallelTicker() {
    if (_parallelTicker != null && _parallelTicker!.isActive) return;
    _parallelTicker = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      bool anyRunning = false;
      final completed = <_CookingTimerSlot>[];
      setState(() {
        for (final slot in _parallelTimers) {
          if (!slot.running) continue;
          if (slot.secondsLeft > 0) {
            slot.secondsLeft--;
            if (slot.secondsLeft == 0) {
              slot.running = false;
              completed.add(slot);
            } else {
              anyRunning = true;
            }
          } else {
            slot.running = false;
          }
        }
      });
      for (final slot in completed) {
        smartCookKitchenPlatform.triggerTimerDoneAlert(
          title: 'Xong hẹn giờ: ${slot.label}',
          body: '${widget.recipe.name} • Bộ đếm ${slot.label} đã hoàn tất!',
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Hết giờ: ${slot.label}')),
          );
        }
      }
      if (!anyRunning) {
        t.cancel();
      }
    });
  }

  void _addParallelTimer(String label, int minutes) {
    final safeMinutes = minutes.clamp(1, 180);
    final safeLabel = label.trim().isEmpty ? 'Timer $safeMinutes phút' : label.trim();
    final timerId = 'pt-${DateTime.now().microsecondsSinceEpoch}';
    final slot = _CookingTimerSlot(
      id: timerId,
      label: safeLabel,
      totalSeconds: safeMinutes * 60,
      secondsLeft: safeMinutes * 60,
      running: true,
    );
    setState(() => _parallelTimers.add(slot));
    if (widget.state != null) {
      widget.state!.startCookingTimer(
        id: timerId,
        recipe: widget.recipe,
        label: safeLabel,
        totalSeconds: safeMinutes * 60,
      );
      return;
    }
    _ensureParallelTicker();
    if (!kIsWeb) {
      unawaited(smartCookKitchenPlatform.scheduleReminderAfter(
        id: 9302 + (_parallelTimers.length % 40),
        delaySeconds: safeMinutes * 60,
        title: 'Xong hẹn giờ: ${slot.label}',
        body: '${widget.recipe.name} • Bộ đếm ${slot.label} đã hoàn tất!',
      ));
    }
  }

  void _toggleParallelTimer(String id) {
    if (widget.state != null) {
      widget.state!.pauseOrResumeCookingTimer(id);
      _onGlobalTimersTick();
      return;
    }
    final idx = _parallelTimers.indexWhere((e) => e.id == id);
    if (idx < 0) return;
    setState(() {
      final slot = _parallelTimers[idx];
      if (slot.secondsLeft == 0) {
        slot.secondsLeft = slot.totalSeconds;
      }
      slot.running = !slot.running;
    });
    _ensureParallelTicker();
  }

  void _removeParallelTimer(String id) {
    widget.state?.removeCookingTimer(id);
    setState(() => _parallelTimers.removeWhere((e) => e.id == id));
  }

  Future<void> _showCustomParallelTimerDialog() async {
    final res = await showDialog<({String label, int minutes})>(
      context: context,
      builder: (_) => _ParallelTimerDialog(defaultIndex: _parallelTimers.length + 2),
    );
    if (res != null && mounted) {
      _addParallelTimer(res.label, res.minutes);
    }
  }

  Future<void> _toggleKeepScreenOn() async {
    final next = !_keepScreenOn;
    setState(() => _keepScreenOn = next);
    await smartCookKitchenPlatform.setKeepScreenOn(next);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          next
              ? 'Đã bật giữ sáng màn hình khi nấu ăn.'
              : 'Đã tắt giữ sáng màn hình.',
        ),
      ),
    );
  }

  Future<void> _triggerVoiceCookingCommand() async {
    if (_listeningVoice) return;
    setState(() => _listeningVoice = true);
    await smartCookVoiceService.refreshCapabilities();
    final outcome = await smartCookVoiceService.listenVietnameseWithFeedback(
      prompt: 'Nói lệnh: "Bước tiếp", "Quay lại", "Đọc lại", "Hẹn giờ 5 phút", "Tạm dừng"...',
    );
    if (!mounted) return;
    setState(() => _listeningVoice = false);

    if (!outcome.hasText) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(
              outcome.errorMessage ?? 'Chưa nghe rõ lệnh giọng nói. Vui lòng thử lại.',
            ),
          ),
        );
      return;
    }

    final feedback = _applyVoiceCommand(outcome.text!);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(feedback)));
  }

  Future<void> _toggleHandsFree() async {
    if (_handsFreeActive) {
      await smartCookVoiceService.stopHandsFree();
      if (!mounted) return;
      setState(() {
        _handsFreeActive = false;
        _handsFreeStatus = 'Đã tắt chế độ rảnh tay';
      });
      return;
    }
    await smartCookVoiceService.refreshCapabilities();
    final ok = await smartCookVoiceService.startHandsFree();
    if (!mounted) return;
    setState(() {
      _handsFreeActive = ok;
      _handsFreeStatus = ok
          ? 'Đang lắng nghe liên tục...'
          : 'Thiết bị chưa bật nhận diện giọng nói liên tục';
    });
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Rảnh tay liên tục hỗ trợ Android & Chrome. Bạn vẫn có thể chạm Micro trên thanh tiêu đề để đọc từng lệnh.',
          ),
        ),
      );
    }
  }

  String _applyVoiceCommand(String spokenText) {
    final norm = spokenText.toLowerCase().trim();
    if (norm.contains('nguyên liệu') ||
        norm.contains('cần gì') ||
        norm.contains('thiếu gì') ||
        norm.contains('công thức')) {
      final list = _effectiveIngredientsPayload();
      final text = list.isEmpty
          ? 'Món ${widget.recipe.name} chưa có danh sách nguyên liệu chi tiết.'
          : 'Nguyên liệu món ${widget.recipe.name} gồm có: ${list.take(12).map((e) => '${e['name']} (${e['quantity']} ${e['unit']})').join(', ')}.';
      smartCookVoiceService.speak(text);
      return 'Giọng nói: Đang đọc nguyên liệu món ${widget.recipe.name}';
    }
    if (norm.contains('bước tiếp') ||
        norm.contains('tiếp theo') ||
        norm.contains('qua bước') ||
        norm.contains('sang bước')) {
      _nextStep();
      return 'Giọng nói: Chuyển sang Bước ${currentStep + 1}';
    }
    if (norm.contains('quay lại') || norm.contains('bước trước') || norm.contains('lùi')) {
      _prevStep();
      return 'Giọng nói: Quay lại Bước ${currentStep + 1}';
    }
    if (norm.contains('đọc lại') || norm.contains('đọc bước') || norm.contains('nói lại')) {
      final txt = widget.recipe.steps.isNotEmpty
          ? 'Bước ${currentStep + 1}: ${widget.recipe.steps[currentStep]}'
          : 'Thực hiện món ${widget.recipe.name}';
      smartCookVoiceService.speak(txt);
      return 'Giọng nói: Đang đọc Bước ${currentStep + 1}';
    }
    if (norm.contains('tạm dừng') || norm.contains('ngừng') || norm.contains('tắt đồng hồ')) {
      if (_isRunning) _toggleTimer();
      return 'Giọng nói: Đã tạm dừng đồng hồ.';
    }
    if (norm.contains('hẹn giờ') || norm.contains('đếm giờ') || norm.contains('bắt đầu')) {
      final mMatch = RegExp(r'(\d+)').firstMatch(norm);
      if (mMatch != null && norm.contains('phút')) {
        final mins = int.tryParse(mMatch.group(1)!) ?? 5;
        _addParallelTimer('Hẹn giờ giọng nói (${mins}p)', mins);
        return 'Giọng nói: Đã bật hẹn giờ $mins phút.';
      }
      if (!_isRunning) _toggleTimer();
      return 'Giọng nói: Đã bắt đầu đếm giờ Bước ${currentStep + 1}.';
    }
    if (norm.contains('xong') || norm.contains('hoàn thành')) {
      if (!_completedSteps.contains(currentStep)) {
        _toggleStepCompleted(currentStep);
      }
      return 'Giọng nói: Đã đánh dấu xong Bước ${currentStep + 1}.';
    }
    return 'Đã nghe "$spokenText". Thử nói: "Bước tiếp", "Nguyên liệu", "Đọc lại", "Hẹn giờ 5 phút", "Tạm dừng".';
  }

  void _nextStep() {
    if (currentStep < widget.recipe.steps.length - 1) {
      setState(() => currentStep++);
      _resetTimerForStep();
    } else {
      _showCompletionDialog();
    }
  }

  void _openCookingAiAssistantSheet() {
    final stepText = widget.recipe.steps.isNotEmpty
        ? widget.recipe.steps[currentStep]
        : 'Chế biến món ${widget.recipe.name}';
    final qCtrl = TextEditingController();
    String? aiReply;
    Map<String, dynamic>? timerSugg;
    Map<String, dynamic>? tipAction;
    bool busy = false;

    Future<void> ask(String prompt, StateSetter setSheetState) async {
      final q = prompt.trim();
      if (q.isEmpty || busy) return;
      setSheetState(() {
        busy = true;
        qCtrl.clear();
      });
      final appState = widget.state;
      if (appState != null && appState.api.isConfigured && appState.isLoggedIn) {
        try {
          final res = await appState.api.chatWithAi(
            q,
            context: {
              'cookingRecipeId': widget.recipe.id,
              'cookingRecipeName': widget.recipe.name,
              'currentStep': currentStep + 1,
              'currentStepText': stepText,
              'inCookingMode': true,
            },
          );
          setSheetState(() {
            aiReply = (res['richReply'] ?? res['reply'] ?? '').toString();
            timerSugg = res['timerSuggestion'] is Map
                ? Map<String, dynamic>.from(res['timerSuggestion'] as Map)
                : null;
            tipAction = res['actionPreview'] is Map
                ? Map<String, dynamic>.from(res['actionPreview'] as Map)
                : null;
            busy = false;
          });
          return;
        } catch (_) {}
      }
      final lower = q.toLowerCase();
      String offlineAns;
      if (lower.contains('mặn')) {
        offlineAns = '🛟 **Xử lý nhanh món bị mặn:** Cho 3–4 lát khoai tây sống hoặc đậu hũ trắng đun thêm 5 phút, hoặc pha loãng nhẹ bằng nước sôi ấm.';
      } else if (lower.contains('khét') || lower.contains('cháy')) {
        offlineAns = '⚠️ **Cứu món hơi cháy:** Ngừng đun ngay, gắp phần trên sang nồi sạch (tuyệt đối không cạo lớp khét đáy nồi).';
      } else if (lower.contains('chín') || lower.contains('an toàn')) {
        offlineAns = '🌡️ **An toàn thực phẩm:** Thịt gia cầm cần đạt nhiệt độ lõi **74°C**, thịt heo/cá chín kỹ **63°C+** (nước ép trong, không còn màu hồng sống).';
      } else {
        offlineAns = '👨‍🍳 Ở **Bước ${currentStep + 1}** (*$stepText*), bạn hãy giữ lửa vừa và chuẩn bị sẵn gia vị từ trước để kịp nêm đúng độ nhé!';
      }
      Map<String, dynamic>? offlineTimer;
      if (lower.contains('hẹn giờ')) {
        offlineTimer = {'seconds': 300, 'label': 'Hẹn giờ ${widget.recipe.name}'};
      }
      setSheetState(() {
        aiReply = offlineAns;
        timerSugg = offlineTimer;
        busy = false;
      });
    }

    SmartCookBottomSheet.show<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final t = ctx.scText;
          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
            child: LiquidGlassBox(
              level: LiquidGlassLevel.premium,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Trợ lý AI Cooking Mode • Bước ${currentStep + 1}', style: t.h3),
                    const SizedBox(height: 6),
                    Text(stepText, style: t.caption, maxLines: 2, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final preset in const [
                          'Khi nào cho gia vị vào?',
                          'Cách kiểm tra thịt chín an toàn?',
                          'Món hơi mặn thì cứu sao?',
                          'Hẹn giờ 5 phút',
                        ])
                          ActionChip(
                            visualDensity: VisualDensity.compact,
                            label: Text(preset, style: t.caption),
                            onPressed: busy ? null : () => ask(preset, setSheetState),
                          ),
                      ],
                    ),
                    if (busy) ...[
                      const SizedBox(height: 10),
                      const LinearProgressIndicator(minHeight: 3),
                    ],
                    if (aiReply != null) ...[
                      const SizedBox(height: 10),
                      LiquidGlassBox(
                        level: LiquidGlassLevel.subtle,
                        useBackdropFilter: false,
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        borderRadius: BorderRadius.circular(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FormattedAiMessage(text: aiReply!),
                            if (timerSugg != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: AiCookingTimerCard(
                                  initialSeconds: (timerSugg!['seconds'] as num?)?.toInt() ?? 300,
                                  label: timerSugg!['label']?.toString() ?? 'Hẹn giờ nấu',
                                ),
                              ),
                            if (tipAction != null && widget.state != null)
                              AiActionPreviewCard(
                                state: widget.state!,
                                actionPreview: tipAction!,
                                onActionUpdated: (updated) =>
                                    setSheetState(() => tipAction = updated),
                              ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: qCtrl,
                            decoration: const InputDecoration(
                              hintText: 'Hỏi sự cố, lửa, thay gia vị ở bước này...',
                              isDense: true,
                            ),
                            onSubmitted: (v) => ask(v, setSheetState),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: busy ? null : () => ask(qCtrl.text, setSheetState),
                          child: const Text('Hỏi'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ).whenComplete(qCtrl.dispose);
  }

  void _prevStep() {
    if (currentStep > 0) {
      setState(() => currentStep--);
      _resetTimerForStep();
    }
  }

  String _defaultMealTypeForNow() {
    final h = DateTime.now().hour;
    if (h < 10) return 'sang';
    if (h < 14) return 'trua';
    if (h < 21) return 'toi';
    return 'phu';
  }

  void _showCompletionDialog() {
    final cookedServings = (widget.servings != null && widget.servings! > 0)
        ? widget.servings!
        : (widget.recipe.servings > 0 ? widget.recipe.servings : 1);
    final summary = _nutritionSummary ??
        NutritionApi.calculateOfflineRecipeNutrition(
          recipeId: widget.recipe.id,
          recipeName: widget.recipe.name,
          servings: cookedServings,
          ingredientsPayload: _effectiveIngredientsPayload(),
        );

    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(
        alpha: context.scColors.isDark ? 0.66 : 0.46,
      ),
      builder: (_) => _StepCompletionDialog(
        recipe: widget.recipe,
        state: widget.state,
        cookedServings: cookedServings,
        summary: summary,
        cookingSessionId: _cookingSessionId,
        alreadyDeductedFridge: _alreadyDeductedFridge,
        alreadySavedDiary: _alreadySavedDiary,
        initialMealType: _defaultMealTypeForNow(),
        effectiveIngredientsPayload: _effectiveIngredientsPayload(),
        onFlagsUpdated: (deducted, savedDiary) {
          if (deducted) _alreadyDeductedFridge = true;
          if (savedDiary) _alreadySavedDiary = true;
        },
        onFinished: ({required bool openShareSheet, String? message, required bool savedDiaryNow}) async {
          if (!mounted) return;
          final state = widget.state;
          if (openShareSheet && state != null) {
            if (message != null && message.isNotEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
            }
            final shared = await SmartCookBottomSheet.show<String>(
              context: context,
              builder: (_) => CreateCommunityPostSheet(
                state: state,
                preselectedDish: widget.recipe.name,
                initialText:
                    'Mình vừa nấu xong món ${widget.recipe.name} (~${summary.perServing.calories.round()} kcal/khẩu phần) cùng SmartCook! Thành phẩm nóng hổi thơm ngon lắm nha.',
              ),
            );
            if (!mounted) return;
            if (shared != null) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    shared == 'story'
                        ? 'Đã chia sẻ thành phẩm "${widget.recipe.name}" lên Tin (24h)!'
                        : 'Đã đăng thành phẩm "${widget.recipe.name}" lên Cộng đồng!',
                  ),
                ),
              );
            }
            Navigator.pop(context);
            return;
          }

          if (message != null && message.isNotEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(message),
                action: (savedDiaryNow && state != null)
                    ? SnackBarAction(
                        label: 'Xem Nhật ký',
                        textColor: Colors.white,
                        onPressed: () {
                          Navigator.push(
                            context,
                            smartCookPageRoute(context, FoodDiaryScreen(state: state)),
                          );
                        },
                      )
                    : null,
              ),
            );
          }
          Navigator.pop(context);
        },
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
    final totalSteps = math.max(1, widget.recipe.steps.length);
    final stepProgress = (currentStep + 1) / totalSteps;
    final completedProgress = _completedSteps.length / totalSteps;
    final progress = math.max(stepProgress, completedProgress).clamp(0.0, 1.0);
    final stepText = widget.recipe.steps.isNotEmpty
        ? widget.recipe.steps[currentStep]
        : 'Thực hiện món ${widget.recipe.name} theo hướng dẫn.';
    final isLastStep = currentStep >= totalSteps - 1;
    final stepAction = _CookingActionMeta.fromStep(
      stepText,
      isLastStep: isLastStep,
    );
    final isCurrentDone = _completedSteps.contains(currentStep);

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 40,
        titleSpacing: 0,
        leading: IconButton(
          visualDensity: const VisualDensity(horizontal: -4, vertical: -2),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
          onPressed: () => Navigator.pop(context),
          icon: const SmartCookSvgIcon('close', size: 19),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.recipe.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.h3.copyWith(fontSize: 14.5),
            ),
            Text(
              'Bước ${currentStep + 1} / $totalSteps • Xong ${_completedSteps.length}/$totalSteps',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.caption.copyWith(fontSize: 10.5),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Đọc hướng dẫn bước này',
            visualDensity: const VisualDensity(horizontal: -4, vertical: -2),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            constraints: const BoxConstraints(minWidth: 32, minHeight: 34),
            onPressed: () {
              final txt = widget.recipe.steps.isNotEmpty
                  ? 'Bước ${currentStep + 1}: ${widget.recipe.steps[currentStep]}'
                  : 'Thực hiện món ${widget.recipe.name}';
              smartCookVoiceService.speak(txt);
            },
            icon: const SmartCookSvgIcon('play', size: 16),
          ),
          IconButton(
            key: const ValueKey('step-voice-cmd-btn'),
            tooltip: 'Ra lệnh giọng nói rảnh tay',
            visualDensity: const VisualDensity(horizontal: -4, vertical: -2),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            constraints: const BoxConstraints(minWidth: 32, minHeight: 34),
            onPressed: _listeningVoice ? null : _triggerVoiceCookingCommand,
            icon: SmartCookSvgIcon(
              'mic',
              size: 17,
              color: _listeningVoice ? c.error : c.primary,
            ),
          ),
          IconButton(
            key: const ValueKey('step-wakelock-btn'),
            tooltip: _keepScreenOn ? 'Đang giữ sáng màn hình' : 'Giữ sáng màn hình khi nấu',
            visualDensity: const VisualDensity(horizontal: -4, vertical: -2),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            constraints: const BoxConstraints(minWidth: 32, minHeight: 34),
            onPressed: _toggleKeepScreenOn,
            icon: Icon(
              _keepScreenOn ? Icons.wb_sunny_rounded : Icons.wb_sunny_outlined,
              size: 17,
              color: _keepScreenOn ? c.honey : c.textSecondary,
            ),
          ),
          IconButton(
            tooltip: 'Trợ lý AI nấu cùng',
            visualDensity: const VisualDensity(horizontal: -4, vertical: -2),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            constraints: const BoxConstraints(minWidth: 32, minHeight: 34),
            onPressed: _openCookingAiAssistantSheet,
            icon: SmartCookSvgIcon('ai', size: 18, color: c.primary),
          ),
          IconButton(
            tooltip: 'Danh sách các bước',
            visualDensity: const VisualDensity(horizontal: -4, vertical: -2),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            constraints: const BoxConstraints(minWidth: 32, minHeight: 34),
            onPressed: _showStepsOverviewSheet,
            icon: const SmartCookSvgIcon('recipe', size: 18),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 6, left: 2),
            child: TextButton(
              onPressed: _toggleFullScreen,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                backgroundColor: _isFullScreen ? c.primary : c.primarySoft,
                foregroundColor: _isFullScreen ? c.buttonPrimaryFg : c.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(
                _isFullScreen ? 'Thu gọn' : 'Toàn màn hình',
                style: t.caption.copyWith(
                  color: _isFullScreen ? c.buttonPrimaryFg : c.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(_isFullScreen ? 18 : 22, 8, _isFullScreen ? 18 : 22, 18),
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
              const SizedBox(height: 10),
              SmartCookHorizontalStrip(
                key: const ValueKey('step-cooking-chips'),
                height: 40,
                spacing: 6,
                selectedIndex: currentStep,
                itemCount: totalSteps,
                itemBuilder: (_, i) {
                  final selected = i == currentStep;
                  final done = _completedSteps.contains(i);
                  return ChoiceChip(
                    avatar: done
                        ? SmartCookSvgIcon(
                            'check',
                            size: 13,
                            color: selected ? c.buttonPrimaryFg : c.success,
                          )
                        : null,
                    label: Text('B${i + 1}'),
                    selected: selected,
                    onSelected: (_) => _jumpToStep(i),
                    visualDensity: VisualDensity.compact,
                    selectedColor: c.primary,
                    backgroundColor: done ? c.success.withValues(alpha: 0.12) : c.surface,
                    side: BorderSide(
                      color: selected ? c.primary : (done ? c.success : c.divider),
                    ),
                    labelStyle: t.caption.copyWith(
                      color: selected ? c.buttonPrimaryFg : (done ? c.success : c.textPrimary),
                      fontWeight: FontWeight.w700,
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView(
                  children: [
                    if (!_isFullScreen) ...[
                      AnimatedSwitcher(
                        duration: context.scMotion.ms(220),
                        child: _CookingStepIllustration(
                          key: ValueKey('step-illust-$currentStep-${stepAction.key}-$isLastStep'),
                          action: stepAction,
                          stepNumber: currentStep + 1,
                          totalSteps: totalSteps,
                          isLastStep: isLastStep,
                          recipeName: widget.recipe.name,
                          recipeImageUrl: widget.recipe.imageUrl,
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    // Thanh Rảnh tay liên tục khi nấu ăn (hiện khi đang bật hoặc vừa nghe lệnh)
                    if (_handsFreeActive || _lastVoiceFeedback != null) ...[
                      LiquidGlassBox(
                        key: const ValueKey('step-hands-free-banner'),
                        level: _handsFreeActive ? LiquidGlassLevel.floating : LiquidGlassLevel.standard,
                        borderRadius: BorderRadius.circular(14),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        child: Row(
                          children: [
                            SmartCookSvgIcon(
                              'mic',
                              size: 16,
                              color: _handsFreeActive ? c.error : c.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _handsFreeActive
                                        ? (_handsFreeStatus ?? 'Rảnh tay liên tục đang nghe...')
                                        : 'Chế độ Rảnh tay (giọng nói)',
                                    style: t.caption.copyWith(
                                      color: _handsFreeActive ? c.primary : c.textPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    _lastVoiceFeedback ??
                                        'Nói: "Bước tiếp", "Quay lại", "Nguyên liệu", "Đọc lại", "Hẹn giờ 5 phút"',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: t.caption.copyWith(fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: _handsFreeActive
                                  ? _toggleHandsFree
                                  : () => setState(() => _lastVoiceFeedback = null),
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              ),
                              child: Text(_handsFreeActive ? 'Tắt' : 'Ẩn'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    SmartCookCard(
                      padding: EdgeInsets.all(_isFullScreen ? 22 : 18),
                      borderRadius: SmartCookRadius.lg,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              ScTag('BƯỚC ${currentStep + 1}'),
                              ScTag(_stepDurationLabel(currentStep)),
                              ScTag('Tổng ${widget.recipe.minutes} phút'),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Text(
                            stepText,
                            style: t.bodyLarge.copyWith(
                              fontSize: _isFullScreen ? 20 : 16,
                              height: _isFullScreen ? 1.5 : 1.4,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 1),
                                child: SmartCookSvgIcon('lightbulb', size: 16, color: c.accent),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  _cookingTipForStep(stepText),
                                  style: t.caption.copyWith(fontSize: _isFullScreen ? 13.5 : 12),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Material(
                            color: Colors.transparent,
                            child: CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              controlAffinity: ListTileControlAffinity.leading,
                              activeColor: c.success,
                              value: isCurrentDone,
                              onChanged: (_) => _toggleStepCompleted(currentStep),
                              title: Text('Đánh dấu bước đã xong', style: t.label),
                            ),
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: TextButton.icon(
                                    onPressed: _showTroubleshootingSheet,
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                      foregroundColor: c.primary,
                                    ),
                                    icon: SmartCookSvgIcon('lightbulb', size: 15, color: c.primary),
                                    label: const Text('Xử lý lỗi khi nấu?'),
                                  ),
                                ),
                              ),
                              ChoiceChip(
                                key: const ValueKey('step-hands-free-toggle'),
                                visualDensity: VisualDensity.compact,
                                avatar: SmartCookSvgIcon(
                                  'mic',
                                  size: 13,
                                  color: _handsFreeActive ? c.buttonPrimaryFg : c.primary,
                                ),
                                label: Text(
                                  _handsFreeActive ? 'Đang nghe' : 'Rảnh tay',
                                  style: t.caption.copyWith(
                                    color: _handsFreeActive ? c.buttonPrimaryFg : c.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                selected: _handsFreeActive,
                                selectedColor: c.primary,
                                onSelected: (_) => _toggleHandsFree(),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (_parallelTimers.isNotEmpty) ...[
                      SmartCookCard(
                        key: const ValueKey('step-parallel-timers-card'),
                        padding: const EdgeInsets.all(12),
                        borderRadius: SmartCookRadius.md,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Bộ đếm song song (${_parallelTimers.length})',
                              style: t.label.copyWith(fontSize: 13),
                            ),
                            const SizedBox(height: 8),
                            for (final slot in _parallelTimers) ...[
                              Row(
                                children: [
                                  SmartCookSvgIcon('timer', size: 16, color: c.primary),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(slot.label, style: t.bodySmall.copyWith(fontWeight: FontWeight.w600)),
                                  ),
                                  Text(
                                    _formatTime(slot.secondsLeft),
                                    style: t.label.copyWith(
                                      color: slot.secondsLeft == 0 ? c.error : c.primary,
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => _toggleParallelTimer(slot.id),
                                    icon: SmartCookSvgIcon(
                                      slot.running ? 'pause' : 'play',
                                      size: 14,
                                      color: c.primary,
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => _removeParallelTimer(slot.id),
                                    icon: SmartCookSvgIcon('close', size: 14, color: c.textSecondary),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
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
                              fontSize: _isFullScreen ? 46 : 40,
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
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            alignment: WrapAlignment.center,
                            children: [
                              for (final mins in [3, 5, 10])
                                ActionChip(
                                  label: Text('+${mins}p song song',
                                      style: const TextStyle(color: Colors.white, fontSize: 11.5)),
                                  backgroundColor: Colors.white.withValues(alpha: 0.14),
                                  side: BorderSide(color: Colors.white.withValues(alpha: 0.28)),
                                  onPressed: () => _addParallelTimer('Hẹn giờ ${mins}p', mins),
                                ),
                              ActionChip(
                                key: const ValueKey('step-add-parallel-timer-btn'),
                                label: const Text('+ Đặt thêm timer',
                                    style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700)),
                                backgroundColor: Colors.white.withValues(alpha: 0.20),
                                side: BorderSide(color: Colors.white.withValues(alpha: 0.4)),
                                onPressed: _showCustomParallelTimerDialog,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: SmartCookButton(
                      label: 'Quay lại',
                      icon: 'back',
                      secondary: true,
                      onPressed: currentStep > 0 ? _prevStep : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 3,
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

/// Phân loại động tác nấu ăn trung tính từ nội dung từng bước (không phụ thuộc
/// món chay/mặn hay ảnh mẫu ngẫu nhiên).
class _CookingActionMeta {
  const _CookingActionMeta({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.tone,
    required this.svgBody,
  });

  final String key;
  final String title;
  final String subtitle;
  final String tone;
  final String svgBody;

  static _CookingActionMeta fromStep(String stepText, {required bool isLastStep}) {
    final s = stepText.toLowerCase();

    bool hasAny(List<String> keywords) => keywords.any(s.contains);

    if (hasAny(['nước chấm', 'làm sốt', 'nước sốt', 'rưới sốt', 'khuấy', 'đánh tan', 'đánh trứng']) ||
        (s.contains('pha') && hasAny(['nước tương', 'nước mắm', 'chua ngọt', 'chanh', 'đường', 'muối', 'giấm', 'sốt', 'bột', 'gia vị', 'tương']))) {
      return _sauce;
    }
    if (hasAny(['dọn', 'bày', 'thưởng thức', 'trình bày', 'múc ra', 'xếp ra', 'cho ra đĩa', 'cho ra tô', 'cho ra chén', 'hoàn thành', 'hoàn tất'])) {
      return _serve;
    }
    if (hasAny(['xào', 'phi thơm', 'phi tỏi', 'phi hành'])) {
      return _stirfry;
    }
    if (hasAny(['chiên', 'rán', 'áp chảo', 'vàng giòn', 'cháy cạnh'])) {
      return _fry;
    }
    if (hasAny(['nướng', 'lò nướng', 'nồi chiên', 'khò'])) {
      return _bake;
    }
    if (hasAny(['hấp', 'xửng', 'đồ xôi', 'chưng'])) {
      return _steam;
    }
    if (hasAny(['cắt', 'thái', 'băm', 'bào', 'giã', 'đập dập', 'xé', 'chặt', 'khía'])) {
      return _chop;
    }
    if (hasAny(['rửa', 'sơ chế', 'ngâm', 'nhặt', 'gọt', 'bóc vỏ', 'làm sạch', 'để ráo'])) {
      return _prep;
    }
    if (hasAny(['ướp', 'thấm gia vị', 'nêm', 'rắc'])) {
      return _marinate;
    }
    if (hasAny(['trộn', 'cuốn', 'gói', 'nhồi', 'quết', 'vo viên', 'đảo đều', 'xóc'])) {
      return _mix;
    }
    if (hasAny(['nấu', 'luộc', 'đun', 'hầm', 'ninh', 'kho', 'rim', 'om', 'chần', 'trụng', 'canh', 'cháo', 'sôi'])) {
      return _boil;
    }
    return isLastStep ? _serve : _cook;
  }

  static const _prep = _CookingActionMeta(
    key: 'prep',
    title: 'Sơ chế & rửa sạch',
    subtitle: 'Làm sạch, ngâm và để ráo nguyên liệu',
    tone: 'teal',
    svgBody:
        '<path d="M22 48h52c-2 16-12 25-26 25S24 64 22 48Z" fill="#ACCENT" fill-opacity="0.24" stroke="#ACCENT" stroke-width="3.2" stroke-linejoin="round"/>'
        '<line x1="18" y1="48" x2="78" y2="48" stroke="#ACCENT" stroke-width="3.2" stroke-linecap="round"/>'
        '<circle cx="38" cy="58" r="2.2" fill="#ACCENT"/>'
        '<circle cx="48" cy="61" r="2.2" fill="#ACCENT"/>'
        '<circle cx="58" cy="58" r="2.2" fill="#ACCENT"/>'
        '<path d="M40 22c0 0-7 8.5-7 13a7 7 0 0 0 14 0c0-4.5-7-13-7-13Z" fill="#ACCENT" fill-opacity="0.32" stroke="#ACCENT" stroke-width="2.8" stroke-linejoin="round"/>'
        '<path d="M58 27c0 0-5 6-5 9.2a5 5 0 0 0 10 0c0-3.2-5-9.2-5-9.2Z" fill="#ACCENT" fill-opacity="0.32" stroke="#ACCENT" stroke-width="2.6" stroke-linejoin="round"/>',
  );

  static const _chop = _CookingActionMeta(
    key: 'chop',
    title: 'Cắt thái & băm nhỏ',
    subtitle: 'Chia miếng đều nhau để chín đồng loạt',
    tone: 'honey',
    svgBody:
        '<rect x="18" y="54" width="52" height="18" rx="6" fill="#ACCENT" fill-opacity="0.22" stroke="#ACCENT" stroke-width="3.2"/>'
        '<rect x="68" y="59" width="10" height="8" rx="4" stroke="#ACCENT" stroke-width="3"/>'
        '<path d="M28 45 55 24l9 10-20 14H28Z" fill="#ACCENT" fill-opacity="0.34" stroke="#ACCENT" stroke-width="3" stroke-linejoin="round"/>'
        '<line x1="60" y1="29" x2="72" y2="20" stroke="#ACCENT" stroke-width="4.5" stroke-linecap="round"/>'
        '<circle cx="32" cy="63" r="2.6" fill="#ACCENT"/>'
        '<circle cx="42" cy="63" r="2.6" fill="#ACCENT"/>'
        '<circle cx="52" cy="63" r="2.6" fill="#ACCENT"/>',
  );

  static const _sauce = _CookingActionMeta(
    key: 'sauce',
    title: 'Pha nước chấm & sốt',
    subtitle: 'Khuấy tan gia vị, cân bằng vị vừa ăn',
    tone: 'peach',
    svgBody:
        '<path d="M20 50h56c-1.5 15-12 24-28 24S21.5 65 20 50Z" fill="#ACCENT" fill-opacity="0.24" stroke="#ACCENT" stroke-width="3.2" stroke-linejoin="round"/>'
        '<ellipse cx="48" cy="50" rx="28" ry="6.5" fill="#ACCENT" fill-opacity="0.34" stroke="#ACCENT" stroke-width="3"/>'
        '<line x1="56" y1="49" x2="72" y2="24" stroke="#ACCENT" stroke-width="3.6" stroke-linecap="round"/>'
        '<path d="M36 22c0 0-5 6-5 9.2a5 5 0 0 0 10 0c0-3.2-5-9.2-5-9.2Z" fill="#ACCENT" fill-opacity="0.4" stroke="#ACCENT" stroke-width="2.6" stroke-linejoin="round"/>'
        '<circle cx="45" cy="50" r="2.2" fill="#ACCENT"/>'
        '<circle cx="52" cy="48.5" r="1.8" fill="#ACCENT"/>',
  );

  static const _marinate = _CookingActionMeta(
    key: 'marinate',
    title: 'Ướp & nêm gia vị',
    subtitle: 'Nêm vừa tay để thấm đều hương vị',
    tone: 'accent',
    svgBody:
        '<rect x="38" y="20" width="20" height="26" rx="5" transform="rotate(-24 48 33)" fill="#ACCENT" fill-opacity="0.28" stroke="#ACCENT" stroke-width="3"/>'
        '<line x1="36" y1="24" x2="53" y2="16" stroke="#ACCENT" stroke-width="3.2" stroke-linecap="round"/>'
        '<circle cx="54" cy="52" r="2.1" fill="#ACCENT"/>'
        '<circle cx="62" cy="55" r="2.1" fill="#ACCENT"/>'
        '<circle cx="46" cy="56" r="1.9" fill="#ACCENT"/>'
        '<path d="M22 61h52c-2 10-11 16-26 16S24 71 22 61Z" fill="#ACCENT" fill-opacity="0.2" stroke="#ACCENT" stroke-width="3.2" stroke-linejoin="round"/>',
  );

  static const _mix = _CookingActionMeta(
    key: 'mix',
    title: 'Trộn đều & tạo hình',
    subtitle: 'Đảo nhẹ tay để nguyên liệu hòa quyện',
    tone: 'primary',
    svgBody:
        '<path d="M20 50h56c-2 16-12 25-28 25S22 66 20 50Z" fill="#ACCENT" fill-opacity="0.24" stroke="#ACCENT" stroke-width="3.2" stroke-linejoin="round"/>'
        '<line x1="17" y1="50" x2="79" y2="50" stroke="#ACCENT" stroke-width="3.2" stroke-linecap="round"/>'
        '<path d="M34 38c3-9 11-14 20-12" fill="none" stroke="#ACCENT" stroke-width="3" stroke-linecap="round"/>'
        '<polyline points="49 21 55 26 49 31" fill="none" stroke="#ACCENT" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round"/>'
        '<line x1="56" y1="49" x2="70" y2="23" stroke="#ACCENT" stroke-width="3.4" stroke-linecap="round"/>',
  );

  static const _stirfry = _CookingActionMeta(
    key: 'stirfry',
    title: 'Phi thơm & xào',
    subtitle: 'Đảo nhanh tay trên lửa phù hợp',
    tone: 'peach',
    svgBody:
        '<path d="M18 52h46c-1.5 11-10 18-23 18S19.5 63 18 52Z" fill="#ACCENT" fill-opacity="0.28" stroke="#ACCENT" stroke-width="3.2" stroke-linejoin="round"/>'
        '<line x1="64" y1="52" x2="80" y2="42" stroke="#ACCENT" stroke-width="4.2" stroke-linecap="round"/>'
        '<path d="M30 41c-2-5 2-8 0-13" fill="none" stroke="#ACCENT" stroke-width="2.8" stroke-linecap="round"/>'
        '<path d="M41 40c-2-6 2-9 0-15" fill="none" stroke="#ACCENT" stroke-width="2.8" stroke-linecap="round"/>'
        '<path d="M52 41c-2-5 2-8 0-13" fill="none" stroke="#ACCENT" stroke-width="2.8" stroke-linecap="round"/>'
        '<path d="M33 77c2-4 5-4 8 0 3-4 6-4 8 0" fill="none" stroke="#ACCENT" stroke-width="2.8" stroke-linecap="round"/>',
  );

  static const _fry = _CookingActionMeta(
    key: 'fry',
    title: 'Chiên & áp chảo',
    subtitle: 'Canh lửa vừa để vàng đều bên ngoài',
    tone: 'honey',
    svgBody:
        '<rect x="18" y="51" width="46" height="14" rx="7" fill="#ACCENT" fill-opacity="0.28" stroke="#ACCENT" stroke-width="3.2"/>'
        '<line x1="64" y1="58" x2="80" y2="54" stroke="#ACCENT" stroke-width="4.2" stroke-linecap="round"/>'
        '<circle cx="30" cy="40" r="3" fill="#ACCENT" fill-opacity="0.45"/>'
        '<circle cx="42" cy="34" r="4" fill="#ACCENT" fill-opacity="0.35" stroke="#ACCENT" stroke-width="2"/>'
        '<circle cx="53" cy="41" r="2.6" fill="#ACCENT" fill-opacity="0.45"/>'
        '<path d="M41 72c0 0-4.5 3.5-4.5 6.2a4.5 4.5 0 0 0 9 0C45.5 75.5 41 72 41 72Z" fill="#ACCENT"/>',
  );

  static const _bake = _CookingActionMeta(
    key: 'bake',
    title: 'Nướng & nồi chiên',
    subtitle: 'Giữ nhiệt ổn định, trở mặt khi cần',
    tone: 'peach',
    svgBody:
        '<rect x="20" y="24" width="56" height="50" rx="10" fill="#ACCENT" fill-opacity="0.18" stroke="#ACCENT" stroke-width="3.2"/>'
        '<line x1="20" y1="36" x2="76" y2="36" stroke="#ACCENT" stroke-width="2.6"/>'
        '<circle cx="32" cy="30" r="2.2" fill="#ACCENT"/>'
        '<circle cx="42" cy="30" r="2.2" fill="#ACCENT"/>'
        '<circle cx="64" cy="30" r="2.2" fill="#ACCENT"/>'
        '<rect x="29" y="44" width="38" height="22" rx="4" fill="#ACCENT" fill-opacity="0.24" stroke="#ACCENT" stroke-width="2.6"/>'
        '<path d="M38 59c-1.5-3 1.5-5 0-8M48 59c-1.5-3 1.5-5 0-8M58 59c-1.5-3 1.5-5 0-8" fill="none" stroke="#ACCENT" stroke-width="2.4" stroke-linecap="round"/>',
  );

  static const _steam = _CookingActionMeta(
    key: 'steam',
    title: 'Hấp cách thủy',
    subtitle: 'Đun sôi nước và giữ kín hơi đều',
    tone: 'teal',
    svgBody:
        '<rect x="24" y="44" width="48" height="14" rx="4" fill="#ACCENT" fill-opacity="0.2" stroke="#ACCENT" stroke-width="3"/>'
        '<rect x="24" y="58" width="48" height="14" rx="5" fill="#ACCENT" fill-opacity="0.3" stroke="#ACCENT" stroke-width="3"/>'
        '<path d="M22 44c4-9 14-12 26-12s22 3 26 12Z" fill="#ACCENT" fill-opacity="0.24" stroke="#ACCENT" stroke-width="3" stroke-linejoin="round"/>'
        '<path d="M38 25c-1.5-3.5 1.5-5 0-8M48 24c-1.5-3.5 1.5-5 0-8M58 25c-1.5-3.5 1.5-5 0-8" fill="none" stroke="#ACCENT" stroke-width="2.6" stroke-linecap="round"/>',
  );

  static const _boil = _CookingActionMeta(
    key: 'boil',
    title: 'Nấu, luộc & đun',
    subtitle: 'Theo dõi độ sôi và thời gian chín',
    tone: 'primary',
    svgBody:
        '<rect x="23" y="42" width="50" height="30" rx="8" fill="#ACCENT" fill-opacity="0.26" stroke="#ACCENT" stroke-width="3.2"/>'
        '<line x1="16" y1="48" x2="23" y2="48" stroke="#ACCENT" stroke-width="3.6" stroke-linecap="round"/>'
        '<line x1="73" y1="48" x2="80" y2="48" stroke="#ACCENT" stroke-width="3.6" stroke-linecap="round"/>'
        '<line x1="20" y1="42" x2="76" y2="42" stroke="#ACCENT" stroke-width="3.2" stroke-linecap="round"/>'
        '<path d="M36 33c-2-5 2-7 0-12M48 32c-2-5 2-7 0-12M60 33c-2-5 2-7 0-12" fill="none" stroke="#ACCENT" stroke-width="2.8" stroke-linecap="round"/>',
  );

  static const _serve = _CookingActionMeta(
    key: 'serve',
    title: 'Trình bày & thưởng thức',
    subtitle: 'Bày ra đĩa, tô đẹp mắt và dùng ngay',
    tone: 'success',
    svgBody:
        '<path d="M22 60c0-14 11.6-25 26-25s26 11 26 25Z" fill="#ACCENT" fill-opacity="0.26" stroke="#ACCENT" stroke-width="3.2" stroke-linejoin="round"/>'
        '<circle cx="48" cy="31" r="4" fill="#ACCENT"/>'
        '<line x1="16" y1="66" x2="80" y2="66" stroke="#ACCENT" stroke-width="3.6" stroke-linecap="round"/>'
        '<path d="M28 28v6M25 31h6M70 25v6M67 28h6" stroke="#ACCENT" stroke-width="2.6" stroke-linecap="round"/>',
  );

  static const _cook = _CookingActionMeta(
    key: 'cook',
    title: 'Thực hiện chế biến',
    subtitle: 'Làm theo đúng trình tự hướng dẫn bên dưới',
    tone: 'primary',
    svgBody:
        '<path d="M30 48a10 10 0 0 1 2-19.6 14 14 0 0 1 28 0A10 10 0 0 1 62 48v18H30V48Z" fill="#ACCENT" fill-opacity="0.24" stroke="#ACCENT" stroke-width="3.2" stroke-linejoin="round"/>'
        '<line x1="30" y1="56" x2="62" y2="56" stroke="#ACCENT" stroke-width="2.8"/>'
        '<line x1="40" y1="60" x2="40" y2="66" stroke="#ACCENT" stroke-width="2.4" stroke-linecap="round"/>'
        '<line x1="52" y1="60" x2="52" y2="66" stroke="#ACCENT" stroke-width="2.4" stroke-linecap="round"/>',
  );
}

/// Banner minh họa thao tác từng bước bằng vector SVG trung tính;
/// riêng bước cuối hiển thị ảnh thành phẩm thật của công thức.
class _CookingStepIllustration extends StatelessWidget {
  const _CookingStepIllustration({
    super.key,
    required this.action,
    required this.stepNumber,
    required this.totalSteps,
    required this.isLastStep,
    required this.recipeName,
    required this.recipeImageUrl,
  });

  final _CookingActionMeta action;
  final int stepNumber;
  final int totalSteps;
  final bool isLastStep;
  final String recipeName;
  final String recipeImageUrl;

  Color _resolveAccent(SmartCookColors c) => switch (action.tone) {
        'teal' => c.teal,
        'peach' => c.peach,
        'honey' => c.honey,
        'accent' => c.accent,
        'success' => c.success,
        _ => c.primary,
      };

  String _toHex(Color color) {
    final r = (color.r * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
    final g = (color.g * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
    final b = (color.b * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
    return '#$r$g$b';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;

    final showFinishedPhoto =
        isLastStep && !SmartCookAssetResolver.isPlaceholderPostImage(recipeImageUrl);
    if (showFinishedPhoto) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(SmartCookRadius.lg),
        child: SizedBox(
          height: 165,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              SmartCookFoodImage(
                imagePath: recipeImageUrl,
                title: recipeName,
                height: 165,
                width: double.infinity,
                borderRadius: SmartCookRadius.lg,
                fallbackIcon: 'cooking-pot',
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.72),
                    ],
                    stops: const [0.45, 1.0],
                  ),
                ),
              ),
              Positioned(
                left: 14,
                right: 14,
                bottom: 12,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: c.primary.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Bước cuối • Ảnh thành phẩm',
                        style: t.caption.copyWith(
                          color: c.buttonPrimaryFg,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      recipeName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.h3.copyWith(color: Colors.white, fontSize: 15.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final accent = _resolveAccent(c);
    final svgHex = _toHex(c.isDark ? Color.lerp(accent, Colors.white, 0.25)! : accent);
    final svgString =
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 96 96">${action.svgBody.replaceAll('#ACCENT', svgHex)}</svg>';

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 136),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(SmartCookRadius.lg),
        border: Border.all(color: accent.withValues(alpha: c.isDark ? 0.35 : 0.25)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: c.isDark
              ? [
                  accent.withValues(alpha: 0.22),
                  c.surfaceSecondary.withValues(alpha: 0.95),
                ]
              : [
                  accent.withValues(alpha: 0.14),
                  accent.withValues(alpha: 0.04),
                ],
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(SmartCookRadius.lg),
        child: Stack(
          children: [
            Positioned(
              right: -24,
              top: -24,
              child: Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent.withValues(alpha: c.isDark ? 0.10 : 0.08),
                ),
              ),
            ),
            Positioned(
              left: -18,
              bottom: -28,
              child: Container(
                width: 86,
                height: 86,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent.withValues(alpha: c.isDark ? 0.08 : 0.06),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: Row(
                children: [
                  Container(
                    width: 92,
                    height: 92,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: c.isDark
                          ? c.surface.withValues(alpha: 0.55)
                          : Colors.white.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: accent.withValues(alpha: 0.28)),
                    ),
                    child: SvgPicture.string(svgString),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ScTag(
                          'Minh họa thao tác • $stepNumber/$totalSteps',
                          color: accent.withValues(alpha: c.isDark ? 0.24 : 0.16),
                          textColor: c.isDark
                              ? Color.lerp(accent, Colors.white, 0.30)!
                              : accent,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          action.title,
                          style: t.h3.copyWith(fontSize: 16.5),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          action.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepCompletionDialog extends StatefulWidget {
  const _StepCompletionDialog({
    required this.recipe,
    required this.state,
    required this.cookedServings,
    required this.summary,
    required this.cookingSessionId,
    required this.alreadyDeductedFridge,
    required this.alreadySavedDiary,
    required this.initialMealType,
    required this.effectiveIngredientsPayload,
    required this.onFlagsUpdated,
    required this.onFinished,
  });

  final Recipe recipe;
  final AppState? state;
  final int cookedServings;
  final RecipeNutritionSummary summary;
  final String cookingSessionId;
  final bool alreadyDeductedFridge;
  final bool alreadySavedDiary;
  final String initialMealType;
  final List<Map<String, dynamic>> effectiveIngredientsPayload;
  final void Function(bool deducted, bool savedDiary) onFlagsUpdated;
  final Future<void> Function({
    required bool openShareSheet,
    String? message,
    required bool savedDiaryNow,
  }) onFinished;

  @override
  State<_StepCompletionDialog> createState() => _StepCompletionDialogState();
}

class _StepCompletionDialogState extends State<_StepCompletionDialog> {
  late bool _deductFromFridge;
  late bool _saveToDiary;
  late String _mealType;
  double _eatenServings = 1.0;
  late final TextEditingController _eatenCtrl;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _deductFromFridge = widget.state != null && !widget.alreadyDeductedFridge;
    _saveToDiary = widget.state != null && !widget.alreadySavedDiary;
    _mealType = widget.initialMealType;
    _eatenCtrl = TextEditingController(text: '1');
  }

  @override
  void dispose() {
    _eatenCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit({required bool openShareSheet}) async {
    if (_busy) return;
    String? msg;
    bool savedDiaryNow = false;
    final state = widget.state;
    final needDeduct = _deductFromFridge && !widget.alreadyDeductedFridge;
    final needDiary = _saveToDiary && !widget.alreadySavedDiary;

    if (state != null && (needDeduct || needDiary)) {
      setState(() => _busy = true);
      try {
        final nutritionApi = NutritionApi(state.api);
        final outcome = await nutritionApi.completeCooking(
          cookingSessionId: widget.cookingSessionId,
          recipeId: widget.recipe.id,
          recipeName: widget.recipe.name,
          cookedServings: widget.cookedServings,
          eatenServings: _eatenServings > 0 ? _eatenServings : 1.0,
          mealType: _mealType,
          deductFridge: needDeduct,
          saveToDiary: needDiary,
          customIngredients: widget.effectiveIngredientsPayload,
          offlineDeductCallback: () async {
            await state.consumeAfterCooking(widget.recipe, servings: widget.cookedServings);
          },
        );
        if (outcome.rawFridgeItems != null) {
          state.syncFridgeFromRawJson(outcome.rawFridgeItems!);
        }
        await state.markRecipeCompletedManually(widget.recipe, silent: true);
        final didDeduct = outcome.result.fridgeDeducted || outcome.result.alreadyDeducted;
        final didDiary = outcome.result.diarySaved || outcome.result.alreadySavedToDiary;
        widget.onFlagsUpdated(didDeduct, didDiary);
        savedDiaryNow = didDiary;
        msg = outcome.result.message;
      } catch (e) {
        if (state.api.isConfigured && state.isLoggedIn) {
          if (needDeduct) {
            await state.consumeAfterCooking(widget.recipe, servings: widget.cookedServings);
          }
          await state.markRecipeCompletedManually(widget.recipe, silent: true);
          await state.enqueueOfflineRecipeComplete({
            'cookingSessionId': widget.cookingSessionId,
            'recipeId': widget.recipe.id,
            'recipeName': widget.recipe.name,
            'cookedServings': widget.cookedServings,
            'eatenServings': _eatenServings > 0 ? _eatenServings : 1.0,
            'mealType': _mealType,
            'deductFridge': needDeduct,
            'saveToDiary': needDiary,
            'customIngredients': widget.effectiveIngredientsPayload,
          });
          widget.onFlagsUpdated(needDeduct, needDiary);
          savedDiaryNow = needDiary;
          msg = 'Mất kết nối tạm thời: đã lưu hoàn thành món ở chế độ ngoại tuyến và sẽ tự đồng bộ lại!';
        } else {
          msg = e.toString().replaceFirst('Exception: ', '');
        }
      }
    }

    if (mounted) Navigator.pop(context);
    await widget.onFinished(
      openShareSheet: openShareSheet,
      message: msg,
      savedDiaryNow: savedDiaryNow,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final eaten = widget.summary.perServing.scale(_eatenServings > 0 ? _eatenServings : 1.0);
    final eatenLabel = _eatenServings == _eatenServings.roundToDouble()
        ? '${_eatenServings.toInt()}'
        : _eatenServings.toStringAsFixed(1);

    final bodyWidget = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SmartCookSvgIcon('chef-hat', color: c.primary, size: 22),
            const SizedBox(width: 8),
            Expanded(child: Text('Hoàn thành món ăn', style: t.h2)),
          ],
        ),
        const SizedBox(height: 10),
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: c.primarySoft,
                    borderRadius: BorderRadius.circular(SmartCookRadius.md),
                    border: Border.all(color: c.primary.withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tổng món (${widget.cookedServings} phần): ${widget.summary.total.calories.round()} kcal',
                        style: t.caption.copyWith(color: c.textSecondary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Đã ăn ($eatenLabel phần): ${eaten.calories.round()} kcal',
                        style: t.h3.copyWith(fontSize: 15.5, color: c.isDark ? c.primary : c.primaryDeep),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Đạm ${eaten.protein}g • Carb ${eaten.carb}g • Béo ${eaten.fat}g • Xơ ${eaten.fiber}g • Natri ${eaten.sodiumMg.round()}mg',
                        style: t.caption.copyWith(fontSize: 11, color: c.textPrimary),
                      ),
                    ],
                  ),
                ),
                if (widget.state != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: Text('Khẩu phần đã ăn:', style: t.label.copyWith(fontSize: 12.5))),
                      SizedBox(
                        width: 66,
                        height: 32,
                        child: TextField(
                          controller: _eatenCtrl,
                          enabled: !_busy,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          textAlign: TextAlign.center,
                          style: t.caption.copyWith(color: c.textPrimary, fontWeight: FontWeight.w700),
                          decoration: InputDecoration(
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          onChanged: (raw) {
                            final parsed = double.tryParse(raw.replaceAll(',', '.').trim());
                            if (parsed != null && parsed > 0) {
                              setState(() => _eatenServings = parsed);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [0.5, 1.0, 1.5, 2.0].map((v) {
                      final selected = (_eatenServings - v).abs() < 0.01;
                      final lbl = v == v.roundToDouble() ? '${v.toInt()} phần' : '$v phần';
                      return ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        label: Text(
                          lbl,
                          style: t.caption.copyWith(
                            fontSize: 11.5,
                            color: selected ? c.buttonPrimaryFg : c.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        selected: selected,
                        selectedColor: c.primary,
                        checkmarkColor: c.buttonPrimaryFg,
                        onSelected: _busy
                            ? null
                            : (_) => setState(() {
                                  _eatenServings = v;
                                  _eatenCtrl.text = v == v.roundToDouble() ? '${v.toInt()}' : '$v';
                                }),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text('Bữa:', style: t.caption.copyWith(fontWeight: FontWeight.w700)),
                      ...const [
                        ('sang', 'Sáng'),
                        ('trua', 'Trưa'),
                        ('toi', 'Tối'),
                        ('phu', 'Phụ'),
                      ].map((pair) {
                        final selected = _mealType == pair.$1;
                        return ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          label: Text(
                            pair.$2,
                            style: t.caption.copyWith(
                              fontSize: 11.5,
                              color: selected ? c.buttonPrimaryFg : c.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          selected: selected,
                          selectedColor: c.primary,
                          checkmarkColor: c.buttonPrimaryFg,
                          onSelected: _busy ? null : (_) => setState(() => _mealType = pair.$1),
                        );
                      }),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _CompactCheckRow(
                    value: widget.alreadyDeductedFridge ? true : _deductFromFridge,
                    enabled: !_busy && !widget.alreadyDeductedFridge,
                    title: 'Tự động trừ nguyên liệu đã dùng khỏi Tủ lạnh',
                    subtitle: widget.alreadyDeductedFridge ? 'Đã trừ cho phiên nấu này' : null,
                    onChanged: (v) => setState(() => _deductFromFridge = v),
                  ),
                  const SizedBox(height: 4),
                  _CompactCheckRow(
                    value: widget.alreadySavedDiary ? true : _saveToDiary,
                    enabled: !_busy && !widget.alreadySavedDiary,
                    title: 'Lưu vào Nhật ký dinh dưỡng',
                    subtitle: widget.alreadySavedDiary
                        ? 'Đã lưu cho phiên nấu này'
                        : '${eaten.calories.round()} kcal • ${NutritionApi.mealLabelOf(_mealType)}',
                    onChanged: (v) => setState(() => _saveToDiary = v),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (widget.state != null) ...[
          const SizedBox(height: 10),
          SmartCookButton(
            label: _busy ? 'Đang cập nhật...' : 'Chụp ảnh & Khoe thành phẩm',
            icon: 'camera',
            height: 44,
            onPressed: _busy ? null : () => _submit(openShareSheet: true),
          ),
        ],
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _busy ? null : () => _submit(openShareSheet: false),
            child: Text(
              _busy
                  ? 'Đang cập nhật...'
                  : (_deductFromFridge && !widget.alreadyDeductedFridge
                      ? 'Hoàn tất & Trừ tủ lạnh'
                      : (_saveToDiary && !widget.alreadySavedDiary ? 'Hoàn tất & Lưu nhật ký' : 'Hoàn tất')),
              style: t.label.copyWith(color: c.primary),
            ),
          ),
        ),
      ],
    );

    if (!context.scGlass.enabled) {
      return AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        content: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.78),
          child: bodyWidget,
        ),
      );
    }

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 440, maxHeight: MediaQuery.sizeOf(context).height * 0.82),
        child: LiquidGlassBox(
          level: LiquidGlassLevel.modal,
          borderRadius: BorderRadius.circular(26),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
          child: bodyWidget,
        ),
      ),
    );
  }
}

class _CompactCheckRow extends StatelessWidget {
  const _CompactCheckRow({
    required this.value,
    required this.enabled,
    required this.title,
    this.subtitle,
    required this.onChanged,
  });

  final bool value;
  final bool enabled;
  final String title;
  final String? subtitle;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: enabled ? () => onChanged(!value) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: Checkbox(
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                activeColor: c.primary,
                value: value,
                onChanged: enabled ? (v) => onChanged(v ?? false) : null,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: t.label.copyWith(fontSize: 12.5)),
                  if (subtitle != null)
                    Text(subtitle!, style: t.caption.copyWith(fontSize: 11)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CookingTimerSlot {
  _CookingTimerSlot({
    required this.id,
    required this.label,
    required this.totalSeconds,
    required this.secondsLeft,
    required this.running,
  });

  final String id;
  final String label;
  final int totalSeconds;
  int secondsLeft;
  bool running;
}

class _ParallelTimerDialog extends StatefulWidget {
  const _ParallelTimerDialog({required this.defaultIndex});
  final int defaultIndex;

  @override
  State<_ParallelTimerDialog> createState() => _ParallelTimerDialogState();
}

class _ParallelTimerDialogState extends State<_ParallelTimerDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _minCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: 'Bếp ${widget.defaultIndex}');
    _minCtrl = TextEditingController(text: '10');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _minCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Thêm bộ hẹn giờ song song'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(labelText: 'Tên nồi / món (VD: Hầm canh)'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _minCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Số phút'),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hủy')),
        ElevatedButton(
          onPressed: () {
            final label = _nameCtrl.text.trim();
            final mins = int.tryParse(_minCtrl.text.trim()) ?? 10;
            Navigator.pop(context, (label: label, minutes: mins));
          },
          child: const Text('Bắt đầu'),
        ),
      ],
    );
  }
}
