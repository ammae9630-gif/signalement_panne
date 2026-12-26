import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../models/models.dart';

/// Erreur lisible renvoyée par l'API (message affiché à l'utilisateur).
class ApiException implements Exception {
  final String message;

  /// true : le serveur n'a pas pu être joint (pas de réseau, serveur éteint, délai dépassé).
  /// C'est ce qui déclenche le mode hors ligne ; une erreur « normale » (422, 403…) n'est PAS réseau.
  final bool network;

  /// Code HTTP renvoyé par le serveur (null si pas de réponse).
  final int? status;

  ApiException(this.message, {this.network = false, this.status});
  @override
  String toString() => message;
}

/// Toute la communication avec l'API PHP passe par cette classe unique.
class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  static const String deviceName = 'Mobile Flutter';

  String? _token;
  AppUser? user;

  /// Adresse de l'API. Valeur de config.dart par défaut ; modifiable dans l'application
  /// (écran de connexion / menu) pour suivre l'adresse IP du PC sans recompiler.
  String _base = apiBase;
  String get baseUrl => _base;

  /// Accepte « 192.168.1.25 », « 192.168.1.25:8080 » ou une adresse complète ; retourne l'URL de l'API.
  static String normalizeBase(String input) {
    var s = input.trim();
    if (s.isEmpty) return apiBase;
    if (!s.startsWith('http://') && !s.startsWith('https://')) s = 'http://$s';
    while (s.endsWith('/')) {
      s = s.substring(0, s.length - 1);
    }
    final uri = Uri.parse(s);
    if (uri.host.isEmpty) throw ApiException('Adresse invalide.');
    if (uri.path.isEmpty || uri.path == '/') return '$s/diag-sol/api';
    if (s.endsWith('/diag-sol')) return '$s/api';
    return s;
  }

  Future<void> setBaseUrl(String input) async {
    _base = normalizeBase(input);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('api_base', _base);
  }

  /// Appelée quand le serveur répond « 401 » avec un jeton (session expirée ou révoquée).
  void Function()? onSessionExpired;

  /// Appelée après chaque appel : true = le serveur a répondu, false = injoignable (sert au mode hors ligne).
  void Function(bool reachable)? onReachability;

  /// Appelée juste avant l'effacement de la session (déconnexion) avec l'id de l'utilisateur.
  Future<void> Function(int userId)? onLogout;

  // ---------- Session ----------
  Future<bool> loadSession() async {
    final prefs = await SharedPreferences.getInstance();
    _base = prefs.getString('api_base') ?? apiBase;
    _token = prefs.getString('token');
    final u = prefs.getString('user');
    if (_token == null || u == null) return false;
    user = AppUser.fromJson(jsonDecode(u) as Map<String, dynamic>);
    return true;
  }

  Future<void> _saveSession(String token, AppUser u) async {
    _token = token;
    user = u;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', token);
    await prefs.setString('user', jsonEncode(u.toJson()));
  }

  Future<void> _clearSession() async {
    _token = null;
    user = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
    await prefs.remove('user');
  }

  /// Vraie déconnexion : on invalide d'abord le jeton CÔTÉ SERVEUR, puis on efface le téléphone.
  Future<void> logout({bool allDevices = false}) async {
    try {
      await http
          .post(
            _uri('/auth/logout.php'),
            headers: {..._headers, 'Content-Type': 'application/json'},
            body: jsonEncode({'tous': allDevices}),
          )
          .timeout(const Duration(seconds: 8));
    } catch (_) {
      // Hors ligne : on se déconnecte quand même sur le téléphone.
    }
    final uid = user?.id;
    if (uid != null && onLogout != null) await onLogout!(uid);
    await _clearSession();
  }

  // ---------- Outils internes ----------
  Map<String, String> get _headers => {
        'Accept': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  Map<String, String> get _jsonHeaders => {..._headers, 'Content-Type': 'application/json'};

  /// Décode {success, data|message}. Retourne le JSON complet (data + meta).
  Map<String, dynamic> _decodeFull(http.Response res, bool expireOn401) {
    Map<String, dynamic> json;
    try {
      json = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw ApiException('Réponse invalide du serveur (code ${res.statusCode})', status: res.statusCode);
    }
    if (res.statusCode == 401 && expireOn401 && _token != null) {
      _clearSession();
      onSessionExpired?.call();
      throw ApiException('Session expirée. Reconnectez-vous.', status: 401);
    }
    if (res.statusCode >= 400 || json['success'] == false) {
      var msg = (json['message'] ?? 'Erreur ${res.statusCode}') as String;
      final errs = json['errors'];
      if (errs is Map && errs.isNotEmpty) {
        msg += '\n' + errs.values.map((e) => '• $e').join('\n');
      }
      throw ApiException(msg, status: res.statusCode);
    }
    return json;
  }

  /// [timeout] : délai maximum d'attente de la réponse. Court (10 s) pour une lecture, afin que
  /// le mode hors ligne prenne le relais vite quand le serveur est injoignable.
  Future<Map<String, dynamic>> _sendFull(Future<http.Response> Function() call,
      {bool expireOn401 = true, Duration timeout = const Duration(seconds: 10)}) async {
    final http.Response res;
    try {
      res = await call().timeout(timeout);
    } on SocketException {
      onReachability?.call(false);
      throw ApiException("Impossible de joindre le serveur. Vérifiez l'adresse de l'API et la connexion.",
          network: true);
    } on http.ClientException {
      onReachability?.call(false);
      throw ApiException("Impossible de joindre le serveur. Vérifiez l'adresse de l'API.", network: true);
    } on HttpException {
      onReachability?.call(false);
      throw ApiException('Erreur réseau.', network: true);
    } on FormatException {
      throw ApiException('Réponse invalide du serveur.');
    } on Exception {
      // TimeoutException et autres : le serveur n'a pas répondu à temps
      onReachability?.call(false);
      throw ApiException('Délai dépassé : le serveur ne répond pas.', network: true);
    }
    onReachability?.call(true); // une réponse HTTP, même une erreur 4xx, prouve que le serveur est joignable
    return _decodeFull(res, expireOn401);
  }

  Future<dynamic> _send(Future<http.Response> Function() call,
      {bool expireOn401 = true, Duration timeout = const Duration(seconds: 10)}) async {
    final json = await _sendFull(call, expireOn401: expireOn401, timeout: timeout);
    return json['data'];
  }

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('$_base$path').replace(queryParameters: query);

  Future<dynamic> _post(String path, Map<String, dynamic> body) =>
      _send(() => http.post(_uri(path), headers: _jsonHeaders, body: jsonEncode(body)));

  // ---------- Authentification ----------
  Future<AppUser> login(String email, String password) async {
    final data = await _send(
        () => http.post(
              _uri('/auth/login.php'),
              headers: _jsonHeaders,
              body: jsonEncode({'email': email, 'mot_de_passe': password, 'appareil': deviceName}),
            ),
        expireOn401: false);
    final u = AppUser.fromJson(data['user'] as Map<String, dynamic>);
    await _saveSession(data['token'] as String, u);
    return u;
  }

  Future<AppUser> register(String nom, String email, String password) async {
    final data = await _send(
        () => http.post(
              _uri('/auth/register.php'),
              headers: _jsonHeaders,
              body: jsonEncode(
                  {'nom': nom, 'email': email, 'mot_de_passe': password, 'appareil': deviceName}),
            ),
        expireOn401: false);
    final u = AppUser.fromJson(data['user'] as Map<String, dynamic>);
    await _saveSession(data['token'] as String, u);
    return u;
  }

  Future<AppUser> updateProfile(String nom, String email) async {
    final data = await _post('/auth/update_profile.php', {'nom': nom, 'email': email});
    final u = AppUser.fromJson(data as Map<String, dynamic>);
    if (_token != null) await _saveSession(_token!, u);
    return u;
  }

  Future<void> changePassword(String ancien, String nouveau) async {
    await _post('/auth/change_password.php', {'ancien': ancien, 'nouveau': nouveau});
  }

  Future<List<DeviceSession>> sessions() async {
    final data = await _send(() => http.get(_uri('/auth/sessions.php'), headers: _headers));
    return (data as List).map((s) => DeviceSession.fromJson(s as Map<String, dynamic>)).toList();
  }

  // ---------- Catégories / tickets ----------
  Future<List<Category>> categories() async {
    final data = await _send(() => http.get(_uri('/categories/list.php'), headers: _headers));
    return (data as List).map((c) => Category.fromJson(c as Map<String, dynamic>)).toList();
  }

  /// Liste paginée, filtrée et triée par le serveur.
  Future<TicketPage> tickets({
    int page = 1,
    int perPage = 20,
    String q = '',
    String statut = '',
    bool enRetard = false,
    String sort = 'created_at',
    String order = 'desc',
  }) async {
    final query = <String, String>{
      'page': '$page',
      'per_page': '$perPage',
      'sort': sort,
      'order': order,
      if (q.trim().isNotEmpty) 'q': q.trim(),
      if (statut.isNotEmpty) 'statut': statut,
      if (enRetard) 'en_retard': '1',
    };
    final json = await _sendFull(
        () => http.get(_uri('/tickets/list.php', query), headers: _headers),
        expireOn401: true);
    final meta = json['meta'];
    if (meta is! Map<String, dynamic>) {
      // Une API en version 1 renvoie la liste sans « meta » (pas de pagination).
      throw ApiException(
          "Le serveur n'est pas à jour (API version 1). Copiez le nouveau dossier api dans htdocs "
          'et importez database/migration_v2.sql, puis reconnectez-vous.');
    }
    return TicketPage(
      items: (json['data'] as List).map((t) => Ticket.fromJson(t as Map<String, dynamic>)).toList(),
      page: meta['page'] as int,
      totalPages: meta['total_pages'] as int,
      total: meta['total'] as int,
    );
  }

  Future<Ticket> ticketDetail(int id) async {
    final data = await _send(
        () => http.get(_uri('/tickets/detail.php', {'id': '$id'}), headers: _headers));
    return Ticket.fromJson(data as Map<String, dynamic>);
  }

  /// Création d'un ticket AVEC plusieurs photos : requête multipart (champs texte + fichiers « photos[] »).
  Future<Ticket> createTicket({
    required String titre,
    required String description,
    required int categorieId,
    required String priorite,
    String? dateLimite,
    List<File> photos = const [],
    String? clientRef,
  }) async {
    final data = await _send(timeout: const Duration(seconds: 90), () async {
      final req = http.MultipartRequest('POST', _uri('/tickets/create.php'))
        ..headers.addAll(_headers)
        ..fields['titre'] = titre
        ..fields['description'] = description
        ..fields['categorie_id'] = '$categorieId'
        ..fields['priorite'] = priorite;
      if (dateLimite != null) req.fields['date_limite'] = dateLimite;
      // Identifiant unique : si l'envoi est rejoué après une coupure, le serveur ne crée pas de doublon
      if (clientRef != null) req.fields['client_ref'] = clientRef;
      for (final p in photos) {
        req.files.add(await http.MultipartFile.fromPath('photos[]', p.path));
      }
      final streamed = await req.send();
      return http.Response.fromStream(streamed);
    });
    return Ticket.fromJson(data as Map<String, dynamic>);
  }

  /// Modification (titre, description, catégorie, priorité, date limite). dateLimite vide = on la retire.
  Future<void> updateTicket({
    required int id,
    required String titre,
    required String description,
    required int categorieId,
    required String priorite,
    required String dateLimite,
  }) async {
    await _post('/tickets/update.php', {
      'id': id,
      'titre': titre,
      'description': description,
      'categorie_id': categorieId,
      'priorite': priorite,
      'date_limite': dateLimite,
    });
  }

  Future<void> deleteTicket(int id) async {
    await _post('/tickets/delete.php', {'id': id});
  }

  Future<void> addPhotos(int ticketId, List<File> photos) async {
    await _send(timeout: const Duration(seconds: 90), () async {
      final req = http.MultipartRequest('POST', _uri('/tickets/add_photos.php'))
        ..headers.addAll(_headers)
        ..fields['id'] = '$ticketId';
      for (final p in photos) {
        req.files.add(await http.MultipartFile.fromPath('photos[]', p.path));
      }
      final streamed = await req.send();
      return http.Response.fromStream(streamed);
    });
  }

  Future<void> deletePhoto(int ticketId, int photoId) async {
    await _post('/tickets/delete_photo.php', {'id': ticketId, 'photo_id': photoId});
  }

  Future<void> addComment(int ticketId, String contenu, {String? clientRef}) async {
    await _post('/comments/create.php', {
      'ticket_id': ticketId,
      'contenu': contenu,
      if (clientRef != null) 'client_ref': clientRef,
    });
  }
}
