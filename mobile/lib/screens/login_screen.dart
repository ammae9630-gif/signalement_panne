import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../widgets/server_dialog.dart';
import 'tickets_screen.dart';

class LoginScreen extends StatefulWidget {
  /// true quand on arrive ici parce que la session a expiré.
  final bool expired;
  const LoginScreen({super.key, this.expired = false});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nom = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _register = false;
  bool _loading = false;
  bool _hide = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.expired) _error = 'Votre session a expiré. Reconnectez-vous.';
  }

  @override
  void dispose() {
    _nom.dispose();
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ApiService.instance;
      final user = _register
          ? await api.register(_nom.text.trim(), _email.text.trim(), _pass.text)
          : await api.login(_email.text.trim(), _pass.text);
      if (user.role != 'employe') {
        await api.logout();
        throw ApiException("Cette application est réservée aux employés. Les techniciens utilisent le site web.");
      }
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const TicketsScreen()));
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.build_circle, size: 72, color: Color(0xFFE0A03C)),
                  const SizedBox(height: 8),
                  Text('Diag-Sol',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(_register ? 'Créer un compte employé' : 'Connexion employé',
                      textAlign: TextAlign.center),
                  const SizedBox(height: 24),
                  if (_register) ...[
                    TextFormField(
                      controller: _nom,
                      decoration: const InputDecoration(labelText: 'Nom complet'),
                      validator: (v) => (v == null || v.trim().length < 2) ? 'Nom requis' : null,
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                    validator: (v) =>
                        (v == null || !v.contains('@') || !v.contains('.')) ? 'Email invalide' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _pass,
                    obscureText: _hide,
                    decoration: InputDecoration(
                      labelText: 'Mot de passe',
                      suffixIcon: IconButton(
                        icon: Icon(_hide ? Icons.visibility : Icons.visibility_off),
                        onPressed: () => setState(() => _hide = !_hide),
                      ),
                    ),
                    validator: (v) => (v == null || v.isEmpty)
                        ? 'Mot de passe requis'
                        : (_register && v.length < 8 ? '8 caractères minimum' : null),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                          color: Colors.red.shade50, borderRadius: BorderRadius.circular(8)),
                      child: Text(_error!, style: TextStyle(color: Colors.red.shade900)),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _loading ? null : _submit,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: _loading
                          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(_register ? "S'inscrire" : 'Se connecter'),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      _register = !_register;
                      _error = null;
                    }),
                    child: Text(_register ? 'Déjà un compte ? Se connecter' : 'Pas de compte ? Créer un compte'),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      await showServerDialog(context);
                      if (mounted) setState(() {});
                    },
                    icon: const Icon(Icons.settings_ethernet, size: 18),
                    label: Text('Serveur : ${ApiService.instance.baseUrl}',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
