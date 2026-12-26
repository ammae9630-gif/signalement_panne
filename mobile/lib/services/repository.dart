import 'dart:io';

import '../models/models.dart';
import '../utils.dart';
import 'api_service.dart';
import 'local_store.dart';
import 'sync_service.dart';

/// Résultat de l'envoi d'un ticket ou d'un commentaire.
/// queued = true : le serveur n'était pas joignable, l'élément est gardé sur le téléphone et sera envoyé plus tard.
class SubmitResult {
  final bool queued;
  const SubmitResult({required this.queued});
}

/// Les écrans passent TOUJOURS par ce dépôt : il appelle le serveur et, s'il est injoignable,
/// bascule automatiquement sur les données enregistrées sur le téléphone.
class Repository {
  Repository._();
  static final Repository instance = Repository._();

  final _api = ApiService.instance;
  final _store = LocalStore.instance;
  final _sync = SyncService.instance;

  bool _refreshing = false;
  DateTime? _lastRefresh;

  // ---------- Lecture ----------
  Future<TicketPage> tickets({
    int page = 1,
    int perPage = 20,
    String q = '',
    String statut = '',
    bool enRetard = false,
    String sort = 'created_at',
    String order = 'desc',
  }) async {
    try {
      final r = await _api.tickets(
          page: page, perPage: perPage, q: q, statut: statut, enRetard: enRetard, sort: sort, order: order);
      // Connecté : on en profite pour garder une copie complète sur le téléphone (au plus toutes les 2 minutes)
      final stale = _lastRefresh == null || DateTime.now().difference(_lastRefresh!).inSeconds > 120;
      if (stale) refreshCache();
      final pend = page == 1 ? _pendingTickets(q, statut, enRetard) : <Ticket>[];
      return TicketPage(
          items: [...pend, ...r.items], page: r.page, totalPages: r.totalPages, total: r.total + pend.length);
    } on ApiException catch (e) {
      if (!e.network) rethrow;
      return _offlinePage(
          page: page, perPage: perPage, q: q, statut: statut, enRetard: enRetard, sort: sort, order: order);
    }
  }

  Future<Ticket> ticketDetail(int id) async {
    try {
      final t = await _api.ticketDetail(id);
      await _store.saveDetail(t);
      return t;
    } on ApiException catch (e) {
      if (!e.network) rethrow;
      final cached = await _store.loadDetail(id);
      if (cached != null) return cached;
      // Pas de détail gardé : on se contente de ce que la liste connaît (sans commentaires ni historique)
      for (final t in await _store.loadTickets()) {
        if (t.id == id) return t;
      }
      throw ApiException(
          "Ce ticket n'est pas encore enregistré sur le téléphone. Ouvrez-le une fois quand le serveur est joignable.",
          network: true);
    }
  }

  Future<List<Category>> categories() async {
    try {
      final cats = await _api.categories();
      await _store.saveCategories(cats);
      return cats;
    } on ApiException catch (e) {
      if (!e.network) rethrow;
      final cached = await _store.loadCategories();
      if (cached.isNotEmpty) return cached;
      rethrow;
    }
  }

  /// Télécharge TOUS les tickets de l'utilisateur (jusqu'à 500) et les catégories, pour le mode hors ligne.
  Future<void> refreshCache() async {
    if (_refreshing || _api.user == null) return;
    _refreshing = true;
    try {
      final all = <Ticket>[];
      var page = 1;
      while (true) {
        final r = await _api.tickets(page: page, perPage: 100, sort: 'created_at', order: 'desc');
        all.addAll(r.items);
        if (page >= r.totalPages || all.length >= LocalStore.maxTickets) break;
        page++;
      }
      await _store.saveTickets(all);
      await categories();
      _lastRefresh = DateTime.now();
    } on ApiException {
      // Pas grave : on réessaiera au prochain chargement
    } finally {
      _refreshing = false;
    }
  }

  // ---------- Écriture avec file d'attente ----------
  Future<SubmitResult> submitTicket({
    required String titre,
    required String description,
    required Category categorie,
    required String priorite,
    String? dateLimite,
    List<File> photos = const [],
  }) async {
    final ref = _sync.newRef();
    if (_sync.online) {
      try {
        await _api.createTicket(
          titre: titre,
          description: description,
          categorieId: categorie.id,
          priorite: priorite,
          dateLimite: dateLimite,
          photos: photos,
          clientRef: ref,
        );
        return const SubmitResult(queued: false);
      } on ApiException catch (e) {
        if (!e.network) rethrow; // refus du serveur (validation…) : on l'affiche
        // Le serveur a pu recevoir la demande sans que nous ayons la réponse : même « ref » = pas de doublon.
      }
    }
    await _sync.enqueueTicket(
      ref: ref,
      titre: titre,
      description: description,
      categorieId: categorie.id,
      categorie: categorie.nom,
      priorite: priorite,
      dateLimite: dateLimite,
      photos: photos,
    );
    return const SubmitResult(queued: true);
  }

  Future<SubmitResult> submitComment(int ticketId, String contenu) async {
    final ref = _sync.newRef();
    if (_sync.online) {
      try {
        await _api.addComment(ticketId, contenu, clientRef: ref);
        return const SubmitResult(queued: false);
      } on ApiException catch (e) {
        if (!e.network) rethrow;
      }
    }
    await _sync.enqueueComment(ref: ref, ticketId: ticketId, contenu: contenu);
    return const SubmitResult(queued: true);
  }

  /// Commentaires de ce ticket écrits hors ligne et pas encore envoyés.
  List<Comment> pendingComments(int ticketId) {
    final me = _api.user;
    final out = <Comment>[];
    for (final i in _sync.items) {
      if (i.type == 'comment' && i.data['ticket_id'] == ticketId) {
        out.add(Comment(
          id: -1,
          contenu: i.data['contenu'] as String,
          auteur: me?.nom ?? 'Moi',
          roleAuteur: me?.role ?? 'employe',
          createdAt: i.createdAt,
          pending: true,
        ));
      }
    }
    return out;
  }

  // ---------- Hors ligne : filtres, tri et pages calculés sur le téléphone ----------
  List<Ticket> _pendingTickets(String q, String statut, bool enRetard) {
    if (statut.isNotEmpty && statut != 'ouvert') return []; // un ticket en attente est « ouvert »
    if (enRetard) return [];
    final out = <Ticket>[];
    for (final i in _sync.items.where((i) => i.isTicket).toList().reversed) {
      final d = i.data;
      final t = Ticket(
        id: -(i.ref.hashCode.abs() % 1000000000) - 1, // identifiant local négatif, jamais confondu avec un vrai
        titre: d['titre'] as String,
        description: d['description'] as String,
        statut: 'ouvert',
        priorite: d['priorite'] as String,
        categorieId: d['categorie_id'] as int,
        categorie: d['categorie'] as String,
        technicien: null,
        dateLimite: d['date_limite'] as String?,
        enRetard: false,
        photoUrl: null,
        nbPhotos: i.photoPaths.length,
        nonLus: 0,
        createdAt: i.createdAt,
        nbCommentaires: 0,
        localRef: i.ref,
      );
      if (_matchesQuery(t, q)) out.add(t);
    }
    return out;
  }

  bool _matchesQuery(Ticket t, String q) {
    final s = q.trim().toLowerCase();
    if (s.isEmpty) return true;
    if (t.titre.toLowerCase().contains(s) || t.description.toLowerCase().contains(s)) return true;
    final m = RegExp(r'^#?(\d{1,9})$').firstMatch(s);
    return m != null && int.parse(m.group(1)!) == t.id;
  }

  bool _isLate(Ticket t) =>
      t.dateLimite != null &&
      t.dateLimite!.compareTo(apiDay(DateTime.now())) < 0 &&
      (t.statut == 'ouvert' || t.statut == 'en_cours');

  Future<TicketPage> _offlinePage({
    required int page,
    required int perPage,
    required String q,
    required String statut,
    required bool enRetard,
    required String sort,
    required String order,
  }) async {
    final all = await _store.loadTickets();
    final list = all.where((t) {
      if (statut.isNotEmpty && t.statut != statut) return false;
      if (enRetard && !_isLate(t)) return false;
      return _matchesQuery(t, q);
    }).toList();

    int rankPrio(String p) => p == 'haute' ? 3 : (p == 'normale' ? 2 : 1);
    int cmp(Ticket a, Ticket b) {
      switch (sort) {
        case 'priorite':
          return rankPrio(a.priorite).compareTo(rankPrio(b.priorite));
        case 'titre':
          return a.titre.toLowerCase().compareTo(b.titre.toLowerCase());
        case 'date_limite':
          // sans échéance : toujours en dernier, quel que soit le sens
          if (a.dateLimite == null && b.dateLimite == null) return 0;
          if (a.dateLimite == null) return 1;
          if (b.dateLimite == null) return -1;
          return a.dateLimite!.compareTo(b.dateLimite!);
        default:
          return a.createdAt.compareTo(b.createdAt);
      }
    }

    final desc = order == 'desc';
    list.sort((a, b) {
      if (sort == 'date_limite' && (a.dateLimite == null || b.dateLimite == null)) return cmp(a, b);
      final c = cmp(a, b);
      return desc ? -c : c;
    });

    final start = (page - 1) * perPage;
    final slice = start >= list.length ? <Ticket>[] : list.sublist(start, (start + perPage).clamp(0, list.length).toInt());
    final pend = page == 1 ? _pendingTickets(q, statut, enRetard) : <Ticket>[];
    final total = list.length + pend.length;
    return TicketPage(
      items: [...pend, ...slice],
      page: page,
      totalPages: (list.length / perPage).ceil().clamp(1, 100000).toInt(),
      total: total,
    );
  }
}
