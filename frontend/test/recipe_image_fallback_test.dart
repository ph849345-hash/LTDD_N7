import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartcook/core/app_theme.dart';
import 'package:smartcook/models/app_models.dart';
import 'package:smartcook/widgets/smartcook_food_image.dart';

void main() {
  test('SmartCookAssetResolver keeps real URLs and avoids wrong dish fallbacks', () {
    expect(
      SmartCookAssetResolver.recipeImage('1', 'Món bất kỳ', '/api/recipes/images/dish-abc-12345678.jpg'),
      '/api/recipes/images/dish-abc-12345678.jpg',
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

  testWidgets('SmartCookFoodImage renders svg-dish tile in compact and full sizes', (tester) async {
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
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tráng miệng'), findsOneWidget);
    expect(find.text('Món canh / súp'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
