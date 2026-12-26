import 'dart:async';

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/api_service.dart';
import '../services/local_store.dart';
import '../services/repository.dart';
import '../services/sync_service.dart';
import '../utils.dart';
import '../widgets/server_dialog.dart';
import '../widgets/sync_banner.dart';
import 'create_ticket_screen.dart';
import 'login_screen.dart';
import 'profile_screen.dart';
import 'ticket_detail_screen.dart';

/// Une option de tri proposée dans le menu.
class SortOption {
  final String label;
  final String sort;
  final String order;
  const SortOption(this.label, this.sort, this.order);
}

const sortOptions = [
  SortOption('Plus récents', 'created_at', 'desc'),
  SortOption('Plus anciens', 'created_at', 'asc'),
  SortOption('Priorité (haute d\'abord)', 'priorite', 'desc'),
  SortOption('Échéance proche', 'date_limite', 'asc'),
  SortOption('Titre (A → Z)', 'titre', 'asc'),
];

/// Liste des tickets de l'employé : recherche, filtres, tri, défilement infini, actualisation automatique.
class TicketsScreen extends StatefulWidget {
  const TicketsScreen({super.key});

  @override
  State<TicketsScreen> createState() => _TicketsScreenState();
}

class _TicketsScreenState extends State<TicketsScreen> with WidgetsBindingObserver {
  static const int _perPage = 20;

  final List<Ticket> _items = [];
  final _scroll = ScrollController();
  final _searchCtrl = TextEditingController();

  int _page = 0; // dernière page chargée
  int _totalPages = 1;
  int _total = 0;
  bool _loading = false;
  bool _initial = true;
  bool _loadingMore = false;
  String? _error;

  String _q = '';
  String _statut = '';
  bool _retard = false;
  SortOption _sort = sortOptions[0];

  Timer? _debounce;
  Timer? _autoRefresh;
  bool _foreground = true;
  int _seenVersion = 0; // dernière version des données synchronisées déjà affichée

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(_onScroll);
    // Mode hors ligne : charge la file d'attente et lance la synchronisation automatique
    SyncService.instance.start();
    _seenVersion = SyncService.instance.dataVersion;
    SyncService.instance.addListener(_onSyncChanged);
    _load();
    // Actualisation automatique toutes les 20 s (seulement si l'écran est visible)
    _autoRefresh = Timer.periodic(const Duration(seconds: 20), (_) {
      if (_foreground && mounted && ModalRoute.of(context)?.isCurrent == true) _load(silent: true);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SyncService.instance.removeListener(_onSyncChanged);
    _debounce?.cancel();
    _autoRefresh?.cancel();
    _scroll.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground && mounted) _load(silent: true);
  }

  /// La synchronisation vient d'envoyer des éléments (ou la connexion est revenue) : on recharge la liste.
  void _onSyncChanged() {
    final v = SyncService.instance.dataVersion;
    if (v != _seenVersion) {
      _seenVersion = v;
      Repository.instance.refreshCache();
      if (mounted) _load(silent: true);
    } else if (mounted) {
      setState(() {}); // l'état (hors ligne, en attente…) a changé : on redessine les cartes
    }
  }

  void _onScroll() {
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) _loadMore();
  }

  /// Recharge depuis le début. silent = true : on garde la liste affichée pendant le chargement
  /// (et on recharge autant de tickets que ceux déjà affichés, pour ne pas perdre sa place).
  Future<void> _load({bool silent = false}) async {
    if (_loading) return;
    _loading = true;
    final keep = ((_items.length / _perPage).ceil() * _perPage).clamp(_perPage, 100).toInt();
    final perPage = silent ? keep : _perPage;
    if (!silent) {
      setState(() {
        _initial = true;
        _error = null;
      });
    }
    try {
      final r = await Repository.instance.tickets(
        page: 1,
        perPage: perPage,
        q: _q,
        statut: _statut,
        enRetard: _retard,
        sort: _sort.sort,
        order: _sort.order,
      );
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(r.items);
        _page = perPage ~/ _perPage; // 1 en chargement normal
        _totalPages = (r.total / _perPage).ceil().clamp(1, 100000).toInt();
        _total = r.total;
        _error = null;
        _initial = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (!silent || _items.isEmpty) {
        setState(() {
          _error = e.message;
          _initial = false;
        });
      }
    } finally {
      _loading = false;
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || _page >= _totalPages || _initial) return;
    setState(() => _loadingMore = true);
    try {
      final r = await Repository.instance.tickets(
        page: _page + 1,
        perPage: _perPage,
        q: _q,
        statut: _statut,
        enRetard: _retard,
        sort: _sort.sort,
        order: _sort.order,
      );
      if (!mounted) return;
      setState(() {
        final known = _items.map((t) => t.id).toSet();
        _items.addAll(r.items.where((t) => !known.contains(t.id)));
        _page = r.page;
        _total = r.total;
      });
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _onSearchChanged(String v) {
    _debounce?.cancel();
    // Petit délai : on ne lance la recherche que quand l'utilisateur a fini de taper
    _debounce = Timer(const Duration(milliseconds: 400), () {
      _q = v;
      _load();
    });
  }

  void _setStatut(String s) {
    _statut = s;
    _load();
  }

  Future<void> _openProfile() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProfileScreen()));
    if (mounted) setState(() {}); // le nom a pu changer
  }

  Future<void> _logout() async {
    if (!await confirmLogout(context)) return;
    await ApiService.instance.logout();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const LoginScreen()));
  }

  Widget _filters() {
    const statuts = ['', 'ouvert', 'en_cours', 'resolu', 'ferme'];
    return SizedBox(
      height: 46,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          for (final s in statuts)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(s.isEmpty ? 'Tous' : statutLabels[s]!),
                selected: _statut == s,
                onSelected: (_) => _setStatut(s),
              ),
            ),
          FilterChip(
            avatar: const Icon(Icons.warning_amber, size: 18),
            label: const Text('En retard'),
            selected: _retard,
            onSelected: (v) {
              _retard = v;
              _load();
            },
          ),
        ],
      ),
    );
  }

  Widget _tile(Ticket t) {
    final subtitle = StringBuffer('${t.categorie} · ${formatDay(t.createdAt)}');
    if (t.technicien != null) subtitle.write(' · 🔧 ${t.technicien}');
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () async {
          if (t.pending) {
            // Ticket créé hors ligne : pas encore de page de suivi sur le serveur
            OutboxItem? item;
            for (final i in SyncService.instance.items) {
              if (i.ref == t.localRef) item = i;
            }
            await showPendingTicketDialog(context, item);
            if (mounted) _load(silent: true);
            return;
          }
          await Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => TicketDetailScreen(ticketId: t.id)));
          if (mounted) _load(silent: true);
        },
        // IntrinsicHeight : la bande de couleur prend la hauteur de la carte
        // (sans cela, « stretch » dans une liste défilante donne une hauteur infinie).
        child: IntrinsicHeight(
          child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Bande de couleur = priorité
            Container(width: 5, color: t.enRetard ? Colors.red.shade700 : prioriteColor(t.priorite)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(children: [
                  if (t.pending)
                    const CircleAvatar(radius: 28, child: Icon(Icons.cloud_upload_outlined))
                  else if (t.photoUrl != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(t.photoUrl!,
                          width: 56,
                          height: 56,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const SizedBox(
                              width: 56, height: 56, child: Icon(Icons.broken_image))),
                    )
                  else
                    const CircleAvatar(radius: 28, child: Icon(Icons.build)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${t.pending ? '⏳' : '#${t.id}'}  ${t.titre}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(subtitle.toString(),
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                      if (t.dateLimite != null)
                        Text(
                          '${t.enRetard ? '⚠ En retard · ' : 'Échéance : '}${formatDay(t.dateLimite!)}',
                          style: TextStyle(
                              fontSize: 12,
                              color: t.enRetard ? Colors.red.shade700 : null,
                              fontWeight: t.enRetard ? FontWeight.bold : FontWeight.normal),
                        ),
                    ]),
                  ),
                  Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                          color: t.pending ? Colors.blueGrey : statutColor(t.statut),
                          borderRadius: BorderRadius.circular(12)),
                      child: Text(t.pending ? 'En attente' : (statutLabels[t.statut] ?? t.statut),
                          style: const TextStyle(color: Colors.white, fontSize: 11)),
                    ),
                    const SizedBox(height: 6),
                    if (t.nbCommentaires > 0)
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.chat_bubble_outline, size: 14),
                        const SizedBox(width: 3),
                        Text('${t.nbCommentaires}', style: const TextStyle(fontSize: 12)),
                        if (t.nonLus > 0) ...[
                          const SizedBox(width: 6),
                          // Badge rouge : commentaires que vous n'avez pas encore lus
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(10)),
                            child: Text('${t.nonLus} nouv.',
                                style: const TextStyle(color: Colors.white, fontSize: 10)),
                          ),
                        ],
                      ]),
                  ]),
                ]),
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }

  Widget _body() {
    if (_initial) return const Center(child: CircularProgressIndicator());
    if (_error != null && _items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.wifi_off, size: 48),
            const SizedBox(height: 12),
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('Réessayer')),
          ]),
        ),
      );
    }
    if (_items.isEmpty) {
      final filtered = _q.isNotEmpty || _statut.isNotEmpty || _retard;
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(children: [
          const SizedBox(height: 120),
          Center(
            child: Text(
                filtered
                    ? 'Aucun ticket ne correspond à votre recherche.'
                    : 'Bonjour ${ApiService.instance.user?.nom ?? ''} 👋\nAucune panne signalée.\nAppuyez sur « Signaler ».',
                textAlign: TextAlign.center),
          ),
        ]),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 90),
        itemCount: _items.length + 1,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (_, i) {
          if (i < _items.length) return _tile(_items[i]);
          // Dernière ligne : indicateur de chargement ou compteur
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Center(
              child: _loadingMore
                  ? const CircularProgressIndicator()
                  : Text(_page >= _totalPages ? '$_total ticket(s)' : 'Faites défiler pour en voir plus',
                      style: const TextStyle(fontSize: 12)),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mes pannes'),
        actions: [
          PopupMenuButton<SortOption>(
            icon: const Icon(Icons.sort),
            tooltip: 'Trier',
            onSelected: (o) {
              _sort = o;
              _load();
            },
            itemBuilder: (_) => [
              for (final o in sortOptions)
                CheckedPopupMenuItem<SortOption>(value: o, checked: o == _sort, child: Text(o.label)),
            ],
          ),
          IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Actualiser',
              onPressed: () {
                SyncService.instance.sync();
                _load();
              }),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'profil') {
                _openProfile();
              } else if (v == 'serveur') {
                showServerDialog(context);
              } else {
                _logout();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'profil', child: Text('Mon profil')),
              PopupMenuItem(value: 'serveur', child: Text('Adresse du serveur')),
              PopupMenuItem(value: 'logout', child: Text('Se déconnecter')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add_a_photo),
        label: const Text('Signaler'),
        onPressed: () async {
          final created = await Navigator.of(context)
              .push<bool>(MaterialPageRoute(builder: (_) => const CreateTicketScreen()));
          if (created == true) _load();
        },
      ),
      body: Column(children: [
        const SyncBanner(),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: TextField(
            controller: _searchCtrl,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Rechercher une panne…',
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              suffixIcon: _searchCtrl.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchCtrl.clear();
                        _q = '';
                        _load();
                        setState(() {});
                      }),
            ),
            onChanged: (v) {
              setState(() {});
              _onSearchChanged(v);
            },
          ),
        ),
        _filters(),
        const SizedBox(height: 6),
        Expanded(child: _body()),
      ]),
    );
  }
}
