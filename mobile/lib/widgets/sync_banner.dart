import 'package:flutter/material.dart';

import '../services/local_store.dart';
import '../services/sync_service.dart';
import '../utils.dart';

/// Bandeau d'état en haut de la liste : hors ligne, envoi en cours, éléments refusés.
/// Invisible quand tout va bien. Un appui ouvre la liste des éléments en attente.
class SyncBanner extends StatelessWidget {
  const SyncBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final sync = SyncService.instance;
    return ListenableBuilder(
      listenable: sync,
      builder: (context, _) {
        final waiting = sync.waitingCount;
        final failed = sync.failedCount;
        if (sync.online && waiting == 0 && failed == 0) return const SizedBox.shrink();

        final Color bg;
        final IconData icon;
        final String text;
        if (failed > 0) {
          bg = Colors.red.shade700;
          icon = Icons.error_outline;
          text = '$failed élément(s) refusé(s) par le serveur — appuyez pour voir';
        } else if (!sync.online) {
          bg = Colors.blueGrey.shade700;
          icon = Icons.cloud_off;
          text = waiting > 0
              ? 'Hors ligne · $waiting élément(s) seront envoyés dès le retour du serveur'
              : 'Hors ligne · les données affichées sont celles du téléphone';
        } else {
          bg = Colors.orange.shade800;
          icon = Icons.cloud_upload_outlined;
          text = sync.syncing ? 'Envoi de $waiting élément(s)…' : '$waiting élément(s) en attente d\'envoi';
        }

        return Material(
          color: bg,
          child: InkWell(
            onTap: sync.items.isEmpty ? null : () => showOutboxSheet(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(children: [
                Icon(icon, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 12.5))),
                if (sync.syncing)
                  const SizedBox(
                      height: 14, width: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
              ]),
            ),
          ),
        );
      },
    );
  }
}

/// Liste des éléments en attente : chacun peut être abandonné ; les refusés peuvent être réessayés.
Future<void> showOutboxSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => ListenableBuilder(
      listenable: SyncService.instance,
      builder: (ctx, _) {
        final sync = SyncService.instance;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.75),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(
                title: const Text('Éléments en attente d\'envoi', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(sync.online ? 'Serveur joignable' : 'Serveur injoignable pour le moment'),
                trailing: FilledButton.tonalIcon(
                  onPressed: sync.syncing ? null : () => sync.items.any((i) => i.error != null)
                      ? sync.retryFailed()
                      : sync.sync(),
                  icon: const Icon(Icons.sync),
                  label: const Text('Envoyer'),
                ),
              ),
              const Divider(height: 1),
              if (sync.items.isEmpty)
                const Padding(padding: EdgeInsets.all(24), child: Text('Tout est synchronisé ✔')),
              Flexible(
                child: ListView(shrinkWrap: true, children: [
                  for (final i in sync.items)
                    ListTile(
                      leading: Icon(i.isTicket ? Icons.build_circle_outlined : Icons.chat_bubble_outline,
                          color: i.error != null ? Colors.red : null),
                      title: Text(i.isTicket ? (i.data['titre'] as String) : (i.data['contenu'] as String),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                        _describe(i),
                        style: TextStyle(color: i.error != null ? Colors.red.shade700 : null),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        tooltip: 'Abandonner',
                        onPressed: () => sync.remove(i.ref),
                      ),
                    ),
                ]),
              ),
            ]),
          ),
        );
      },
    ),
  );
}

/// Texte sous un élément de la file d'attente.
String _describe(OutboxItem i) {
  if (i.error != null) return i.error!;
  final date = formatDateTime(i.createdAt);
  if (!i.isTicket) return 'Commentaire sur #${i.data['ticket_id']} · $date';
  final photos = i.photoPaths.length;
  return photos > 0 ? 'Nouveau ticket · $date · $photos photo(s)' : 'Nouveau ticket · $date';
}

/// Avant une déconnexion : s'il reste des éléments non envoyés, on prévient qu'ils seraient perdus.
Future<bool> confirmLogout(BuildContext context) async {
  final n = SyncService.instance.items.length;
  if (n == 0) return true;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Éléments non envoyés'),
      content: Text('$n élément(s) créés hors ligne n\'ont pas encore été envoyés au serveur. '
          'Si vous vous déconnectez maintenant, ils seront perdus.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Rester connecté')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Se déconnecter quand même')),
      ],
    ),
  );
  return ok == true;
}

/// Ticket encore en file d'attente : récapitulatif + possibilité de l'abandonner.
Future<void> showPendingTicketDialog(BuildContext context, OutboxItem? item) async {
  if (item == null) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(item.data['titre'] as String),
      content: Text(_pendingText(item)),
      actions: [
        TextButton(
          onPressed: () {
            SyncService.instance.remove(item.ref);
            Navigator.pop(ctx);
          },
          child: const Text('Abandonner'),
        ),
        FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fermer')),
      ],
    ),
  );
}

String _pendingText(OutboxItem item) {
  final b = StringBuffer('${item.data['description']}\n\nCatégorie : ${item.data['categorie']}');
  if (item.photoPaths.isNotEmpty) b.write('\nPhotos : ${item.photoPaths.length}');
  if (item.error != null) {
    b.write('\n\nRefusé : ${item.error}');
  } else {
    b.write("\n\nCe ticket n'est pas encore envoyé : il le sera automatiquement dès que le serveur sera joignable.");
  }
  return b.toString();
}
