import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../utils.dart';
import 'api_service.dart';
import 'local_store.dart';

/// Moteur de synchronisation : garde la file d'attente des éléments créés hors ligne
/// (tickets, commentaires) et les envoie au serveur dès qu'il est joignable.
///
/// Principe : l'application ne bloque jamais. Sans serveur, on enregistre sur le téléphone ;
/// toutes les 15 s, au retour dans l'application et après chaque réponse du serveur, on réessaie.
class SyncService extends ChangeNotifier {
  SyncService._();
  static final SyncService instance = SyncService._();

  final List<OutboxItem> items = [];
  bool online = true; // dernier état connu du serveur
  bool syncing = false;

  /// Augmente à chaque fois que la synchronisation a envoyé quelque chose : les écrans rechargent alors leurs données.
  int dataVersion = 0;

  Timer? _timer;
  final _rand = Random();

  int get failedCount => items.where((i) => i.error != null).length;
  int get waitingCount => items.length - failedCount;

  /// À appeler une fois l'utilisateur connu (liste des tickets affichée).
  Future<void> start() async {
    final api = ApiService.instance;
    api.onReachability = _onReachability;
    api.onLogout = (uid) async {
      _timer?.cancel();
      _timer = null;
      await LocalStore.instance.clearUser(uid);
      items.clear();
      notifyListeners();
    };
    items
      ..clear()
      ..addAll(await LocalStore.instance.loadOutbox());
    notifyListeners();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => sync());
    sync();
  }

  void _onReachability(bool reachable) {
    if (reachable == online) return;
    online = reachable;
    notifyListeners();
    if (reachable) sync(); // le serveur est de retour : on vide la file d'attente
  }

  String newRef() {
    final uid = ApiService.instance.user?.id ?? 0;
    final t = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final r = _rand.nextInt(1 << 32).toRadixString(36);
    return 'u$uid-$t-$r'; // 8 à 64 caractères [A-Za-z0-9-] : format exigé par l'API
  }

  String _now() {
    final d = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${apiDay(d)} ${two(d.hour)}:${two(d.minute)}:${two(d.second)}';
  }

  Future<void> _persist() => LocalStore.instance.saveOutbox(items);

  // ---------- Mise en file d'attente ----------
  Future<OutboxItem> enqueueTicket({
    required String ref,
    required String titre,
    required String description,
    required int categorieId,
    required String categorie,
    required String priorite,
    String? dateLimite,
    List<File> photos = const [],
  }) async {
    final kept = <String>[];
    for (var i = 0; i < photos.length; i++) {
      kept.add(await LocalStore.instance.keepPhoto(photos[i], ref, i));
    }
    final item = OutboxItem(ref: ref, type: 'ticket', createdAt: _now(), data: {
      'titre': titre,
      'description': description,
      'categorie_id': categorieId,
      'categorie': categorie,
      'priorite': priorite,
      'date_limite': dateLimite,
      'photos': kept,
    });
    items.add(item);
    await _persist();
    notifyListeners();
    return item;
  }

  Future<void> enqueueComment({required String ref, required int ticketId, required String contenu}) async {
    items.add(OutboxItem(
        ref: ref, type: 'comment', createdAt: _now(), data: {'ticket_id': ticketId, 'contenu': contenu}));
    await _persist();
    notifyListeners();
  }

  /// L'utilisateur abandonne un élément (en attente ou refusé).
  Future<void> remove(String ref) async {
    final i = items.indexWhere((e) => e.ref == ref);
    if (i < 0) return;
    final item = items.removeAt(i);
    await LocalStore.instance.deletePhotos(item.photoPaths);
    await _persist();
    notifyListeners();
  }

  /// Les éléments refusés par le serveur sont réessayés (après correction côté serveur, par exemple).
  Future<void> retryFailed() async {
    for (final i in items) {
      i.error = null;
    }
    await _persist();
    notifyListeners();
    sync();
  }

  // ---------- Envoi ----------
  Future<void> sync() async {
    final api = ApiService.instance;
    if (syncing || api.user == null) return;
    final todo = items.where((i) => i.error == null).toList();
    if (todo.isEmpty) return;

    syncing = true;
    notifyListeners();
    var sent = 0;
    try {
      for (final item in todo) {
        try {
          if (item.isTicket) {
            final d = item.data;
            // On n'envoie que les photos encore présentes sur le téléphone
            final photos = item.photoPaths.map((p) => File(p)).where((f) => f.existsSync()).toList();
            await api.createTicket(
              titre: d['titre'] as String,
              description: d['description'] as String,
              categorieId: d['categorie_id'] as int,
              priorite: d['priorite'] as String,
              dateLimite: d['date_limite'] as String?,
              photos: photos,
              clientRef: item.ref,
            );
            await LocalStore.instance.deletePhotos(item.photoPaths);
          } else {
            await api.addComment(item.data['ticket_id'] as int, item.data['contenu'] as String,
                clientRef: item.ref);
          }
          items.removeWhere((e) => e.ref == item.ref);
          await _persist();
          sent++;
        } on ApiException catch (e) {
          if (e.network || e.status == 401) break; // pas de réseau / session expirée : on réessaiera
          item.error = e.message; // refusé par le serveur : l'utilisateur doit décider
          await _persist();
        }
      }
    } finally {
      syncing = false;
      if (sent > 0) dataVersion++;
      notifyListeners();
    }
  }
}
