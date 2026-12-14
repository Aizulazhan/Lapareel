class FoodDefinition {
  const FoodDefinition({
    required this.id,
    required this.name,
    required this.category,
    required this.cuisine,
    required this.price,
    this.aliases = const [],
  });
  final String id, name, category, cuisine;
  final double price;
  final List<String> aliases;
}
