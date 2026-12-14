import 'package:flutter/material.dart';

import '../models/cart.dart';
import '../models/food_item.dart';
import '../models/restaurant_details.dart';
import '../widgets/sample_food_gallery.dart';
import 'cart_screen.dart';
import '../services/order_service.dart';

class RestaurantMenuScreen extends StatefulWidget {
  const RestaurantMenuScreen({
    required this.restaurantName,
    required this.restaurantId,
    required this.foods,
    required this.cart,
    required this.userId,
    required this.onHome,
    required this.onCartChanged,
    this.isDemo = false,
    this.locationLabel,
    this.orderService,
    super.key,
  });

  final String restaurantName;
  final String restaurantId;
  final List<FoodItem> foods;
  final Cart cart;
  final String userId;
  final VoidCallback onHome;
  final VoidCallback onCartChanged;
  final bool isDemo;
  final String? locationLabel;
  final OrderService? orderService;

  @override
  State<RestaurantMenuScreen> createState() => _RestaurantMenuScreenState();
}

class _RestaurantMenuScreenState extends State<RestaurantMenuScreen> {
  String _category = 'Popular';

  List<String> get _categories => [
    'Popular',
    ...widget.foods.map((food) => food.category).toSet(),
  ];

  List<FoodItem> get _visibleFoods {
    if (_category == 'Popular') return widget.foods;
    return widget.foods.where((food) => food.category == _category).toList();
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
                setState(() {});
              },
              child: const Text('Clear and add'),
            ),
          ],
        ),
      );
      return;
    }
    setState(() => widget.cart.add(food));
    widget.onCartChanged();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('${food.name} added to cart')));
  }

  void _openCart() {
    ScaffoldMessenger.of(context).clearSnackBars();
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (context) => CartScreen(
              userId: widget.userId,
              cart: widget.cart,
              onHome: widget.onHome,
              onCartChanged: widget.onCartChanged,
              orderService: widget.orderService,
            ),
          ),
        )
        .then((_) {
          if (mounted) setState(() {});
        });
  }

  @override
  Widget build(BuildContext context) {
    final restaurantColor = const Color(0xFF6C63FF);
    return Scaffold(
      backgroundColor: const Color(0xFFF8F7FC),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 225,
            pinned: true,
            backgroundColor: restaurantColor,
            foregroundColor: Colors.white,
            actions: [
              IconButton(
                tooltip: 'View cart',
                onPressed: _openCart,
                icon: Badge(
                  isLabelVisible: widget.cart.itemCount > 0,
                  label: Text('${widget.cart.itemCount}'),
                  child: const Icon(Icons.shopping_bag_outlined),
                ),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                widget.restaurantName,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF9188FF), Color(0xFF5147D9)],
                  ),
                ),
                child: const Center(
                  child: Icon(
                    Icons.restaurant_rounded,
                    color: Colors.white,
                    size: 72,
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(18, 15, 18, 13),
              child: widget.isDemo
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'DEMO RESTAURANT · Sample menu',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF6C63FF),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(widget.locationLabel ?? 'Fictional location'),
                        const SizedBox(height: 14),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.location_on_outlined),
                          title: const Text('Sample address'),
                          subtitle: Text(
                            RestaurantDetails.demo(widget.restaurantId).address,
                          ),
                        ),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.schedule),
                          title: const Text('Sample opening hours'),
                          subtitle: Text(
                            RestaurantDetails.demo(
                              widget.restaurantId,
                            ).openingHours,
                          ),
                        ),
                        const Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            Chip(
                              avatar: Icon(
                                Icons.shopping_bag_outlined,
                                size: 18,
                              ),
                              label: Text('Pickup available'),
                            ),
                            Chip(
                              avatar: Icon(Icons.delivery_dining, size: 18),
                              label: Text('Delivery available'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Address, hours and fulfilment options are fictional demo details.',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF777586),
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Add dishes to your cart and try demo payment. No real charges or food delivery.',
                          style: TextStyle(fontSize: 12),
                        ),
                        const SizedBox(height: 20),
                        SampleFoodGallery(foods: widget.foods),
                      ],
                    )
                  : const Row(
                      children: [
                        Icon(Icons.location_on_outlined, size: 18),
                        SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            'Block C, Campus Food Court',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                        Icon(Icons.schedule_outlined, size: 17),
                        SizedBox(width: 4),
                        Text('10–20 min', style: TextStyle(fontSize: 12)),
                        SizedBox(width: 10),
                        Text(
                          'Open Now',
                          style: TextStyle(
                            color: Color(0xFF27936B),
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _CategoryHeader(
              categories: _categories,
              selected: _category,
              onSelected: (category) => setState(() => _category = category),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
            sliver: SliverList.separated(
              itemCount: _visibleFoods.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final food = _visibleFoods[index];
                return _MenuFoodCard(
                  food: food,
                  isDemo: widget.isDemo,
                  onAdd: () => _addToCart(food),
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: widget.cart.itemCount == 0
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 7, 14, 9),
                child: SizedBox(
                  height: 56,
                  child: FilledButton(
                    onPressed: _openCart,
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('View Cart'),
                              Text(
                                '${widget.cart.itemCount} items',
                                style: const TextStyle(fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text('RM ${widget.cart.subtotal.toStringAsFixed(2)}'),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _MenuFoodCard extends StatelessWidget {
  const _MenuFoodCard({
    required this.food,
    required this.onAdd,
    this.isDemo = false,
  });

  final FoodItem food;
  final VoidCallback onAdd;
  final bool isDemo;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFECEAF3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 86,
              height: 96,
              decoration: BoxDecoration(
                color: const Color(0xFF6C63FF).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Center(
                child: Text(food.emoji, style: const TextStyle(fontSize: 43)),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (food.badge.isNotEmpty)
                    Text(
                      food.badge,
                      style: const TextStyle(
                        color: Color(0xFF6C63FF),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    food.name,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    food.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF898796),
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text(
                        isDemo ? 'Sample item' : '★ ${food.rating} · Popular',
                        style: const TextStyle(fontSize: 11),
                      ),
                      Text(
                        'RM ${food.price.toStringAsFixed(2)}',
                        style: const TextStyle(
                          color: Color(0xFF6C63FF),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton.filled(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded),
              style: IconButton.styleFrom(
                backgroundColor: const Color(0xFF6C63FF),
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryHeader extends SliverPersistentHeaderDelegate {
  _CategoryHeader({
    required this.categories,
    required this.selected,
    required this.onSelected,
  });

  final List<String> categories;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  double get minExtent => 59;

  @override
  double get maxExtent => 59;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: Colors.white,
      alignment: Alignment.center,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 7),
        itemBuilder: (context, index) {
          final category = categories[index];
          return ChoiceChip(
            label: Text(category),
            selected: category == selected,
            onSelected: (_) => onSelected(category),
            selectedColor: const Color(0xFF6C63FF),
            backgroundColor: Colors.white,
            labelStyle: TextStyle(
              color: category == selected
                  ? Colors.white
                  : const Color(0xFF5F5D6A),
              fontSize: 12,
            ),
          );
        },
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _CategoryHeader oldDelegate) =>
      oldDelegate.categories != categories || oldDelegate.selected != selected;
}
