import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/sc_icon.dart';
import 'shopping_screen.dart';
import 'recipe_screen.dart';

class PlannerScreen extends StatefulWidget {
  const PlannerScreen({super.key, required this.state});
  final AppState state;

  @override
  State<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<PlannerScreen> {
  late final TextEditingController budget;
  int members = 3;
  bool prioritizeFridge = true;
  String duration = '30 phút';
  int selectedDayIndex = 0;

  final daysOfWeek = ['Thứ 2', 'Thứ 3', 'Thứ 4', 'Thứ 5', 'Thứ 6', 'Thứ 7', 'CN'];

  @override
  void initState() {
    super.initState();
    budget = TextEditingController(text: widget.state.weeklyBudget.toString());
  }

  @override
  void dispose() {
    budget.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    final plan = widget.state.plannedRecipes;

    return SafeArea(
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 8),
            sliver: SliverToBoxAdapter(
              child: SmartCookHeader(
                title: 'Thực đơn tuần',
                subtitle: 'Cân đối khẩu phần và ngân sách gia đình',
                trailing: IconButton(
                  onPressed: () => Navigator.push(
                    context,
                    smartCookPageRoute(context, ShoppingScreen(state: widget.state)),
                  ),
                  icon: Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: c.primarySoft,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: SmartCookSvgIcon('cart', size: 19, color: c.primary),
                  ),
                ),
              ),
            ),
          ),

          // Budget Overview Card
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 8, 22, 16),
            sliver: SliverToBoxAdapter(
              child: SmartCookCard(
                backgroundColor: c.primarySoft,
                borderColor: c.primary.withValues(alpha: 0.25),
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Kế hoạch của gia đình',
                            style: t.h3.copyWith(color: c.primaryDeep),
                          ),
                        ),
                        const ScTag('7 ngày'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Ngân sách mục tiêu: ${widget.state.weeklyBudget} đ • $members khẩu phần',
                      style: t.label.copyWith(color: c.primary),
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: LinearProgressIndicator(
                        value: 0.68,
                        minHeight: 7,
                        backgroundColor: c.surface,
                        color: c.primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Cân đối 3 bữa/ngày, tận dụng nguyên liệu sẵn có trong tủ lạnh.',
                      style: t.caption.copyWith(color: c.primaryDeep),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Day Selector
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            sliver: SliverToBoxAdapter(
              child: SizedBox(
                height: 42,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: daysOfWeek.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final selected = selectedDayIndex == i;
                    return ChoiceChip(
                      label: Text(daysOfWeek[i]),
                      selected: selected,
                      onSelected: (_) => setState(() => selectedDayIndex = i),
                      selectedColor: c.primary,
                      backgroundColor: c.surface,
                      side: BorderSide(color: selected ? c.primary : c.divider),
                      labelStyle: t.caption.copyWith(
                        color: selected ? c.buttonPrimaryFg : c.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),

          const SliverPadding(padding: EdgeInsets.only(top: 16)),

          // Customization Card
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            sliver: SliverToBoxAdapter(
              child: SmartCookCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Tùy chỉnh gợi ý', style: t.h3),
                    const SizedBox(height: 14),
                    SmartCookTextField(
                      controller: budget,
                      label: 'Ngân sách trong tuần (VNĐ)',
                      hint: 'Ví dụ: 500000',
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: Text('Số thành viên', style: t.label)),
                        IconButton(
                          onPressed: members > 1 ? () => setState(() => members--) : null,
                          icon: SmartCookSvgIcon('minus', size: 15, color: c.primary),
                        ),
                        Text('$members người', style: t.label.copyWith(color: c.primary)),
                        IconButton(
                          onPressed: () => setState(() => members++),
                          icon: SmartCookSvgIcon('plus', size: 15, color: c.primary),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(child: Text('Thời gian nấu tối đa', style: t.label)),
                        DropdownButton<String>(
                          value: duration,
                          underline: const SizedBox(),
                          dropdownColor: c.surface,
                          items: ['20 phút', '30 phút', '45 phút', 'Không giới hạn']
                              .map((e) => DropdownMenuItem(value: e, child: Text(e, style: t.bodySmall)))
                              .toList(),
                          onChanged: (v) => setState(() => duration = v ?? duration),
                        ),
                      ],
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: prioritizeFridge,
                      activeThumbColor: c.primary,
                      title: Text('Ưu tiên nguyên liệu trong tủ lạnh', style: t.label),
                      onChanged: (v) => setState(() => prioritizeFridge = v),
                    ),
                    const SizedBox(height: 8),
                    SmartCookButton(
                      label: 'Tạo thực đơn thông minh AI',
                      icon: 'ai',
                      onPressed: () {
                        final amount = int.tryParse(budget.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 500000;
                        widget.state.generateMealPlan(amount, memberCount: members);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Đã cập nhật thực đơn thông minh theo ngân sách mới!')),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Daily Meals
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 12),
            sliver: SliverToBoxAdapter(
              child: SectionTitle(
                'Bữa ăn ${daysOfWeek[selectedDayIndex]}',
                trailing: 'Xem chợ',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ShoppingScreen(state: widget.state)),
                ),
              ),
            ),
          ),

          if (plan.isEmpty)
            const SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: 22),
              sliver: SliverToBoxAdapter(
                child: SmartCookEmptyState(
                  title: 'Chưa có thực đơn',
                  description: 'Chọn ngân sách và bấm nút tạo thực đơn để xem gợi ý bữa sáng, trưa, tối.',
                  icon: 'calendar',
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
              sliver: SliverList.separated(
                itemCount: plan.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final mealLabel = ['Bữa sáng', 'Bữa trưa', 'Bữa tối'][i % 3];
                  final r = plan[i];
                  return SmartCookCard(
                    onTap: () => Navigator.push(
                      context,
                      smartCookPageRoute(
                        context,
                        RecipeDetailScreen(state: widget.state, recipe: r),
                      ),
                    ),
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        SmartCookFoodImage(
                          imagePath: r.imageUrl,
                          title: r.name,
                          width: 74,
                          height: 70,
                          borderRadius: 13,
                          compact: true,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  ScTag(mealLabel),
                                  const Spacer(),
                                  Text('${r.minutes}p', style: t.caption),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text(r.name, style: t.h3.copyWith(fontSize: 14.5)),
                              const SizedBox(height: 3),
                              Text(
                                'Dự tính: ${r.costForServings(members)} đ • $members người',
                                style: t.caption.copyWith(color: c.primary),
                              ),
                            ],
                          ),
                        ),
                        SmartCookSvgIcon('chevron', size: 18, color: c.textSecondary),
                      ],
                    ),
                  );
                },
              ),
            ),

          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 30),
            sliver: SliverToBoxAdapter(
              child: SmartCookButton(
                label: 'Mở danh sách đi chợ từ thực đơn này',
                icon: 'cart',
                secondary: true,
                onPressed: () => Navigator.push(
                  context,
                  smartCookPageRoute(context, ShoppingScreen(state: widget.state)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
