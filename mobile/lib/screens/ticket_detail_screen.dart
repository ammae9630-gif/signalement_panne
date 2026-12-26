import 'dart:async';

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/api_service.dart';
import '../services/repository.dart';
import '../services/sync_service.dart';
import '../utils.dart';
import '../widgets/photo_picker.dart';
import 'create_ticket_screen.dart';
import 'photo_viewer_screen.dart';

/// Suivi d'un ticket : infos, photos, historique, échange de commentaires.
/// Actualisation automatique toutes les 15 secondes.
class TicketDetailScreen extends StatefulWidget {
  final int ticketId;
  const TicketDetailScreen({super.key, required this.ticketId});

  @override
  State<TicketDetailScreen> createState() => _TicketDetailScreenState();
}

class _TicketDetailScreenState extends State<TicketDetailScreen> {
  final _comment = TextEditingController();
  Ticket? _ticket;
  String? _error;
  bool _loading = true;
  bool _sending = false;
  bool _busy = false;
  Timer? _timer;
  int _seenVersion = 0;

  /// Synchronisation terminée : on recharge le ticket ; sinon on redessine (état hors ligne, commentaires en attente).
  void _onSyncChanged() {
    final v = SyncService.instance.dataVersion;
    if (v != _seenVersion) {
      _seenVersion = v;
      _load(silent: true);
    } else if (mounted) {
      setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    _seenVersion = SyncService.instance.dataVersion;
    SyncService.instance.addListener(_onSyncChanged);
    _load();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && !_busy && ModalRoute.of(context)?.isCurrent == true) _load(silent: true);
    });
  }

  @override
  void dispose() {
    SyncService.instance.removeListener(_onSyncChanged);
    _timer?.cancel();
    _comment.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    try {
      final t = await Repository.instance.ticketDetail(widget.ticketId);
      if (!mounted) return;
      setState(() {
        _ticket = t;
        _error = null;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      // Pendant l'actualisation automatique, on garde ce qui est affiché
      if (silent && _ticket != null) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _send() async {
    final text = _comment.text.trim();
    if (text.isEmpty) return;
    setState(() => _sending = true);
    try {
      final res = await Repository.instance.submitComment(widget.ticketId, text);
      _comment.clear();
      if (res.queued && mounted) {
        showSnack(context, 'Hors ligne : commentaire enregistré, il sera envoyé automatiquement ✔');
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _edit() async {
    final changed = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => CreateTicketScreen(ticket: _ticket)));
    if (changed == true) _load();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer ce ticket ?'),
        content: const Text('Le ticket, ses photos et ses commentaires seront supprimés définitivement.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ApiService.instance.deleteTicket(widget.ticketId);
      if (!mounted) return;
      showSnack(context, 'Ticket supprimé');
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    }
  }

  Future<void> _addPhotos() async {
    final picked = await pickPhotos(context);
    if (picked.isEmpty || !mounted) return;
    setState(() => _busy = true);
    try {
      await ApiService.instance.addPhotos(widget.ticketId, picked);
      if (mounted) showSnack(context, 'Photo(s) ajoutée(s) ✔');
      await _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deletePhoto(TicketPhoto p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer cette photo ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ApiService.instance.deletePhoto(widget.ticketId, p.id);
      await _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    }
  }

  Widget _gallery(Ticket t) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Photos (${t.photos.length})', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      if (t.photos.isEmpty) const Text('Aucune photo.'),
      if (t.photos.isNotEmpty)
        SizedBox(
          height: 120,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: t.photos.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final p = t.photos[i];
              return Stack(children: [
                GestureDetector(
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => PhotoViewerScreen(photos: t.photos, initialIndex: i))),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(p.url,
                        width: 140,
                        height: 120,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            const SizedBox(width: 140, height: 120, child: Icon(Icons.broken_image))),
                  ),
                ),
                if (t.permissions.ajouterPhoto)
                  Positioned(
                    top: 4,
                    right: 4,
                    child: InkWell(
                      onTap: () => _deletePhoto(p),
                      child: const CircleAvatar(
                          radius: 13,
                          backgroundColor: Colors.black54,
                          child: Icon(Icons.close, size: 15, color: Colors.white)),
                    ),
                  ),
              ]);
            },
          ),
        ),
      if (t.permissions.ajouterPhoto && t.photos.length < 5)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: OutlinedButton.icon(
            onPressed: _busy ? null : _addPhotos,
            icon: const Icon(Icons.add_a_photo),
            label: const Text('Ajouter des photos'),
          ),
        ),
    ]);
  }

  Widget _history(Ticket t) {
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text('Historique (${t.historique.length})', style: Theme.of(context).textTheme.titleMedium),
      children: [
        for (final h in t.historique.reversed)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.history, size: 20),
            title: Text(h.texte),
            subtitle: Text('${h.auteur ?? 'Utilisateur supprimé'} · ${formatDateTime(h.createdAt)}'),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = _ticket;
    final pendingComments = t == null ? <Comment>[] : Repository.instance.pendingComments(t.id);
    return Scaffold(
      appBar: AppBar(
        title: Text(t != null ? 'Ticket #${t.id}' : 'Ticket'),
        actions: [
          if (t != null && (t.permissions.modifier || t.permissions.supprimer))
            PopupMenuButton<String>(
              onSelected: (v) => v == 'edit' ? _edit() : _delete(),
              itemBuilder: (_) => [
                if (t.permissions.modifier)
                  const PopupMenuItem(value: 'edit', child: Text('Modifier')),
                if (t.permissions.supprimer)
                  const PopupMenuItem(value: 'delete', child: Text('Supprimer')),
              ],
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : t == null
              ? Center(
                  child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(_error ?? 'Erreur', textAlign: TextAlign.center)))
              : Column(
                  children: [
                    if (!SyncService.instance.online)
                      Container(
                        width: double.infinity,
                        color: Colors.blueGrey.shade700,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        child: const Text('Hors ligne · informations enregistrées sur le téléphone',
                            style: TextStyle(color: Colors.white, fontSize: 12.5)),
                      ),
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: _load,
                        child: ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            Text(t.titre,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                            Wrap(spacing: 8, runSpacing: 4, children: [
                              Chip(
                                label: Text(statutLabels[t.statut] ?? t.statut,
                                    style: const TextStyle(color: Colors.white)),
                                backgroundColor: statutColor(t.statut),
                              ),
                              Chip(label: Text(t.categorie)),
                              Chip(
                                avatar: CircleAvatar(backgroundColor: prioriteColor(t.priorite), radius: 6),
                                label: Text('Priorité : ${prioriteLabels[t.priorite] ?? t.priorite}'),
                              ),
                              if (t.dateLimite != null)
                                Chip(
                                  avatar: Icon(t.enRetard ? Icons.warning_amber : Icons.event,
                                      size: 18, color: t.enRetard ? Colors.red.shade700 : null),
                                  label: Text('${t.enRetard ? 'En retard · ' : 'Échéance : '}${formatDay(t.dateLimite!)}',
                                      style: TextStyle(color: t.enRetard ? Colors.red.shade700 : null)),
                                ),
                            ]),
                            const SizedBox(height: 8),
                            Text(
                                t.technicien != null
                                    ? '🔧 Pris en charge par ${t.technicien}'
                                    : 'Pas encore assigné à un technicien',
                                style: const TextStyle(fontSize: 13)),
                            const SizedBox(height: 12),
                            Text(t.description),
                            const SizedBox(height: 16),
                            _gallery(t),
                            const SizedBox(height: 8),
                            _history(t),
                            const Divider(height: 24),
                            Text('Commentaires (${t.commentaires.length})',
                                style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: 8),
                            if (t.commentaires.isEmpty && pendingComments.isEmpty)
                              const Text('Aucun commentaire pour le moment.'),
                            ...[...t.commentaires, ...pendingComments].map((c) {
                              final staff = c.roleAuteur != 'employe';
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: staff ? Colors.amber.withAlpha(50) : Colors.grey.withAlpha(50),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('${c.auteur}${staff ? ' (${roleLabels[c.roleAuteur] ?? c.roleAuteur})' : ''} · ${formatDateTime(c.createdAt)}${c.pending ? " · ⏳ en attente d'envoi" : ''}',
                                        style: const TextStyle(fontSize: 12)),
                                    const SizedBox(height: 2),
                                    Text(c.contenu),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ),
                    if (t.permissions.commenter)
                      SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                          child: Row(children: [
                            Expanded(
                              child: TextField(
                                controller: _comment,
                                decoration: const InputDecoration(hintText: 'Répondre…', isDense: true),
                                textInputAction: TextInputAction.send,
                                onSubmitted: (_) => _send(),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.filled(
                              onPressed: _sending ? null : _send,
                              icon: const Icon(Icons.send),
                            ),
                          ]),
                        ),
                      ),
                  ],
                ),
    );
  }
}
