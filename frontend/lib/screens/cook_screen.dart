import 'package:flutter/material.dart';
import '../models/app_models.dart';
import 'step_cooking_screen.dart';

/// Wrapper giữ tương thích với các đường dẫn gọi CookScreen cũ.
class CookScreen extends StatelessWidget {
  const CookScreen({super.key, required this.recipe});
  final Recipe recipe;

  @override
  Widget build(BuildContext context) => StepCookingScreen(recipe: recipe);
}
