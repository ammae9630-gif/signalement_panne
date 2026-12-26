import 'package:flutter/material.dart';

import '../models/models.dart';

/// Visionneuse plein écran : glisser pour changer de photo, pincer pour zoomer.
class PhotoViewerScreen extends StatelessWidget {
  final List<TicketPhoto> photos;
  final int initialIndex;

  const PhotoViewerScreen({super.key, required this.photos, this.initialIndex = 0});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('${photos.length} photo(s)'),
      ),
      body: PageView.builder(
        controller: PageController(initialPage: initialIndex),
        itemCount: photos.length,
        itemBuilder: (_, i) => InteractiveViewer(
          minScale: 1,
          maxScale: 5,
          child: Center(
            child: Image.network(
              photos[i].url,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) =>
                  const Text('Photo indisponible', style: TextStyle(color: Colors.white)),
              loadingBuilder: (c, child, progress) => progress == null
                  ? child
                  : const Center(child: CircularProgressIndicator()),
            ),
          ),
        ),
      ),
    );
  }
}
