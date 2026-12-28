import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartcook/core/app_theme.dart';
import 'package:smartcook/core/dietary_matcher.dart';
import 'package:smartcook/core/meal_planner.dart';
import 'package:smartcook/models/app_models.dart';
import 'package:smartcook/screens/ai_screen.dart';
import 'package:smartcook/screens/food_diary_screen.dart';
import 'package:smartcook/screens/learning_hub_screen.dart';
import 'package:smartcook/screens/step_cooking_screen.dart';
import 'package:smartcook/services/api_service.dart';
import 'package:smartcook/services/nutrition_api.dart';
import 'package:smartcook/services/voice_service.dart';
import 'package:smartcook/state/app_state.dart';

Widget _wrapPhone(Widget child) {
  return SmartCookMotionScope(
    data: const SmartCookMotionData(userEnabled: false, systemDisableAnimations: true),
    child: MaterialApp(
      theme: AppTheme.light,
      home: child,
    ),
  );
}

void _setPhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('SmartCook AI Ecosystem - Unit Logic & Models', () {
    test('MealPlanner.aggregatedIngredients merges kg+g without mixing g+ml and deducts fridge stock', () {
      final r1 = Recipe(
        id: 'r-m1',
        name: 'Bò xào 1',
        category: 'Món trưa',
        minutes: 20,
        difficulty: 'Dễ',
        cost: 60000,
        servings: 2,
        description: '',
        ingredients: [
          RecipeIngredient('Thịt bò', 0.2, 'kg'),
          RecipeIngredient('Nước lọc', 200, 'ml'),
        ],
        steps: const ['Xào chín'],
      );
      final r2 = Recipe(
        id: 'r-m2',
        name: 'Bò xào 2',
        category: 'Món tối',
        minutes: 20,
        difficulty: 'Dễ',
        cost: 70000,
        servings: 2,
        description: '',
        ingredients: [
          RecipeIngredient('Thịt bò', 300, 'g'),
          RecipeIngredient('Đường', 50, 'g'),
          RecipeIngredient('Mật ong', 30, 'ml'),
        ],
        steps: const ['Nấu'],
      );
      final plan = MealPlanResult(
        budget: 500000,
        members: 2,
        days: [
          [
            PlannedMeal(day: 0, slot: MealSlot.lunch, recipe: r1, cost: 60000),
            PlannedMeal(day: 0, slot: MealSlot.dinner, recipe: r2, cost: 70000),
          ],
          for (int i = 1; i < 7; i++) [],
        ],
      );
      final fridge = [
        FridgeItem(
          id: 'f-beef',
          name: 'Thịt bò',
          quantity: 100,
          unit: 'g',
          expiry: DateTime.now().add(const Duration(days: 2)),
        ),
        FridgeItem(
          id: 'f-bad',
          name: 'Đường',
          quantity: 500,
          unit: 'g',
          expiry: DateTime.now().add(const Duration(days: 2)),
          freshnessStatus: 'hong',
        ),
      ];

      final agg = MealPlanner.aggregatedIngredients(plan, fridge);
      final beef = agg.firstWhere((e) => e.name.toLowerCase().contains('thịt bò'));
      expect(beef.amount, closeTo(500, 1));
      expect(beef.unit, equals('g'));
      expect(beef.inFridge, isFalse);
      expect(beef.missingAmount, closeTo(400, 1));

      final sugar = agg.firstWhere((e) => e.name == 'Đường');
      expect(sugar.inFridge, isFalse);
      final honey = agg.firstWhere((e) => e.name == 'Mật ong');
      expect(honey.unit, equals('ml'));
    });

    test('DietaryMatcher detects dau hao / ca dieu hong and normalizes diet aliases', () {
      expect(DietaryMatcher.normalizeDiet('an_chay'), equals(DietaryMatcher.dietVegetarian));
      expect(DietaryMatcher.normalizeDiet('it_chat_beo'), equals(DietaryMatcher.dietLowOil));

      final oysterVegDish = Recipe(
        id: 'd1',
        name: 'Cải thìa xào dầu hào',
        category: 'Món xào',
        minutes: 10,
        difficulty: 'Dễ',
        cost: 25000,
        servings: 2,
        description: '',
        ingredients: [RecipeIngredient('Cải thìa', 300, 'g'), RecipeIngredient('Dầu hào', 1, 'muỗng')],
        steps: const ['Xào nhanh'],
      );
      expect(DietaryMatcher.effectiveDietaryTags(oysterVegDish).contains(DietaryMatcher.dietVegetarian), isFalse);
      expect(DietaryMatcher.findConflictingTerms(oysterVegDish, ['hải sản']), isNotEmpty);
    });

    test('Models parse stepDurations, sourceType, category and AppNotification timeAgo', () {
      final r = Recipe.fromJson({
        'id': 'r1',
        'name': 'Trứng hấp',
        'category': 'Món sáng',
        'minutes': 15,
        'steps': ['Đánh trứng', 'Hấp'],
        'stepDurations': [3, 9],
      });
      expect(r.stepDurations, equals([3, 9]));

      final s = ShoppingItem.fromJson({
        'id': 's1',
        'name': 'Cà chua',
        'amount': 3,
        'unit': 'quả',
        'price': 12000,
        'sourceType': 'meal_plan',
        'category': 'Rau củ',
      });
      expect(s.sourceType, equals('meal_plan'));
      expect(s.category, equals('Rau củ'));

      final n = AppNotification.fromJson({
        'id': 'n1',
        'title': 'Test',
        'content': 'Content',
        'type': 'ai',
        'createdAt': DateTime.now().subtract(const Duration(minutes: 15)).toIso8601String(),
      });
      expect(n.timeAgo, contains('phút trước'));
    });

    test('VoiceService falls back gracefully on unsupported desktop VM and logout resets progression', () async {
      await smartCookVoiceService.refreshCapabilities();
      final spoken = await smartCookVoiceService.listenVietnamese();
      final ttsOk = await smartCookVoiceService.speak('Xin chào');
      expect(spoken, isNull);
      expect(ttsOk, isFalse);

      final state = AppState();
      addTearDown(state.dispose);
      state.isVip = true;
      state.userExp = 240;
      state.unlockedThemeKeys.add('sakura');
      await state.logout();
      expect(state.isVip, isFalse);
      expect(state.userExp, equals(0));
      expect(state.unlockedThemeKeys, isEmpty);
      expect(state.mealPlan, isNull);
    });
  });

  group('SmartCook AI Ecosystem - Widget & Action Preview Flows', () {
    testWidgets('AiScreen renders ActionPreviewCard, scales serving, confirms and calls /confirm', (tester) async {
      _setPhoneViewport(tester);
      String? confirmPath;
      Map<String, dynamic>? confirmBody;

      final client = MockClient((req) async {
        if (req.url.path == '/api/ai/chat') {
          return http.Response(
            jsonEncode({
              'sessionId': 'sess-101',
              'intent': 'ADD_NUTRITION_LOG',
              'reply': 'Đã phân tích bữa sáng gồm Bánh mì thịt (~420 kcal).',
              'richReply': '🍽️ Đã phân tích **Bữa sáng** (~**420 kcal**).',
              'provider': 'gemini',
              'cardType': 'NutritionLogPreview',
              'cards': [],
              'actionPreview': {
                'id': 'act-log-1',
                'actionType': 'SAVE_NUTRITION_LOG',
                'title': 'Ghi nhận Bữa sáng (~420 kcal)',
                'summary': 'Số liệu ước tính tham khảo',
                'status': 'PENDING_CONFIRMATION',
                'payload': {
                  'mealType': 'sang',
                  'items': [
                    {
                      'dishName': 'Bánh mì thịt',
                      'servingMultiplier': 1.0,
                      'calories': 420.0,
                      'baseCalories': 420.0,
                      'protein': 18.0,
                      'baseProtein': 18.0,
                      'carb': 50.0,
                      'baseCarb': 50.0,
                      'fat': 15.0,
                      'baseFat': 15.0,
                      'sourceLabel': 'Ước tính tham khảo',
                    },
                  ],
                },
              },
              'suggestions': ['Thống kê dinh dưỡng hôm nay'],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (req.url.path == '/api/ai/actions/act-log-1/confirm') {
          confirmPath = req.url.path;
          confirmBody = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'message': 'Đã lưu 1 món vào Nhật ký dinh dưỡng!',
              'action': {
                'id': 'act-log-1',
                'actionType': 'SAVE_NUTRITION_LOG',
                'title': 'Ghi nhận Bữa sáng (~630 kcal)',
                'status': 'CONFIRMED',
                'payload': confirmBody,
              },
              'result': {'savedCount': 1},
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response(
          jsonEncode({'items': [], 'topics': [], 'progression': {}}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final api = ApiService(baseUrl: 'http://localhost:8081', client: client);
      api.accessToken = 'fake-jwt';
      final state = AppState(apiService: api)..isLoggedIn = true;
      addTearDown(state.dispose);

      await tester.pumpWidget(_wrapPhone(AiScreen(state: state)));
      await tester.pump();

      await tester.enterText(find.byType(TextField), 'Sáng nay ăn 1 ổ bánh mì thịt');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('GEMINI AI'), findsOneWidget);
      final chatScroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
      chatScroll.position.jumpTo(chatScroll.position.maxScrollExtent);
      await tester.pump();
      chatScroll.position.jumpTo(chatScroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      await Scrollable.ensureVisible(
        tester.element(find.byTooltip('Tăng khẩu phần')),
        alignment: 0.3,
      );
      await tester.pumpAndSettle();
      expect(find.text('CHỜ XÁC NHẬN'), findsOneWidget);
      expect(find.text('Bánh mì thịt'), findsOneWidget);
      expect(find.text('1.0x'), findsOneWidget);

      // Tăng khẩu phần từ 1.0x -> 1.5x và bấm Lưu Nhật ký
      await tester.tap(find.byTooltip('Tăng khẩu phần'));
      await tester.pump();
      expect(find.text('1.5x'), findsOneWidget);
      await Scrollable.ensureVisible(
        tester.element(find.text('Lưu Nhật ký')),
        alignment: 0.8,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lưu Nhật ký'));
      await tester.pumpAndSettle();

      expect(confirmPath, equals('/api/ai/actions/act-log-1/confirm'));
      expect((confirmBody?['items'] as List).first['servingMultiplier'], equals(1.5));
      expect((confirmBody?['items'] as List).first['calories'], equals(630.0));
      expect(find.text('ĐÃ LƯU'), findsOneWidget);
      expect(find.text('Xem ngay'), findsOneWidget);
    });

    testWidgets('LearningHubScreen check-in & quiz update EXP on 393x852', (tester) async {
      _setPhoneViewport(tester);
      final state = AppState();
      addTearDown(state.dispose);

      await tester.pumpWidget(_wrapPhone(LearningHubScreen(state: state)));
      await tester.pumpAndSettle();

      expect(find.text('Học nấu ăn & Tiến trình'), findsOneWidget);
      expect(find.byKey(const Key('learning_member_hero_card')), findsOneWidget);
      expect(find.text('THÀNH VIÊN'), findsOneWidget);
      expect(find.text('0 EXP • Chuỗi 0 ngày'), findsOneWidget);
      expect(find.text('Món đã nấu:'), findsOneWidget);
      expect(find.text('Điểm Quiz cao nhất:'), findsOneWidget);
      expect(find.text('Chủ đề đã mở:'), findsOneWidget);
      expect(find.text('Làm Quiz bếp'), findsOneWidget);
      expect(find.text('Cơ bản & An toàn nhà bếp'), findsOneWidget);

      await tester.tap(find.text('Điểm danh (+40 EXP)'));
      await tester.pumpAndSettle();
      expect(state.userExp, equals(40));
      expect(state.streakDays, equals(1));
      expect(find.text('40 EXP • Chuỗi 1 ngày'), findsOneWidget);
      expect(find.text('Đã điểm danh hôm nay'), findsOneWidget);
      expect(find.text('Còn 40 EXP để lên cấp tiếp theo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('LearningHubScreen independent description/topic expand, show-more topics, completion persistence & responsive viewports', (tester) async {
      _setPhoneViewport(tester);
      final state = AppState()
        ..userExp = 40
        ..streakDays = 1
        ..isVip = true
        ..completedRecipesCount = 2
        ..quizBestScore = 85;
      state.unlockedThemeKeys.addAll(['harvestSeason', 'countryItaly', 'bpBlackpink']);
      state.learningOverview = {
        'progression': {
          'exp': 40,
          'level': 1,
          'streakDays': 1,
          'checkedInToday': true,
          'quizBestScore': 85,
          'completedRecipesCount': 2,
          'unlockedThemeKeys': ['harvestSeason', 'countryItaly', 'bpBlackpink'],
          'vip': true,
        },
        'topics': [
          {
            'id': 't-1',
            'code': 'co_ban',
            'title': 'Nền tảng sơ chế & Dao bếp',
            'description':
                'Làm chủ kỹ năng dùng dao an toàn, phân loại thớt sống chín, rửa và bảo quản rau củ giữ vitamin, kiểm soát lửa vừa và pha gia vị cơ bản chuẩn vị Việt Nam.',
            'accessType': 'free',
            'unlocked': true,
            'unlockReason': 'Chủ đề miễn phí.',
            'currentProgress': 1,
            'targetProgress': 1,
            'lessons': [
              {
                'id': 'l-1',
                'title': 'Kỹ thuật cầm dao an toàn',
                'summary':
                    'Tư thế tay vuốt mèo giữ đầu ngón tay an toàn tuyệt đối và phân biệt kiểu thái lát mỏng, thái sợi hay băm nhuyễn đều đẹp.',
                'rewardExp': 30,
                'durationMinutes': 8,
                'completed': true,
              },
              {
                'id': 'l-2',
                'title': 'Kiểm soát nhiệt bếp',
                'summary': 'Phân biệt lửa lớn, lửa vừa và lửa liu riu khi nêm gia vị.',
                'rewardExp': 35,
                'durationMinutes': 10,
                'completed': false,
              },
            ],
          },
          {
            'id': 't-2',
            'code': 'gia_dinh',
            'title': 'Món ăn gia đình hằng ngày',
            'description':
                'Cân đối bữa cơm Việt 3 món gồm canh thanh mát, món mặn đậm đà và món xào giòn ngon.',
            'accessType': 'condition',
            'unlocked': false,
            'unlockReason': 'Cần hoàn thành 2 công thức (hiện tại: 0/2).',
            'currentProgress': 0,
            'targetProgress': 2,
            'lessons': [
              {
                'id': 'l-3',
                'title': 'Canh rau củ thanh ngọt',
                'summary': 'Giữ màu xanh rau và nêm nước mắm ở cuối bước nấu.',
                'rewardExp': 40,
                'completed': false,
              },
            ],
          },
          {
            'id': 't-3',
            'code': 'lam_banh_vip',
            'title': 'Làm bánh chuyên sâu VIP',
            'description': 'Kỹ thuật đánh bông trứng và kiểm soát nhiệt lò chuẩn.',
            'accessType': 'vip',
            'unlocked': true,
            'unlockReason': 'Đã mở bằng quyền VIP.',
            'currentProgress': 1,
            'targetProgress': 1,
            'lessons': [],
          },
        ],
      };
      addTearDown(state.dispose);

      await tester.pumpWidget(_wrapPhone(LearningHubScreen(state: state)));
      await tester.pumpAndSettle();

      // VIP badge & Backend 100 EXP threshold (100 - 40 = 60)
      expect(find.text('VIP'), findsWidgets);
      expect(find.text('Còn 60 EXP để lên cấp tiếp theo'), findsOneWidget);
      expect(find.text('85/100'), findsOneWidget);

      // Chỉ hiện 2 chủ đề đầu tiên lúc mới mở + nút Xem thêm chủ đề (1)
      expect(find.text('Nền tảng sơ chế & Dao bếp'), findsOneWidget);
      expect(find.text('Món ăn gia đình hằng ngày'), findsOneWidget);
      expect(find.text('Làm bánh chuyên sâu VIP'), findsNothing);
      expect(find.byKey(const Key('learning_show_more_topics')), findsOneWidget);

      // Mở rộng mô tả dài của chủ đề 1 -> chỉ chủ đề 1 chuyển sang Thu gọn, mô tả bài học 1 vẫn rút gọn
      expect(find.byKey(const Key('desc_toggle_topic_co_ban')), findsOneWidget);
      await tester.tap(find.byKey(const Key('desc_toggle_topic_co_ban')));
      await tester.pumpAndSettle();
      expect(find.text('Thu gọn'), findsWidgets);

      // Chủ đề 1 đang mở bài học (Kỹ thuật cầm dao an toàn - Hoàn thành), chủ đề 2 đang đóng bài học
      expect(find.text('Kỹ thuật cầm dao an toàn'), findsOneWidget);
      expect(find.text('Canh rau củ thanh ngọt'), findsNothing);

      // Mở riêng chủ đề 2 -> không làm đóng chủ đề 1
      await tester.ensureVisible(find.byKey(const Key('topic_toggle_gia_dinh')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('topic_toggle_gia_dinh')));
      await tester.pumpAndSettle();
      expect(find.text('Canh rau củ thanh ngọt'), findsOneWidget);
      expect(find.text('Kỹ thuật cầm dao an toàn'), findsOneWidget);
      expect(find.text('0/2'), findsOneWidget);

      // Thu gọn rồi mở lại chủ đề 1 -> bài học đã hoàn thành không bị mất trạng thái
      await tester.ensureVisible(find.byKey(const Key('topic_toggle_co_ban')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('topic_toggle_co_ban')));
      await tester.pumpAndSettle();
      expect(find.text('Kỹ thuật cầm dao an toàn'), findsNothing);
      await tester.tap(find.byKey(const Key('topic_toggle_co_ban')));
      await tester.pumpAndSettle();
      expect(find.text('Kỹ thuật cầm dao an toàn'), findsOneWidget);

      // Bấm Xem thêm chủ đề -> hiện chủ đề thứ 3 + Thu gọn danh sách chủ đề
      await tester.ensureVisible(find.byKey(const Key('learning_show_more_topics')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('learning_show_more_topics')));
      await tester.pumpAndSettle();
      expect(find.text('Làm bánh chuyên sâu VIP'), findsOneWidget);
      expect(find.text('Thu gọn danh sách chủ đề'), findsOneWidget);

      // Kiểm tra responsive trên màn hình hẹp 285x720 + Desktop 1280x800 + Dark Mode không tràn layout
      tester.view.physicalSize = const Size(285, 720);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpWidget(
        SmartCookMotionScope(
          data: const SmartCookMotionData(userEnabled: false, systemDisableAnimations: true),
          child: MaterialApp(
            theme: AppTheme.dark,
            home: LearningHubScreen(state: state),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('learning_member_hero_card')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('StepCookingScreen uses recipe.stepDurations and opens inline AI helper sheet', (tester) async {
      _setPhoneViewport(tester);
      final state = AppState();
      addTearDown(state.dispose);
      final r = Recipe(
        id: 'step-r1',
        name: 'Gà luộc lá chanh',
        category: 'Món trưa',
        minutes: 25,
        difficulty: 'Dễ',
        cost: 120000,
        servings: 2,
        description: '',
        ingredients: [RecipeIngredient('Thịt gà', 500, 'g')],
        steps: const ['Rửa gà với muối', 'Luộc chín vừa lửa'],
        stepDurations: const [7, 15],
      );

      await tester.pumpWidget(_wrapPhone(StepCookingScreen(recipe: r, state: state)));
      await tester.pump();

      expect(find.text('07:00'), findsOneWidget);
      await tester.tap(find.byTooltip('Trợ lý AI nấu cùng'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Trợ lý AI Cooking Mode'), findsOneWidget);
      await tester.tap(find.text('Cách kiểm tra thịt chín an toàn?'));
      await tester.pumpAndSettle();
      expect(find.textContaining('74°C'), findsOneWidget);
    });

    testWidgets('FoodDiaryScreen supports weekly stats toggle and custom goal dialog', (tester) async {
      _setPhoneViewport(tester);
      final state = AppState();
      addTearDown(state.dispose);
      final nutApi = NutritionApi(state.api);

      await tester.pumpWidget(_wrapPhone(FoodDiaryScreen(state: state, nutritionApi: nutApi)));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Thống kê 7 ngày'));
      await tester.pumpAndSettle();
      expect(find.text('Thống kê 7 ngày gần nhất'), findsOneWidget);

      await tester.tap(find.byTooltip('Chỉnh mục tiêu calo ngày'));
      await tester.pumpAndSettle();
      expect(find.text('Mục tiêu dinh dưỡng ngày'), findsOneWidget);
    });

    testWidgets('AiScreen opens + panel (Hình ảnh & Micro) and renders DishImagesCard without fake photos', (tester) async {
      _setPhoneViewport(tester);
      final client = MockClient((req) async {
        if (req.url.path == '/api/ai/chat') {
          return http.Response(
            jsonEncode({
              'sessionId': 'sess-img-1',
              'intent': 'SHOW_DISH_IMAGES',
              'reply': 'Dưới đây là hình ảnh các món vừa đề xuất.',
              'richReply': '🖼️ Dưới đây là **hình ảnh thực tế của 2 món ăn**:',
              'provider': 'smartcook_images',
              'cardType': 'DishImagesCard',
              'cards': [
                {
                  'recipeId': 'rec-unv-1',
                  'dishName': 'Trứng hấp rau củ',
                  'mealLabel': 'Bữa sáng',
                  'minutes': 12,
                  'estimatedCalories': 280,
                  'imageUrl': null,
                  'verificationStatus': 'UNVERIFIED',
                  'imageMessage': 'Chưa có hình ảnh xác thực cho món ăn này',
                },
                {
                  'recipeId': 'rec-ver-2',
                  'dishName': 'Cơm gà xé phay',
                  'mealLabel': 'Bữa trưa',
                  'minutes': 25,
                  'estimatedCalories': 460,
                  'imageUrl': '/api/recipes/images/com-ga.jpg',
                  'verificationStatus': 'VERIFIED',
                },
              ],
              'suggestions': ['Hướng dẫn làm món thứ hai'],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response(jsonEncode({'conversations': []}), 200);
      });

      final api = ApiService(baseUrl: 'http://localhost:8081', client: client)..accessToken = 'jwt';
      final state = AppState(apiService: api)..isLoggedIn = true;
      addTearDown(state.dispose);

      await tester.pumpWidget(_wrapPhone(AiScreen(state: state)));
      await tester.pump();

      expect(find.byKey(const Key('ai_plus_button')), findsOneWidget);
      expect(find.byKey(const Key('ai_plus_panel')), findsNothing);

      await tester.tap(find.byKey(const Key('ai_plus_button')));
      await tester.pump();
      expect(find.byKey(const Key('ai_plus_panel')), findsOneWidget);
      expect(find.text('Hình ảnh'), findsOneWidget);
      expect(find.text('Micro'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Có hình mấy món đó không?');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));

      final chatScroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
      chatScroll.position.jumpTo(chatScroll.position.maxScrollExtent);
      await tester.pump();

      expect(find.text('Bữa sáng'), findsWidgets);
      expect(find.text('Bữa trưa'), findsWidgets);
      expect(find.text('Chưa có hình ảnh xác thực cho món ăn này'), findsOneWidget);
      expect(find.text('Xem công thức'), findsWidgets);
      expect(find.text('Hướng dẫn nấu'), findsWidgets);
    });

    testWidgets('AiScreen auto-restores conversation messages, image attachments and ActionPreview on reopen', (tester) async {
      _setPhoneViewport(tester);
      final client = MockClient((req) async {
        if (req.url.path == '/api/ai/conversations') {
          return http.Response(
            jsonEncode({
              'conversations': [
                {'id': 'conv-99', 'conversationId': 'conv-99', 'title': 'Thực đơn thể thao', 'messageCount': 2},
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (req.url.path == '/api/ai/conversations/conv-99/messages') {
          return http.Response(
            jsonEncode({
              'messages': [
                {
                  'id': 'm-1',
                  'role': 'user',
                  'content': 'Đây là bữa sáng mình vừa chụp',
                  'imageAttachments': [
                    {'url': '/api/ai/media/test-meal.jpg', 'alt': 'Ảnh người dùng gửi'},
                  ],
                },
                {
                  'id': 'm-2',
                  'role': 'assistant',
                  'content': 'Đã phân tích thực đơn cân bằng.',
                  'richContent': '🥗 **Thực đơn cân bằng dinh dưỡng** đã sẵn sàng.',
                  'metadata': {
                    'cardType': 'MealPlanPreview',
                    'cards': [
                      {
                        'title': 'Thực đơn năng động',
                        'slots': [
                          {
                            'dayOrder': 0,
                            'dayLabel': 'Thứ 2',
                            'mealType': 'sang',
                            'mealLabel': 'Bữa sáng',
                            'recipeId': 'r-s1',
                            'dishName': 'Yến mạch sữa chua',
                            'minutes': 10,
                            'estimatedCalories': 310,
                            'verificationStatus': 'UNVERIFIED',
                            'imageUrl': null,
                          },
                        ],
                      },
                    ],
                  },
                  'actionPreview': {
                    'id': 'act-restored-1',
                    'actionType': 'SAVE_MEAL_PLAN',
                    'title': 'Lưu Thực đơn năng động',
                    'summary': '1 ngày × 3 bữa',
                    'status': 'PENDING_CONFIRMATION',
                    'payload': {
                      'slots': [
                        {'dayLabel': 'Thứ 2', 'mealLabel': 'Bữa sáng', 'dishName': 'Yến mạch sữa chua', 'estimatedCalories': 310},
                      ],
                    },
                  },
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response(jsonEncode({}), 200);
      });

      final api = ApiService(baseUrl: 'http://localhost:8081', client: client)..accessToken = 'jwt';
      final state = AppState(apiService: api)..isLoggedIn = true;
      addTearDown(state.dispose);

      await tester.pumpWidget(_wrapPhone(AiScreen(state: state)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      final chatScroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
      chatScroll.position.jumpTo(0);
      await tester.pump();
      expect(find.text('Đây là bữa sáng mình vừa chụp'), findsOneWidget);

      chatScroll.position.jumpTo(chatScroll.position.maxScrollExtent);
      await tester.pump();
      expect(find.text('Yến mạch sữa chua'), findsWidgets);
      expect(find.text('CHỜ XÁC NHẬN'), findsOneWidget);
    });

    testWidgets('AiScreen Micro STT populates editable input text without auto-sending', (tester) async {
      _setPhoneViewport(tester);
      setDebugVoiceServiceOverride(_FakeVoiceService('Cho xem hình Phở bò'));
      addTearDown(() => setDebugVoiceServiceOverride(null));

      final state = AppState();
      addTearDown(state.dispose);

      await tester.pumpWidget(_wrapPhone(AiScreen(state: state)));
      await tester.pump();

      await tester.tap(find.byKey(const Key('ai_plus_button')));
      await tester.pump();
      await tester.tap(find.text('Micro'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final tf = tester.widget<TextField>(find.byType(TextField));
      expect(tf.controller?.text, equals('Cho xem hình Phở bò'));
      // Không tự gửi ngay khi vừa thu xong -> người dùng có thể sửa text
      expect(find.text('Cho xem hình Phở bò'), findsOneWidget); // Chỉ nằm trong TextField, chưa vào bubble
    });
  });
}

class _FakeVoiceService implements VoiceService {
  _FakeVoiceService(this.spokenText);
  final String spokenText;

  @override
  bool get isSttSupported => true;

  @override
  bool get isTtsSupported => false;

  @override
  bool get isHandsFreeSupported => false;

  @override
  bool get isHandsFreeActive => false;

  @override
  Stream<VoiceHandsFreeEvent> get handsFreeStream =>
      const Stream<VoiceHandsFreeEvent>.empty();

  @override
  Future<bool> startHandsFree() async => false;

  @override
  Future<void> stopHandsFree() async {}

  @override
  Future<void> refreshCapabilities() async {}

  @override
  Future<Map<String, dynamic>> getDiagnostics() async => {
        'stt': true,
        'tts': false,
        'micGranted': true,
        'viTtsReady': false,
        'guide': 'Test mock sẵn sàng',
      };

  @override
  Future<String?> listenVietnamese({
    String prompt = '',
    Duration timeout = const Duration(seconds: 8),
  }) async =>
      spokenText;

  @override
  Future<VoiceListenOutcome> listenVietnameseWithFeedback({
    String prompt = '',
    Duration timeout = const Duration(seconds: 8),
  }) async =>
      VoiceListenOutcome(text: spokenText);

  @override
  Future<bool> speak(String text) async => false;

  @override
  Future<void> stopSpeaking() async {}
}
