import 'package:flutter/material.dart';
import '../models/food_definition.dart';
import '../services/food_catalog.dart';

Future<FoodDefinition?> pickFood(
  BuildContext context, {
  String title = 'Choose a food',
  String? selectedId,
}) => showModalBottomSheet<FoodDefinition>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => FractionallySizedBox(
    heightFactor: 0.9,
    child: FoodPickerSheet(title: title, selectedId: selectedId),
  ),
);

class FoodPickerSheet extends StatefulWidget {
  const FoodPickerSheet({
    super.key,
    this.title = 'Choose a food',
    this.selectedId,
  });
  final String title;
  final String? selectedId;
  @override
  State<FoodPickerSheet> createState() => _FoodPickerSheetState();
}

class _FoodPickerSheetState extends State<FoodPickerSheet> {
  String _query = '';
  String? _category;
  @override
  Widget build(BuildContext context) {
    final foods = FoodCatalog.search(_query, category: _category);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close food picker',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              key: const ValueKey('food-picker-search'),
              decoration: const InputDecoration(
                hintText: 'Search 100 Malaysian foods',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('All'),
                    selected: _category == null,
                    onSelected: (_) => setState(() => _category = null),
                  ),
                ),
                ...FoodCatalog.categories.map(
                  (category) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(category),
                      selected: _category == category,
                      onSelected: (_) => setState(() => _category = category),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text('${foods.length} foods'),
          ),
          Expanded(
            child: foods.isEmpty
                ? const Center(
                    child: Text(
                      'No foods found. Try a different name or category.',
                    ),
                  )
                : ListView.builder(
                    itemCount: foods.length,
                    itemBuilder: (context, index) {
                      final food = foods[index];
                      return ListTile(
                        key: ValueKey('food-${food.id}'),
                        title: Text(food.name),
                        subtitle: Text('${food.category} · ${food.cuisine}'),
                        trailing: food.id == widget.selectedId
                            ? const Icon(
                                Icons.check_circle,
                                color: Color(0xFF6C63FF),
                              )
                            : const Icon(Icons.chevron_right),
                        onTap: () => Navigator.pop(context, food),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
