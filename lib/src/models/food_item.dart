class FoodItem {
  const FoodItem({
    required this.id,
    required this.name,
    required this.restaurantId,
    required this.restaurantName,
    required this.category,
    required this.price,
    required this.description,
    required this.emoji,
    this.rating = 4.8,
    this.badge = '',
  });

  final String id;
  final String name;
  final String restaurantId;
  final String restaurantName;
  final String category;
  final double price;
  final String description;
  final String emoji;
  final double rating;
  final String badge;
}

const demoFoods = <FoodItem>[
  FoodItem(
    id: 'nasi-lemak-rendang',
    name: 'Nasi Lemak Ayam Rendang',
    restaurantId: 'pak-dins-kitchen',
    restaurantName: "Pak Din's Kitchen",
    category: 'Nasi',
    price: 8.90,
    description:
        'Fragrant coconut rice with tender chicken rendang, sambal, egg and anchovies.',
    emoji: '🍛',
    rating: 4.9,
    badge: '🔥 Most Ordered',
  ),
  FoodItem(
    id: 'nasi-goreng-kampung',
    name: 'Nasi Goreng Kampung',
    restaurantId: 'pak-dins-kitchen',
    restaurantName: "Pak Din's Kitchen",
    category: 'Nasi',
    price: 7.50,
    description: 'Village-style fried rice with anchovies, egg and vegetables.',
    emoji: '🍳',
    rating: 4.7,
    badge: '⭐ Top Rated',
  ),
  FoodItem(
    id: 'spicy-tteokbokki',
    name: 'Spicy Tteokbokki',
    restaurantId: 'seoul-bites',
    restaurantName: 'Seoul Bites',
    category: 'Korean',
    price: 12.50,
    description: 'Chewy rice cakes in a rich, sweet and spicy gochujang sauce.',
    emoji: '🍜',
    rating: 4.8,
    badge: '⭐ Top Rated',
  ),
  FoodItem(
    id: 'korean-bibimbap',
    name: 'Korean Bibimbap',
    restaurantId: 'seoul-bites',
    restaurantName: 'Seoul Bites',
    category: 'Korean',
    price: 14,
    description: 'A colourful rice bowl with vegetables, egg and gochujang.',
    emoji: '🥗',
    rating: 4.6,
    badge: '💜 For You',
  ),
  FoodItem(
    id: 'choco-lava-cake',
    name: 'Choco Lava Cake',
    restaurantId: 'sweet-tooth',
    restaurantName: 'Sweet Tooth',
    category: 'Dessert',
    price: 6.50,
    description: 'Warm chocolate cake with a rich molten centre.',
    emoji: '🍰',
    rating: 4.7,
    badge: '🍰 New',
  ),
  FoodItem(
    id: 'red-velvet-slice',
    name: 'Red Velvet Slice',
    restaurantId: 'sweet-tooth',
    restaurantName: 'Sweet Tooth',
    category: 'Dessert',
    price: 7.50,
    description: 'Soft red velvet sponge layered with cream cheese frosting.',
    emoji: '🧁',
    rating: 4.5,
    badge: '❤️ Trending',
  ),
  FoodItem(
    id: 'chicken-rice-bowl',
    name: 'Chicken Rice Bowl',
    restaurantId: 'campus-bites',
    restaurantName: 'Campus Bites',
    category: 'Western',
    price: 9,
    description: 'Grilled chicken, fluffy rice and fresh greens.',
    emoji: '🍗',
    rating: 4.5,
    badge: '🎓 Student Fav',
  ),
  FoodItem(
    id: 'iced-matcha',
    name: 'Iced Matcha Latte',
    restaurantId: 'sweet-tooth',
    restaurantName: 'Sweet Tooth',
    category: 'Drinks',
    price: 5.50,
    description: 'Smooth Japanese matcha over ice with creamy milk.',
    emoji: '🧋',
    rating: 4.6,
    badge: '💚 Popular',
  ),
];
