import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/food_item.dart';
import '../services/food_catalog.dart';

class SampleFoodPhoto {
  const SampleFoodPhoto(
    this.id,
    this.name,
    this.author,
    this.license,
    this.source,
    this.licenseUrl,
  );
  final String id, name, author, license, source, licenseUrl;
  String get asset => 'assets/photos/$id.jpg';
}

const sampleFoodPhotos = [
  SampleFoodPhoto(
    'nasi-lemak',
    'Nasi lemak',
    'Corey LF / LensaMalaysia',
    'CC BY 2.5',
    'https://commons.wikimedia.org/wiki/File:Nasi_lemak.jpg',
    'https://creativecommons.org/licenses/by/2.5/',
  ),
  SampleFoodPhoto(
    'roti-canai',
    'Roti canai',
    'ZhengZhou',
    'CC BY-SA 4.0',
    'https://commons.wikimedia.org/wiki/File:Malaysian_Roti_Canai.jpg',
    'https://creativecommons.org/licenses/by-sa/4.0/',
  ),
  SampleFoodPhoto(
    'cendol',
    'Cendol',
    'Hariadhi',
    'CC BY-SA 3.0',
    'https://commons.wikimedia.org/wiki/File:Cendol.jpg',
    'https://creativecommons.org/licenses/by-sa/3.0/',
  ),
  SampleFoodPhoto(
    'char-kuey-teow',
    'Char kuey teow',
    'Elizetang',
    'Public domain',
    'https://commons.wikimedia.org/wiki/File:Char_kway_teow.jpg',
    'https://commons.wikimedia.org/wiki/File:Char_kway_teow.jpg',
  ),
];

class SampleFoodGallery extends StatelessWidget {
  const SampleFoodGallery({super.key, required this.foods});
  final List<FoodItem> foods;
  @override
  Widget build(BuildContext context) {
    final ids = foods.map((food) => FoodCatalog.byName(food.name)?.id).toSet();
    final photos = sampleFoodPhotos
        .where((photo) => ids.contains(photo.id))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Food photos',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        if (photos.isEmpty)
          const Text(
            'Photos for this sample menu are not available yet.',
            style: TextStyle(color: Color(0xFF777586), fontSize: 12),
          )
        else ...[
          const Text(
            'Illustrative food photos, not photos taken at this fictional restaurant.',
            style: TextStyle(color: Color(0xFF777586), fontSize: 12),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 160,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: photos.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final photo = photos[index];
                return SizedBox(
                  width: 180,
                  child: InkWell(
                    onTap: () => _open(context, photo),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.asset(
                            photo.asset,
                            width: 180,
                            height: 110,
                            fit: BoxFit.cover,
                            semanticLabel: 'Sample ${photo.name} photo',
                            errorBuilder: (_, _, _) => const SizedBox(
                              height: 110,
                              child: Center(child: Icon(Icons.restaurant)),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(photo.name, maxLines: 1),
                        const Text(
                          'Tap for photo and credits',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            color: Color(0xFF777586),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  void _open(BuildContext context, SampleFoodPhoto photo) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('${photo.name} · sample photo'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Image.asset(photo.asset, fit: BoxFit.contain),
            const SizedBox(height: 12),
            Text(
              'Photo: ${photo.author}\n${photo.license}\nOriginal file unchanged. Thumbnails are cropped for display. This photo does not depict the demo restaurant.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => launchUrl(
            Uri.parse(photo.source),
            mode: LaunchMode.externalApplication,
          ),
          child: const Text('Source'),
        ),
        TextButton(
          onPressed: () => launchUrl(
            Uri.parse(photo.licenseUrl),
            mode: LaunchMode.externalApplication,
          ),
          child: const Text('License'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}
