import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/api_service.dart';
import '../utils.dart';
import '../widgets/sync_banner.dart';
import 'login_screen.dart';

/// Profil : modifier ses informations, changer le mot de passe, voir ses appareils connectés.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _infoKey = GlobalKey<FormState>();
  final _passKey = GlobalKey<FormState>();
  final _nom = TextEditingController();
  final _email = TextEditingController();
  final _old = TextEditingController();
  final _new1 = TextEditingController();
  final _new2 = TextEditingController();

  List<DeviceSession> _sessions = [];
  bool _savingInfo = false;
  bool _savingPass = false;
  String? _infoMsg;
  String? _infoErr;
  String? _passMsg;
  String? _passErr;

  @override
  void initState() {
    super.initState();
    final u = ApiService.instance.user;
    _nom.text = u?.nom ?? '';
    _email.text = u?.email ?? '';
    _loadSessions();
  }

  @override
  void dispose() {
    _nom.dispose();
    _email.dispose();
    _old.dispose();
    _new1.dispose();
    _new2.dispose();
    super.dispose();
  }

  Future<void> _loadSessions() async {
    try {
      final s = await ApiService.instance.sessions();
      if (mounted) setState(() => _sessions = s);
    } on ApiException {
      // non bloquant
    }
  }

  Future<void> _saveInfo() async {
    if (!_infoKey.currentState!.validate()) return;
    setState(() {
      _savingInfo = true;
      _infoMsg = null;
      _infoErr = null;
    });
    try {
      await ApiService.instance.updateProfile(_nom.text.trim(), _email.text.trim().toLowerCase());
      if (mounted) setState(() => _infoMsg = 'Profil enregistré ✔');
    } on ApiException catch (e) {
      if (mounted) setState(() => _infoErr = e.message);
    } finally {
      if (mounted) setState(() => _savingInfo = false);
    }
  }

  Future<void> _savePass() async {
    if (!_passKey.currentState!.validate()) return;
    setState(() {
      _savingPass = true;
      _passMsg = null;
      _passErr = null;
    });
    try {
      await ApiService.instance.changePassword(_old.text, _new1.text);
      _old.clear();
      _new1.clear();
      _new2.clear();
      if (mounted) setState(() => _passMsg = 'Mot de passe modifié ✔ (les autres appareils sont déconnectés)');
      _loadSessions();
    } on ApiException catch (e) {
      if (mounted) setState(() => _passErr = e.message);
    } finally {
      if (mounted) setState(() => _savingPass = false);
    }
  }

  Future<void> _logout({bool all = false}) async {
    if (!await confirmLogout(context)) return;
    await ApiService.instance.logout(allDevices: all);
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()), (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final u = ApiService.instance.user;
    return Scaffold(
      appBar: AppBar(title: const Text('Mon profil')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Rôle : ${roleLabels[u?.role] ?? u?.role ?? ''}'),
          const SizedBox(height: 12),
          Form(
            key: _infoKey,
            child: Column(children: [
              TextFormField(
                controller: _nom,
                decoration: const InputDecoration(labelText: 'Nom'),
                validator: (v) => (v == null || v.trim().length < 2) ? 'Nom requis' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (v) => (v == null || !v.contains('@') || !v.contains('.')) ? 'Email invalide' : null,
              ),
              if (_infoErr != null) ...[const SizedBox(height: 8), errorBox(_infoErr!)],
              if (_infoMsg != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_infoMsg!)),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                    onPressed: _savingInfo ? null : _saveInfo, child: const Text('Enregistrer')),
              ),
            ]),
          ),
          const Divider(height: 36),
          Text('Changer le mot de passe', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Form(
            key: _passKey,
            child: Column(children: [
              TextFormField(
                controller: _old,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Mot de passe actuel'),
                validator: (v) => (v == null || v.isEmpty) ? 'Requis' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _new1,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Nouveau mot de passe (8 caractères min.)'),
                validator: (v) => (v == null || v.length < 8) ? '8 caractères minimum' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _new2,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Confirmer le nouveau mot de passe'),
                validator: (v) => v != _new1.text ? 'Ne correspond pas' : null,
              ),
              if (_passErr != null) ...[const SizedBox(height: 8), errorBox(_passErr!)],
              if (_passMsg != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_passMsg!)),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                    onPressed: _savingPass ? null : _savePass, child: const Text('Changer')),
              ),
            ]),
          ),
          const Divider(height: 36),
          Text('Appareils connectés', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          for (final s in _sessions)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.devices),
              title: Text('${s.appareil}${s.courante ? '  (cet appareil)' : ''}'),
              subtitle: Text('Dernière activité : ${formatDateTime(s.derniereActivite)}'),
            ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _logout(),
            icon: const Icon(Icons.logout),
            label: const Text('Se déconnecter'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => _logout(all: true),
            child: const Text('Me déconnecter de tous les appareils'),
          ),
        ],
      ),
    );
  }
}
