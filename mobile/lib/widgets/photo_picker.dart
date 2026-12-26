import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// Propose « Prendre une photo » ou « Galerie (plusieurs photos) » et retourne les fichiers choisis.
/// imageQuality + maxWidth : on réduit les photos avant l'envoi (plus rapide, moins lourd).
Future<List<File>> pickPhotos(BuildContext context) async {
  final picker = ImagePicker();
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (_) => SafeArea(
      child: Wrap(children: [
        ListTile(
          leading: const Icon(Icons.photo_camera),
          title: const Text('Prendre une photo'),
          onTap: () => Navigator.pop(context, ImageSource.camera),
        ),
        ListTile(
          leading: const Icon(Icons.photo_library),
          title: const Text('Choisir dans la galerie (plusieurs possibles)'),
          onTap: () => Navigator.pop(context, ImageSource.gallery),
        ),
      ]),
    ),
  );
  if (source == null) return [];
  if (source == ImageSource.camera) {
    final x = await picker.pickImage(source: ImageSource.camera, imageQuality: 80, maxWidth: 1600);
    return x == null ? [] : [File(x.path)];
  }
  final xs = await picker.pickMultiImage(imageQuality: 80, maxWidth: 1600);
  return xs.map((x) => File(x.path)).toList();
}
