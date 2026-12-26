import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartcook/core/app_theme.dart';
import 'package:smartcook/models/app_models.dart';
import 'package:smartcook/screens/recipe_screen.dart';
import 'package:smartcook/services/api_service.dart';
import 'package:smartcook/state/app_state.dart';
import 'package:smartcook/widgets/common.dart';

Map<String, dynamic> _sampleTaiYenDraftJson({String suffix = ''}) => {
      'id': 'ai-draft-tai-yen$suffix',
      'name': 'Bánh tai yến truyền thống$suffix',
      'category': 'Bữa sáng',
      'minutes': 35,
      'prepMinutes': 15,
      'cookMinutes': 20,
      'difficulty': 'Dễ',
      'cost': 45000,
      'servings': 4,
      'description': 'Bánh tai yến miền Tây giòn rìa, mềm dẻo chính giữa.',
      'saved': false,
      'rating': 0.0,
      'reviewCount': 0,
      'dietaryTags': const [],
      'suitableFor': const ['adult', 'children'],
      'imageUrl': null,
      'thumbnailUrl': null,
      'verificationStatus': 'PENDING',
      'isAiGeneratedImage': false,
      'recipeSource': 'AI_GENERATED',
      'contentVerificationStatus': 'AI_UNVERIFIED',
      'isAiDraft': true,
      'isOwner': true,
      'privacyKey': 'private',
      'privacy': 'Bản nháp AI (Chưa lưu)',
      'tools': const ['Chảo sâu lòng', 'Tô trộn bột'],
      'tips': const ['Ủ bột 30 phút để rìa bánh xòe giòn đẹp.'],
      'safetyNotes': 'Cẩn thận dầu nóng khi đổ bột vào chảo.',
      'regionVariantsNote': 'Biến thể miền Tây pha thêm nước cốt dừa.',
      'validationSummary': 'Đã qua kiểm tra định lượng & tính nhất quán SmartCook.',
      'nutritionEstimate': {
        'calories': 260,
        'protein': 3.2,
        'carbs': 44.0,
        'fat': 8.1,
        'isEstimate': true,
        'note': 'Ước lượng tham khảo từ AI',
      },
      'ingredients': const [
        {'name': 'Bột gạo tẻ', 'amount': 200, 'unit': 'g', 'role': 'nguyên liệu chính'},
        {'name': 'Bột năng', 'amount': 50, 'unit': 'g', 'role': 'tạo độ dẻo'},
        {'name': 'Đường cát trắng', 'amount': 120, 'unit': 'g', 'role': 'tạo ngọt'},
        {'name': 'Nước ấm', 'amount': 180, 'unit': 'ml', 'role': 'hòa bột'},
        {'name': 'Dầu ăn', 'amount': 350, 'unit': 'ml', 'role': 'chiên ngập dầu'},
      ],
      'steps': const [
        'Hòa tan 200g bột gạo tẻ, 50g bột năng, 120g đường cát trắng với 180ml nước ấm rồi ủ 30 phút.',
        'Đun nóng 350ml dầu ăn trong chảo sâu lòng rồi chiên vàng giòn rìa từng chiếc bánh.',
      ],
      'detailedSteps': const [
        {
          'action': 'Pha & ủ bột',
          'instruction': 'Hòa tan bột gạo tẻ, bột năng và đường với 180ml nước ấm.',
          'ingredientsUsed': ['Bột gạo tẻ', 'Bột năng', 'Đường cát trắng', 'Nước ấm'],
          'minutes': 15,
          'doneCue': 'Bột sánh mịn không vón cục',
        },
        {
          'action': 'Chiên vàng giòn',
          'instruction': 'Đổ bột vào chảo dầu ăn nóng chiên lửa vừa.',
          'ingredientsUsed': ['Dầu ăn'],
          'minutes': 20,
          'doneCue': 'Rìa xòe vàng giòn, giữa nổi chóp',
        },
      ],
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Recipe Discovery, AI Draft Pipeline & Post-Cooking Review', () {
    testWidgets('1-3. Library Search-First distinguishes exact vs missing/similar without auto AI trigger',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      int aiCalls = 0;
      final mockClient = MockClient((req) async {
        if (req.url.path == '/api/recipes/ai-search') {
          aiCalls++;
        }
        return http.Response('{}', 200);
      });
      final api = ApiService(baseUrl: 'http://localhost:8081', client: mockClient);
      api.accessToken = 'tok';
      final state = AppState(apiService: api);
      addTearDown(state.dispose);

      // 1. Library check: "bánh mì" is exact, "bánh tai yến" must NEVER confuse Bánh mì as exact!
      final discExact = state.discoverLocalLibrary('Bánh mì thịt nướng');
      expect(discExact.hasExactMatch, isTrue);
      expect(discExact.matchType, 'EXACT');

      final discMissing = state.discoverLocalLibrary('bánh tai yến');
      expect(discMissing.hasExactMatch, isFalse);
      expect(discMissing.matchType, 'SIMILAR'); // Chỉ giống chữ "bánh", KHÔNG phải Bánh tai yến!

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: RecipeScreen(state: state),
        ),
      );
      await tester.pump();

      // Nhập "bánh tai yến" -> hiện thông báo chưa có trong kho xác thực + nút "Tạo công thức bằng AI"
      await tester.enterText(find.byType(TextField).first, 'bánh tai yến');
      await tester.pump();

      expect(find.textContaining('chưa có trong kho xác thực'), findsOneWidget);
      expect(find.text('Tạo công thức bằng AI'), findsOneWidget);
      // Chưa bấm nút => tuyệt đối KHÔNG gọi AI!
      expect(aiCalls, equals(0));
      expect(tester.takeException(), isNull);
    });

    testWidgets('4-6. Duplicate tap guard, stage loading & valid AI draft kept separate from shared library',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      int aiCallCount = 0;
      final completer = Completer<http.Response>();

      final mockClient = MockClient((req) async {
        if (req.url.path == '/api/recipes/ai-search') {
          aiCallCount++;
          return completer.future;
        }
        return http.Response('{}', 200);
      });
      final api = ApiService(baseUrl: 'http://localhost:8081', client: mockClient);
      api.accessToken = 'tok';
      final state = AppState(apiService: api)..motionEnabled = false;
      addTearDown(state.dispose);
      final initialLibraryCount = state.recipes.length;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: RecipeScreen(state: state),
        ),
      );
      await tester.enterText(find.byType(TextField).first, 'bánh tai yến');
      await tester.pump();

      // Tap nút Tạo công thức bằng AI 2 lần liên tiếp khi đang chạy
      await tester.tap(find.text('Tạo công thức bằng AI'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(state.aiRecipeStage.isLoading, isTrue);
      expect(find.textContaining('Đang gửi yêu cầu'), findsWidgets);

      // Bấm lần 2 khi nút đang khóa -> vẫn chỉ có đúng 1 request
      await tester.tap(find.byWidgetPredicate((w) => w is SmartCookButton), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 600));
      expect(aiCallCount, equals(1));
      expect(state.aiRecipeStage, AiRecipeStage.analyzingDish);

      // Hoàn tất HTTP
      completer.complete(
        http.Response(
          jsonEncode({
            'status': 'SUCCESS',
            'errorCode': 'NONE',
            'savedToPublic': false,
            'addedCount': 0,
            'generatedCount': 1,
            'drafts': [_sampleTaiYenDraftJson()],
            'message': 'Đã tạo 1 bản nháp công thức cho "bánh tai yến".',
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Kiểm tra kết quả: có bản nháp AI với nhãn rõ, KHÔNG tự thêm vào thư viện chung!
      expect(state.aiRecipeStage, AiRecipeStage.ready);
      expect(state.aiDraftRecipes.length, equals(1));
      expect(state.recipes.length, equals(initialLibraryCount));
      expect(find.textContaining('Bản nháp AI đề xuất – Cần kiểm tra'), findsWidgets);
      expect(find.text('Bánh tai yến truyền thống'), findsWidgets);
      expect(find.text('Lưu cá nhân'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('7-9. Handles invalid JSON, timeout, quota 429, API key error cleanly & preserves query for retry',
        () async {
      // 7. Invalid JSON
      final badJsonClient = MockClient((req) async => http.Response('<html>Invalid Gateway</html>', 200));
      final badApi = ApiService(baseUrl: 'http://localhost:8081', client: badJsonClient);
      final s1 = AppState(apiService: badApi);
      addTearDown(s1.dispose);
      await s1.generateAiRecipeDrafts(query: 'bánh tai yến');
      expect(s1.aiRecipeStage, AiRecipeStage.parseError);
      expect(s1.aiRecipeLastQuery, 'bánh tai yến');

      // 8. Timeout then Retry Success
      int attempts = 0;
      final retryClient = MockClient((req) async {
        attempts++;
        if (attempts == 1) {
          throw TimeoutException('timed out');
        }
        return http.Response(
          jsonEncode({
            'status': 'SUCCESS',
            'drafts': [_sampleTaiYenDraftJson()],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      final s2 = AppState(apiService: ApiService(baseUrl: 'http://localhost:8081', client: retryClient));
      addTearDown(s2.dispose);
      await s2.generateAiRecipeDrafts(query: 'bánh tai yến');
      expect(s2.aiRecipeStage, AiRecipeStage.timeoutError);
      expect(s2.aiRecipeRetryable, isTrue);
      expect(s2.aiRecipeLastQuery, 'bánh tai yến');

      await s2.generateAiRecipeDrafts(query: s2.aiRecipeLastQuery);
      expect(s2.aiRecipeStage, AiRecipeStage.ready);
      expect(s2.aiDraftRecipes.length, equals(1));

      // 9. Quota 429 & API Key Missing 503
      final quotaState = AppState(
        apiService: ApiService(
          baseUrl: 'http://localhost:8081',
          client: MockClient((_) async => http.Response(
                jsonEncode({'errorCode': 'QUOTA_EXCEEDED', 'message': 'Hết quota 429'}),
                429,
                headers: {'content-type': 'application/json; charset=utf-8'},
              )),
        ),
      );
      addTearDown(quotaState.dispose);
      await quotaState.generateAiRecipeDrafts(query: 'bánh khọt');
      expect(quotaState.aiRecipeStage, AiRecipeStage.quotaError);

      final keyState = AppState(
        apiService: ApiService(
          baseUrl: 'http://localhost:8081',
          client: MockClient((_) async => http.Response(
                jsonEncode({'errorCode': 'API_KEY_MISSING', 'message': 'Chưa cấu hình AI Key', 'retryable': false}),
                503,
                headers: {'content-type': 'application/json; charset=utf-8'},
              )),
        ),
      );
      addTearDown(keyState.dispose);
      await keyState.generateAiRecipeDrafts(query: 'bánh khọt');
      expect(keyState.aiRecipeStage, AiRecipeStage.apiKeyError);
      expect(keyState.aiRecipeRetryable, isFalse);
    });

    testWidgets('10. Unverified/missing recipe images show clear "Chưa có ảnh" label even in compact card',
        (tester) async {
      final unverified = Recipe.fromJson(_sampleTaiYenDraftJson());
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Column(
              children: [
                SmartCookRecipeCard(
                  recipe: unverified,
                  onTap: () {},
                ),
                SmartCookFoodImage(
                  imagePath: unverified.imageUrl,
                  title: unverified.name,
                  verificationStatus: unverified.verificationStatus,
                  width: 220,
                  height: 140,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chưa có ảnh'), findsOneWidget);
      expect(find.text('Chưa có hình ảnh xác thực'), findsOneWidget);
      expect(find.text('AI đề xuất – Cần kiểm tra'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('11-15. View AI draft, adjust via AI, edit manually, save to personal private, report & post-cook review',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 920));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      Map<String, dynamic>? savedReviewBody;
      Map<String, dynamic>? savedPersonalPayload;
      Map<String, dynamic>? reportedPayload;

      final mockClient = MockClient((req) async {
        final path = req.url.path;
        if (path == '/api/recipes/ai-adjust') {
          final altered = _sampleTaiYenDraftJson(suffix: ' (Ít ngọt)');
          altered['ingredients'] = const [
            {'name': 'Bột gạo tẻ', 'amount': 200, 'unit': 'g', 'role': 'nguyên liệu chính'},
            {'name': 'Đường cát trắng', 'amount': 80, 'unit': 'g', 'role': 'tạo ngọt'},
            {'name': 'Nước ấm', 'amount': 180, 'unit': 'ml', 'role': 'hòa bột'},
            {'name': 'Dầu ăn', 'amount': 350, 'unit': 'ml', 'role': 'chiên ngập dầu'},
          ];
          return http.Response(
            jsonEncode({'status': 'SUCCESS', 'draft': altered}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (path == '/api/recipes/ai-save') {
          savedPersonalPayload = jsonDecode(req.body) as Map<String, dynamic>;
          final saved = Map<String, dynamic>.from(savedPersonalPayload!);
          saved['id'] = 'saved-personal-uuid-1';
          saved['isAiDraft'] = false;
          saved['privacyKey'] = 'private';
          saved['privacy'] = 'Chỉ mình tôi';
          saved['recipeSource'] = 'AI_PERSONAL';
          saved['contentVerificationStatus'] = 'AI_UNVERIFIED';
          saved['isOwner'] = true;
          return http.Response(
            jsonEncode({'status': 'CREATED', 'recipe': saved, 'message': 'Đã lưu cá nhân'}),
            201,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (path == '/api/recipes/report') {
          reportedPayload = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({'reported': true, 'message': 'Đã ghi nhận báo cáo'}),
            201,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (path == '/api/recipes/saved-personal-uuid-1/reviews' && req.method == 'POST') {
          savedReviewBody = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'rating': 5.0,
              'reviewCount': 1,
              'cookedTestedCount': 1,
              'accuracyRating': 4.0,
              'message': 'Đã lưu đánh giá nấu thử!',
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (path.endsWith('/reviews') && req.method == 'GET') {
          return http.Response(
            jsonEncode({
              'reviews': savedReviewBody == null
                  ? []
                  : [
                      {
                        'id': 'rv-1',
                        'recipeId': 'saved-personal-uuid-1',
                        'authorName': 'Minh Anh',
                        'rating': savedReviewBody!['rating'],
                        'comment': savedReviewBody!['comment'],
                        'cookedTested': savedReviewBody!['cookedTested'],
                        'accuracyRating': savedReviewBody!['accuracyRating'],
                        'feasibilityNote': savedReviewBody!['feasibilityNote'],
                        'isOwner': true,
                      }
                    ],
              'rating': 5.0,
              'reviewCount': savedReviewBody == null ? 0 : 1,
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response(jsonEncode({'collections': [], 'nutrients': {}}), 200);
      });

      final api = ApiService(baseUrl: 'http://localhost:8081', client: mockClient);
      api.accessToken = 'tok';
      final state = AppState(apiService: api)..motionEnabled = false;
      addTearDown(state.dispose);

      final draft = Recipe.fromJson(_sampleTaiYenDraftJson());
      state.aiDraftRecipes = [draft];

      // 11. AI Adjust
      final adjusted = await state.adjustAiRecipeDraft(draft, 'Bớt ngọt 30%');
      expect(adjusted.name, contains('Ít ngọt'));
      expect(state.aiDraftRecipes.first.ingredients.firstWhere((i) => i.name.contains('Đường')).amount, 80);

      // 12. Manual Edit
      final manuallyEdited = Recipe(
        id: adjusted.id,
        name: 'Bánh tai yến nhà làm đã sửa',
        category: adjusted.category,
        minutes: adjusted.minutes,
        prepMinutes: adjusted.prepMinutes,
        cookMinutes: adjusted.cookMinutes,
        difficulty: adjusted.difficulty,
        cost: adjusted.cost,
        servings: 5,
        description: adjusted.description,
        ingredients: adjusted.ingredients,
        steps: adjusted.steps,
        recipeSource: adjusted.recipeSource,
        contentVerificationStatus: adjusted.contentVerificationStatus,
        isAiDraft: true,
        tools: adjusted.tools,
        tips: adjusted.tips,
        safetyNotes: adjusted.safetyNotes,
        regionVariantsNote: adjusted.regionVariantsNote,
        detailedSteps: adjusted.detailedSteps,
        nutritionEstimate: adjusted.nutritionEstimate,
      );
      state.updateLocalAiDraft(manuallyEdited);
      expect(state.aiDraftRecipes.first.servings, equals(5));

      // 14. Report inaccurate draft
      final reportMsg = await state.reportRecipeIssue(
        recipe: manuallyEdited,
        reason: 'Thiếu nguyên liệu thiết yếu',
        details: 'Kiểm tra thử báo cáo',
      );
      expect(reportMsg, contains('báo cáo'));
      expect(reportedPayload?['reason'], 'Thiếu nguyên liệu thiết yếu');

      // 13. Save personal library ONLY (private)
      final savedPersonal = await state.saveAiDraftToPersonalLibrary(manuallyEdited);
      expect(savedPersonal.id, 'saved-personal-uuid-1');
      expect(savedPersonal.isPrivate, isTrue);
      expect(savedPersonal.recipeSource, 'AI_PERSONAL');
      expect(state.aiDraftRecipes, isEmpty);
      expect(state.recipes.any((r) => r.id == 'saved-personal-uuid-1'), isTrue);

      // 15. Open RecipeDetailScreen for saved personal AI recipe & submit post-cooking AI review
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: RecipeDetailScreen(state: state, recipe: savedPersonal),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Bánh tai yến nhà làm đã sửa'), findsOneWidget);
      expect(find.text('AI đề xuất – Cần kiểm tra'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Dụng cụ cần chuẩn bị'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Dụng cụ cần chuẩn bị'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.textContaining('Bột sánh mịn không vón cục'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Dấu hiệu đạt:'), findsWidgets);

      await tester.scrollUntilVisible(
        find.textContaining('Ước lượng AI (1 phần)'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Ước lượng AI (1 phần)'), findsOneWidget);

      // Scroll down to Post-Cooking AI Review form
      final checkBox = find.text('Tôi đã nấu thử món này theo công thức (+EXP)');
      await tester.scrollUntilVisible(checkBox, 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(checkBox);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      expect(find.text('Độ chuẩn công thức & định lượng:'), findsOneWidget);
      expect(find.text('Chuẩn vị'), findsOneWidget);

      // Tap accuracy star 4 & enter review comment
      final acc4 = find.byTooltip('Độ chuẩn 4/5');
      await tester.scrollUntilVisible(acc4, 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(acc4);
      await tester.pump();

      final commentBox = find.byWidgetPredicate(
        (w) => w is TextField && (w.decoration?.hintText ?? '').contains('Chia sẻ cảm nhận'),
      );
      await tester.scrollUntilVisible(commentBox, 200, scrollable: find.byType(Scrollable).first);
      await tester.enterText(commentBox, 'Làm theo ra rìa bánh giòn ngon');

      final submitBtn = find.text('Gửi đánh giá');
      await tester.scrollUntilVisible(submitBtn, 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(submitBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(savedReviewBody?['cookedTested'], isTrue);
      expect(savedReviewBody?['accuracyRating'], equals(4));
      expect(savedReviewBody?['feasibilityNote'], equals('CHUAN_VI'));
      expect(savedReviewBody?['comment'], equals('Làm theo ra rìa bánh giòn ngon'));
      expect(find.text('Đã nấu thử'), findsOneWidget);
      expect(find.text('Độ chuẩn: 4/5'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
