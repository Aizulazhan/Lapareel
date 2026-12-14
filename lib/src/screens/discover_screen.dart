import 'package:flutter/material.dart';

import '../models/food_item.dart';
import '../models/cart.dart';
import 'restaurant_menu_screen.dart';
import '../services/nearby_restaurants_service.dart';
import '../services/food_catalog.dart';
import '../models/nearby_restaurant.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({
    required this.cart,
    required this.userId,
    required this.onHome,
    required this.onOpenCart,
    required this.onCartChanged,
    super.key,
  });

  final Cart cart;
  final String userId;
  final VoidCallback onHome;
  final VoidCallback onOpenCart;
  final VoidCallback onCartChanged;

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  static final _categories = ['All', ...FoodCatalog.categories];
  late final _foods = NearbyRestaurantsService()
      .demoRestaurants(RestaurantLocation.demoArea)
      .expand((restaurant) => restaurant.menuItems)
      .toList();

  String _selectedCategory = 'All';

  List<FoodItem> get _visibleFoods => _foods
      .where(
        (food) =>
            _selectedCategory == 'All' ||
            food.category.toLowerCase().contains(
              _selectedCategory.toLowerCase(),
            ),
      )
      .toList(growable: false);

  void _openRestaurant(FoodItem food) {
    final restaurantFoods = _foods
        .where((item) => item.restaurantId == food.restaurantId)
        .toList(growable: false);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => RestaurantMenuScreen(
          restaurantName: food.restaurantName,
          restaurantId: food.restaurantId,
          foods: restaurantFoods,
          cart: widget.cart,
          userId: widget.userId,
          onHome: widget.onHome,
          onCartChanged: widget.onCartChanged,
          isDemo: true,
        ),
      ),
    );
  }

  void _addToCart(FoodItem food) {
    final currentRestaurant = widget.cart.restaurantId;
    if (currentRestaurant != null && currentRestaurant != food.restaurantId) {
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Start a new cart?'),
          content: Text(
            'Your cart has items from ${widget.cart.restaurantName}. '
            'Clear it to order from ${food.restaurantName}?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Keep cart'),
            ),
            FilledButton(
              onPressed: () {
                widget.cart.clear();
                widget.cart.add(food);
                widget.onCartChanged();
                Navigator.pop(context);
              },
              child: const Text('Clear and add'),
            ),
          ],
        ),
      );
      return;
    }
    widget.cart.add(food);
    widget.onCartChanged();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${food.name} added to cart'),
        action: SnackBarAction(
          label: 'View cart',
          onPressed: widget.onOpenCart,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F7FC),
      appBar: AppBar(
        title: const Text('Discover'),
        actions: [
          IconButton(
            tooltip: 'Open cart',
            onPressed: widget.onOpenCart,
            icon: Badge(
              isLabelVisible: widget.cart.itemCount > 0,
              label: Text('${widget.cart.itemCount}'),
              child: const Icon(Icons.shopping_bag_outlined),
            ),
          ),
          IconButton(
            tooltip: 'Search food',
            onPressed: () => showSearch<FoodItem?>(
              context: context,
              delegate: _FoodSearchDelegate(
                foods: _foods,
                onSelected: _openRestaurant,
              ),
            ),
            icon: const Icon(Icons.search_rounded),
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF6C63FF).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          color: Color(0xFF6C63FF),
                          size: 15,
                        ),
                        SizedBox(width: 6),
                        Text(
                          '100 Malaysian foods',
                          style: TextStyle(
                            color: Color(0xFF6C63FF),
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 13),
                  const Text(
                    'Explore Malaysian food',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Search 100 foods across our demo restaurant menus.',
                    style: TextStyle(color: Color(0xFF898796)),
                  ),
                  const SizedBox(height: 19),
                  SizedBox(
                    height: 42,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _categories.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final category = _categories[index];
                        final selected = category == _selectedCategory;
                        return ChoiceChip(
                          label: Text(category),
                          selected: selected,
                          onSelected: (_) =>
                              setState(() => _selectedCategory = category),
                          selectedColor: const Color(0xFF6C63FF),
                          backgroundColor: Colors.white,
                          labelStyle: TextStyle(
                            color: selected
                                ? Colors.white
                                : const Color(0xFF5F5D6A),
                            fontWeight: FontWeight.w600,
                          ),
                          side: BorderSide(
                            color: selected
                                ? const Color(0xFF6C63FF)
                                : const Color(0xFFEAE8F2),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 15),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${_visibleFoods.length} items found',
                          style: const TextStyle(
                            color: Color(0xFF777586),
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.auto_awesome,
                        color: Color(0xFF6C63FF),
                        size: 15,
                      ),
                      const SizedBox(width: 5),
                      const Text(
                        'Demo menus',
                        style: TextStyle(
                          color: Color(0xFF6C63FF),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
            sliver: SliverGrid.builder(
              itemCount: _visibleFoods.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.68,
              ),
              itemBuilder: (context, index) {
                final food = _visibleFoods[index];
                return _FoodCard(
                  food: food,
                  onTap: () => _openRestaurant(food),
                  onAdd: () => _addToCart(food),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FoodCard extends StatelessWidget {
  const _FoodCard({
    required this.food,
    required this.onTap,
    required this.onAdd,
  });

  final FoodItem food;
  final VoidCallback onTap;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          _foodColor(food.category).withValues(alpha: 0.16),
                          _foodColor(food.category).withValues(alpha: 0.36),
                        ],
                      ),
                    ),
                    child: Center(
                      child: Text(
                        food.emoji,
                        style: const TextStyle(fontSize: 54),
                      ),
                    ),
                  ),
                  if (food.badge.isNotEmpty)
                    Positioned(
                      top: 9,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.95),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          food.badge,
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF6C63FF),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'Demo',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    food.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    food.restaurantName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF898796),
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        'RM ${food.price.toStringAsFixed(2)}',
                        style: const TextStyle(
                          color: Color(0xFF6C63FF),
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton(
                    onPressed: onAdd,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(30),
                      padding: EdgeInsets.zero,
                      side: const BorderSide(color: Color(0xFF6C63FF)),
                      foregroundColor: const Color(0xFF6C63FF),
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text(
                      'Add to cart',
                      style: TextStyle(fontSize: 11),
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

Color _foodColor(String category) => switch (category.toLowerCase()) {
  'nasi' => const Color(0xFFE7A448),
  'korean' => const Color(0xFFEA7482),
  'dessert' => const Color(0xFFB88AD8),
  'drinks' => const Color(0xFF65AFA0),
  _ => const Color(0xFF7E97CC),
};

class _FoodSearchDelegate extends SearchDelegate<FoodItem?> {
  _FoodSearchDelegate({required this.foods, required this.onSelected});

  final List<FoodItem> foods;
  final ValueChanged<FoodItem> onSelected;

  @override
  String get searchFieldLabel => 'Search food or restaurant';

  @override
  List<Widget>? buildActions(BuildContext context) => [
    IconButton(
      onPressed: () => query = '',
      icon: const Icon(Icons.clear_rounded),
    ),
  ];

  @override
  Widget? buildLeading(BuildContext context) => IconButton(
    onPressed: () => close(context, null),
    icon: const Icon(Icons.arrow_back_rounded),
  );

  @override
  Widget buildResults(BuildContext context) => _results(context);

  @override
  Widget buildSuggestions(BuildContext context) => _results(context);

  Widget _results(BuildContext context) {
    final results = foods
        .where(
          (food) =>
              food.name.toLowerCase().contains(query.toLowerCase()) ||
              (FoodCatalog.byName(food.name)?.aliases.any(
                    (alias) => FoodCatalog.normalize(
                      alias,
                    ).contains(FoodCatalog.normalize(query)),
                  ) ??
                  false) ||
              food.restaurantName.toLowerCase().contains(query.toLowerCase()),
        )
        .toList(growable: false);
    return ListView.builder(
      itemCount: results.length,
      itemBuilder: (context, index) {
        final food = results[index];
        return ListTile(
          leading: Text(food.emoji, style: const TextStyle(fontSize: 28)),
          title: Text(food.name),
          subtitle: Text(food.restaurantName),
          onTap: () {
            close(context, food);
            onSelected(food);
          },
        );
      },
    );
  }
}
