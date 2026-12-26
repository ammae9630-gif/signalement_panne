import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import 'api_service.dart';

/// Un élément créé hors ligne, en attente d'envoi : un nouveau ticket ou un commentaire.
class OutboxItem {
  /// Identifiant unique fabriqué par le téléphone (envoyé au serveur comme « client_ref »).
  final String ref;

  /// 'ticket' ou 'comment'
  final String type;
  final Map<String, dynamic> data;
  final String createdAt; // AAAA-MM-JJ HH:MM:SS (heure du téléphone)

  /// Message du serveur si l'envoi a été refusé (ex. catégorie supprimée) ; null = en attente normale.
  String? error;

  OutboxItem({required this.ref, required this.type, required this.data, required this.createdAt, this.error});

  bool get isTicket => type == 'ticket';
  List<String> get photoPaths => ((data['photos'] ?? []) as List).map((e) => e as String).toList();

  Map<String, dynamic> toJson() =>
      {'ref': ref, 'type': type, 'data': data, 'created_at': createdAt, 'error': error};

  factory OutboxItem.fromJson(Map<String, dynamic> j) => OutboxItem(
        ref: j['ref'] as String,
        type: j['type'] as String,
        data: Map<String, dynamic>.from(j['data'] as Map),
        createdAt: j['created_at'] as String,
        error: j['error'] as String?,
      );
}

/// Stockage sur le téléphone (SharedPreferences) : cache des tickets, des détails, des catégories
/// et file d'attente d'envoi. Tout est rangé PAR UTILISATEUR : deux comptes sur le même téléphone
/// ne voient jamais les données l'un de l'autre.
class LocalStore {
  LocalStore._();
  static final LocalStore instance = LocalStore._();

  static const int maxTickets = 500; // tickets gardés dans le cache de la liste
  static const int maxDetails = 40; // détails complets gardés (les plus récemment ouverts)

  int get _uid => ApiService.instance.user?.id ?? 0;

  String _k(String name, [int? uid]) => '${name}_${uid ?? _uid}';

  // ---------- Liste des tickets ----------
  Future<List<Ticket>> loadTickets() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_k('cache_tickets'));
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List).map((j) => Ticket.fromJson(j as Map<String, dynamic>)).toList();
    } catch (_) {
      return []; // cache abîmé : on l'ignore, il sera reconstruit à la prochaine connexion
    }
  }

  Future<void> saveTickets(List<Ticket> tickets) async {
    final prefs = await SharedPreferences.getInstance();
    final list = tickets.length > maxTickets ? tickets.sublist(0, maxTickets) : tickets;
    await prefs.setString(_k('cache_tickets'), jsonEncode(list.map((t) => t.toJson()).toList()));
    await prefs.setString(_k('cache_time'), DateTime.now().toIso8601String());
  }

  Future<DateTime?> cacheTime() async {
    final prefs = await SharedPreferences.getInstance();
    final s = prefs.getString(_k('cache_time'));
    return s == null ? null : DateTime.tryParse(s);
  }

  // ---------- Détail d'un ticket ----------
  Future<Map<String, dynamic>> _details(SharedPreferences prefs) async {
    final raw = prefs.getString(_k('cache_details'));
    if (raw == null) return {};
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return {};
    }
  }

  Future<Ticket?> loadDetail(int id) async {
    final prefs = await SharedPreferences.getInstance();
    final m = await _details(prefs);
    final j = m['$id'];
    if (j == null) return null;
    try {
      return Ticket.fromJson(Map<String, dynamic>.from(j as Map));
    } catch (_) {
      return null;
    }
  }

  Future<void> saveDetail(Ticket t) async {
    final prefs = await SharedPreferences.getInstance();
    final m = await _details(prefs);
    m.remove('${t.id}'); // on le remet en fin de liste = « le plus récent »
    m['${t.id}'] = t.toJson();
    while (m.length > maxDetails) {
      m.remove(m.keys.first); // on oublie le plus ancien
    }
    await prefs.setString(_k('cache_details'), jsonEncode(m));
  }

  // ---------- Catégories (communes à tous les comptes) ----------
  Future<List<Category>> loadCategories() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('cache_categories');
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List).map((j) => Category.fromJson(j as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveCategories(List<Category> cats) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('cache_categories', jsonEncode(cats.map((c) => c.toJson()).toList()));
  }

  // ---------- File d'attente ----------
  Future<List<OutboxItem>> loadOutbox() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_k('outbox'));
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List).map((j) => OutboxItem.fromJson(j as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveOutbox(List<OutboxItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_k('outbox'), jsonEncode(items.map((i) => i.toJson()).toList()));
  }

  // ---------- Photos en attente d'envoi ----------
  /// Copie une photo dans un dossier permanent de l'application (le fichier choisi par l'appareil photo
  /// est temporaire et peut disparaître avant la synchronisation).
  Future<String> keepPhoto(File source, String ref, int index) async {
    final base = await getApplicationSupportDirectory(); // dossier privé de l'application
    final dir = Directory('${base.path}/outbox');
    if (!await dir.exists()) await dir.create(recursive: true);
    final dot = source.path.lastIndexOf('.');
    final ext = dot > source.path.lastIndexOf('/') && dot >= 0 ? source.path.substring(dot) : '.jpg';
    final dest = File('${dir.path}/${ref}_$index$ext');
    await source.copy(dest.path);
    return dest.path;
  }

  Future<void> deletePhotos(List<String> paths) async {
    for (final p in paths) {
      try {
        final f = File(p);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
  }

  // ---------- Déconnexion ----------
  /// Efface tout ce qui appartient à cet utilisateur sur le téléphone.
  Future<void> clearUser(int uid) async {
    final prefs = await SharedPreferences.getInstance();
    final items = await _outboxOf(prefs, uid);
    for (final i in items) {
      await deletePhotos(i.photoPaths);
    }
    for (final name in ['cache_tickets', 'cache_time', 'cache_details', 'outbox']) {
      await prefs.remove(_k(name, uid));
    }
  }

  Future<List<OutboxItem>> _outboxOf(SharedPreferences prefs, int uid) async {
    final raw = prefs.getString(_k('outbox', uid));
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List).map((j) => OutboxItem.fromJson(j as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }
}
