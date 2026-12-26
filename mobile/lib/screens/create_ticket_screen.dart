import 'dart:io';

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/api_service.dart';
import '../services/repository.dart';
import '../services/sync_service.dart';
import '../utils.dart';
import '../widgets/photo_picker.dart';

/// Formulaire de signalement d'une panne (plusieurs photos possibles).
/// Si [ticket] est fourni, le même écran sert à MODIFIER ce ticket (les photos se gèrent dans le détail).
class CreateTicketScreen extends StatefulWidget {
  final Ticket? ticket;
  const CreateTicketScreen({super.key, this.ticket});

  @override
  State<CreateTicketScreen> createState() => _CreateTicketScreenState();
}

class _CreateTicketScreenState extends State<CreateTicketScreen> {
  static const int _maxPhotos = 5;

  final _formKey = GlobalKey<FormState>();
  final _titre = TextEditingController();
  final _desc = TextEditingController();

  List<Category> _cats = [];
  int? _catId;
  String _priorite = 'normale';
  DateTime? _dateLimite;
  final List<File> _photos = [];
  bool _loadingCats = true;
  bool _sending = false;
  String? _error;

  bool get _editing => widget.ticket != null;

  @override
  void initState() {
    super.initState();
    final t = widget.ticket;
    if (t != null) {
      _titre.text = t.titre;
      _desc.text = t.description;
      _catId = t.categorieId;
      _priorite = t.priorite;
      if (t.dateLimite != null) _dateLimite = DateTime.tryParse(t.dateLimite!);
    }
    _loadCategories();
  }

  @override
  void dispose() {
    _titre.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    try {
      final cats = await Repository.instance.categories();
      if (!mounted) return;
      setState(() {
        _cats = cats;
        _loadingCats = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loadingCats = false;
      });
    }
  }

  Future<void> _addPhotos() async {
    final picked = await pickPhotos(context);
    if (picked.isEmpty || !mounted) return;
    setState(() {
      _photos.addAll(picked);
      if (_photos.length > _maxPhotos) {
        _photos.removeRange(_maxPhotos, _photos.length);
        showSnack(context, '$_maxPhotos photos maximum : les suivantes ont été ignorées.');
      }
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _dateLimite ?? now.add(const Duration(days: 3)),
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
      helpText: 'Date limite souhaitée',
    );
    if (d != null) setState(() => _dateLimite = d);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    var queued = false;
    try {
      final api = ApiService.instance;
      if (_editing) {
        await api.updateTicket(
          id: widget.ticket!.id,
          titre: _titre.text.trim(),
          description: _desc.text.trim(),
          categorieId: _catId!,
          priorite: _priorite,
          dateLimite: _dateLimite == null ? '' : apiDay(_dateLimite!),
        );
      } else {
        // Envoie au serveur ; s'il est injoignable, enregistre sur le téléphone (envoi automatique plus tard)
        final res = await Repository.instance.submitTicket(
          titre: _titre.text.trim(),
          description: _desc.text.trim(),
          categorie: _cats.firstWhere((c) => c.id == _catId),
          priorite: _priorite,
          dateLimite: _dateLimite == null ? null : apiDay(_dateLimite!),
          photos: _photos,
        );
        queued = res.queued;
      }
      if (!mounted) return;
      showSnack(
          context,
          _editing
              ? 'Ticket modifié ✔'
              : (queued
                  ? 'Hors ligne : panne enregistrée sur le téléphone, elle sera envoyée automatiquement ✔'
                  : 'Panne signalée ✔'));
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _photoSection() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Photos (${_photos.length}/$_maxPhotos)', style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 8),
      if (_photos.isNotEmpty)
        SizedBox(
          height: 110,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _photos.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) => Stack(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.file(_photos[i], width: 110, height: 110, fit: BoxFit.cover),
              ),
              Positioned(
                top: 2,
                right: 2,
                child: InkWell(
                  onTap: () => setState(() => _photos.removeAt(i)),
                  child: const CircleAvatar(
                      radius: 12,
                      backgroundColor: Colors.black54,
                      child: Icon(Icons.close, size: 14, color: Colors.white)),
                ),
              ),
            ]),
          ),
        ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: _photos.length >= _maxPhotos ? null : _addPhotos,
        icon: const Icon(Icons.add_a_photo),
        label: Text(_photos.isEmpty ? 'Ajouter des photos' : 'Ajouter une autre photo'),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_editing ? 'Modifier le ticket #${widget.ticket!.id}' : 'Signaler une panne')),
      body: _loadingCats
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextFormField(
                    controller: _titre,
                    maxLength: 150,
                    decoration: const InputDecoration(labelText: 'Titre de la panne'),
                    validator: (v) => (v == null || v.trim().length < 3) ? '3 caractères minimum' : null,
                  ),
                  const SizedBox(height: 4),
                  DropdownButtonFormField<int>(
                    value: _catId,
                    decoration: const InputDecoration(labelText: 'Catégorie'),
                    items: _cats.map((c) => DropdownMenuItem(value: c.id, child: Text(c.nom))).toList(),
                    onChanged: (v) => setState(() => _catId = v),
                    validator: (v) => v == null ? 'Choisissez une catégorie' : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _priorite,
                    decoration: const InputDecoration(labelText: 'Priorité'),
                    items: prioriteLabels.entries
                        .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                        .toList(),
                    onChanged: (v) => setState(() => _priorite = v ?? 'normale'),
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: _pickDate,
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'Date limite (facultative)',
                        suffixIcon: _dateLimite == null
                            ? const Icon(Icons.calendar_today)
                            : IconButton(
                                icon: const Icon(Icons.clear),
                                tooltip: 'Retirer la date',
                                onPressed: () => setState(() => _dateLimite = null),
                              ),
                      ),
                      child: Text(_dateLimite == null ? 'Aucune' : formatDay(apiDay(_dateLimite!))),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _desc,
                    maxLines: 4,
                    decoration: const InputDecoration(labelText: 'Description', alignLabelWithHint: true),
                    validator: (v) => (v == null || v.trim().length < 5) ? '5 caractères minimum' : null,
                  ),
                  const SizedBox(height: 16),
                  if (!_editing) _photoSection(),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    errorBox(_error!),
                  ],
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _sending ? null : _submit,
                    icon: _sending
                        ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : Icon(_editing ? Icons.save : Icons.send),
                    label: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(_sending
                          ? 'Envoi…'
                          : (_editing
                              ? 'Enregistrer les modifications'
                              : (SyncService.instance.online
                                  ? 'Envoyer le signalement'
                                  : 'Enregistrer (envoi dès que possible)'))),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
