import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartcook/core/app_theme.dart';
import 'package:smartcook/models/app_models.dart';
import 'package:smartcook/state/app_state.dart';
import 'package:smartcook/widgets/recipe_visual_card.dart';
import 'package:smartcook/widgets/smartcook_food_image.dart';

void main() {
  test('SmartCookAssetResolver keeps real URLs and avoids wrong dish fallbacks', () {
    expect(
      SmartCookAssetResolver.recipeImage('1', 'Món bất kỳ', '/api/recipes/images/dish-abc-12345678.jpg'),
      '/api/recipes/images/dish-abc-12345678.jpg',
    );
    expect(
      SmartCookAssetResolver.recipeImage('8', 'Bánh mì thịt nướng rau củ', null),
      'assets/images/recipes/banh_mi.jpg',
    );
    expect(
      SmartCookAssetResolver.recipeImage('2', 'Chè chuối bột báng', 'assets/images/food_hero.png'),
      'svg-dish:dessert',
    );
    expect(
      SmartCookAssetResolver.recipeImage('3', 'Canh trứng cà chua', null),
      'svg-dish:soup',
    );
    expect(
      SmartCookAssetResolver.recipeImage('4', 'Cháo cá basa rau củ', ''),
      'svg-dish:porridge',
    );
    expect(
      SmartCookAssetResolver.recipeImage('5', 'Cá lóc hấp gừng hành', null),
      'svg-dish:plate',
    );
    expect(
      SmartCookAssetResolver.recipeImage('6', 'Sinh tố chuối bơ đậu phộng', null),
      'svg-dish:drink',
    );
    expect(
      SmartCookAssetResolver.recipeImage('7', 'Món đặc biệt hoàn toàn mới', null),
      'svg-dish:general',
    );

    expect(SmartCookAssetResolver.isPlaceholderPostImage('svg-dish:soup'), isTrue);
    expect(SmartCookAssetResolver.isPlaceholderPostImage('svg-ingredient:apple'), isTrue);
    expect(
      SmartCookAssetResolver.isPlaceholderPostImage('/api/recipes/images/dish-abc-12345678.webp'),
      isFalse,
    );
  });

  testWidgets('SmartCookFoodImage renders svg-dish tile with unverified notice and AI badge', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: Column(
            children: [
              SmartCookFoodImage(
                imagePath: 'svg-dish:soup',
                title: 'Canh trứng cà chua',
                width: 64,
                height: 64,
                compact: true,
              ),
              SmartCookFoodImage(
                imagePath: 'svg-dish:dessert',
                title: 'Chè chuối bột báng',
                width: 240,
                height: 150,
              ),
              SmartCookFoodImage(
                imagePath: 'assets/images/recipes/banh_mi.jpg',
                title: 'Bánh mì thịt',
                imageType: 'AI_GENERATED',
                verificationStatus: 'VERIFIED',
                width: 240,
                height: 150,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tráng miệng'), findsOneWidget);
    expect(find.text('Chưa có hình ảnh xác thực'), findsOneWidget);
    expect(find.text('Ảnh minh họa AI'), findsOneWidget);
    expect(find.text('Món canh / súp'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('RecipeVisualCard shows 16:9 card, missing ingredients, and action buttons', (tester) async {
    final state = AppState();
    final recipe = Recipe(
      id: 'test-cá-kho-tộ',
      name: 'Cá kho tộ',
      category: 'Bữa tối',
      minutes: 35,
      difficulty: 'Trung bình',
      cost: 68000,
      servings: 3,
      description: 'Cá kho tộ đậm đà vị nước mắm.',
      imageUrl: null,
      verificationStatus: 'PENDING',
      ingredients: [
        RecipeIngredient('Cá lóc', 500, 'g'),
        RecipeIngredient('Nước mắm', 3, 'muỗng canh'),
      ],
      steps: ['Ướp cá', 'Kho lửa nhỏ'],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: RecipeVisualCard(
                state: state,
                recipe: recipe,
                matchPercent: 75,
                matchedIngredients: const ['Nước mắm'],
                missingIngredients: const ['Cá lóc (500 g)'],
                caloriesPerServing: 340,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cá kho tộ'), findsOneWidget);
    expect(find.text('Chưa có hình ảnh xác thực'), findsOneWidget);
    expect(find.text('Khớp 75%'), findsOneWidget);
    expect(find.text('Xem công thức'), findsOneWidget);
    expect(find.text('Yêu thích'), findsOneWidget);
    expect(find.text('Thêm thực đơn'), findsOneWidget);
    expect(find.text('Cần mua (1)'), findsOneWidget);

    await tester.tap(find.text('Yêu thích'));
    await tester.pumpAndSettle();
    expect(find.text('Đã thích'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
