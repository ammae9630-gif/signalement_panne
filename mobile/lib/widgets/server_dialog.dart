import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../utils.dart';

/// Permet de changer l'adresse du serveur sans recompiler l'application
/// (utile quand l'adresse IP du PC change d'un Wi-Fi à l'autre).
Future<void> showServerDialog(BuildContext context) async {
  final api = ApiService.instance;
  final ctrl = TextEditingController(text: api.baseUrl);
  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Adresse du serveur'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text("Saisissez l'adresse IP du PC (commande « ipconfig » sous Windows), "
            'par exemple 192.168.1.25'),
        const SizedBox(height: 12),
        TextField(
          controller: ctrl,
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: const InputDecoration(labelText: 'Adresse'),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Enregistrer')),
      ],
    ),
  );
  if (saved != true) return;
  try {
    await api.setBaseUrl(ctrl.text);
    if (context.mounted) showSnack(context, 'Serveur : ${api.baseUrl}');
  } on ApiException catch (e) {
    if (context.mounted) showSnack(context, e.message);
  } on FormatException {
    if (context.mounted) showSnack(context, 'Adresse invalide.');
  }
}
