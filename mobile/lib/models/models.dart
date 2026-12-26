// Modèles : transforment le JSON de l'API en objets Dart typés.

const statutLabels = {
  'ouvert': 'Ouvert',
  'en_cours': 'En cours',
  'resolu': 'Résolu',
  'ferme': 'Fermé',
};

const prioriteLabels = {
  'basse': 'Basse',
  'normale': 'Normale',
  'haute': 'Haute',
};

const roleLabels = {
  'employe': 'Employé',
  'technicien': 'Technicien',
  'admin': 'Administrateur',
};

class AppUser {
  final int id;
  final String nom;
  final String email;
  final String role;

  AppUser({required this.id, required this.nom, required this.email, required this.role});

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'] as int,
        nom: j['nom'] as String,
        email: j['email'] as String,
        role: j['role'] as String,
      );

  Map<String, dynamic> toJson() => {'id': id, 'nom': nom, 'email': email, 'role': role};
}

class Category {
  final int id;
  final String nom;

  Category({required this.id, required this.nom});

  factory Category.fromJson(Map<String, dynamic> j) =>
      Category(id: j['id'] as int, nom: j['nom'] as String);

  Map<String, dynamic> toJson() => {'id': id, 'nom': nom};
}

class Comment {
  final int id;
  final String contenu;
  final String auteur;
  final String roleAuteur;
  final String createdAt;
  final bool pending; // true : écrit hors ligne, pas encore envoyé au serveur

  Comment({
    required this.id,
    required this.contenu,
    required this.auteur,
    required this.roleAuteur,
    required this.createdAt,
    this.pending = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'contenu': contenu,
        'auteur': auteur,
        'role_auteur': roleAuteur,
        'created_at': createdAt,
      };

  factory Comment.fromJson(Map<String, dynamic> j) => Comment(
        id: j['id'] as int,
        contenu: j['contenu'] as String,
        auteur: j['auteur'] as String,
        roleAuteur: j['role_auteur'] as String,
        createdAt: j['created_at'] as String,
      );
}

class TicketPhoto {
  final int id;
  final String url;

  TicketPhoto({required this.id, required this.url});

  factory TicketPhoto.fromJson(Map<String, dynamic> j) =>
      TicketPhoto(id: j['id'] as int, url: j['url'] as String);

  Map<String, dynamic> toJson() => {'id': id, 'url': url};
}

/// Une ligne du journal d'un ticket (changement de statut, assignation, modification…).
class HistoryEntry {
  final String type;
  final String? ancienne;
  final String? nouvelle;
  final String? auteur;
  final String createdAt;

  HistoryEntry({
    required this.type,
    required this.ancienne,
    required this.nouvelle,
    required this.auteur,
    required this.createdAt,
  });

  factory HistoryEntry.fromJson(Map<String, dynamic> j) => HistoryEntry(
        type: j['type_action'] as String,
        ancienne: j['ancienne_valeur'] as String?,
        nouvelle: j['nouvelle_valeur'] as String?,
        auteur: j['auteur'] as String?,
        createdAt: j['created_at'] as String,
      );

  Map<String, dynamic> toJson() => {
        'type_action': type,
        'ancienne_valeur': ancienne,
        'nouvelle_valeur': nouvelle,
        'auteur': auteur,
        'created_at': createdAt,
      };

  /// Texte lisible : « Statut : Ouvert → En cours »
  String get texte {
    String lab(String? v) => v == null ? '' : (statutLabels[v] ?? v);
    switch (type) {
      case 'creation':
        return 'Ticket créé';
      case 'statut':
        return 'Statut : ${lab(ancienne)} → ${lab(nouvelle)}';
      case 'assignation':
        if (nouvelle == null) return 'Désassigné';
        return 'Assigné à $nouvelle';
      case 'photo':
        return nouvelle ?? ancienne ?? 'Photo';
      default:
        if (ancienne != null && nouvelle != null) return '$ancienne → $nouvelle';
        return ancienne ?? nouvelle ?? 'Modification';
    }
  }
}

/// Ce que l'utilisateur peut faire sur un ticket (décidé par le serveur).
class Permissions {
  final bool modifier;
  final bool supprimer;
  final bool ajouterPhoto;
  final bool commenter;

  const Permissions({
    this.modifier = false,
    this.supprimer = false,
    this.ajouterPhoto = false,
    this.commenter = true,
  });

  factory Permissions.fromJson(Map<String, dynamic> j) => Permissions(
        modifier: j['modifier'] == true,
        supprimer: j['supprimer'] == true,
        ajouterPhoto: j['ajouter_photo'] == true,
        commenter: j['commenter'] == true,
      );

  Map<String, dynamic> toJson() => {
        'modifier': modifier,
        'supprimer': supprimer,
        'ajouter_photo': ajouterPhoto,
        'commenter': commenter,
      };
}

class Ticket {
  final int id;
  final String titre;
  final String description;
  final String statut;
  final String priorite;
  final int categorieId;
  final String categorie;
  final String? technicien;
  final String? dateLimite; // AAAA-MM-JJ
  final bool enRetard;
  final String? photoUrl;
  final int nbPhotos;
  final int nonLus;
  final String createdAt;
  final int nbCommentaires;
  final List<Comment> commentaires;
  final List<TicketPhoto> photos;
  final List<HistoryEntry> historique;
  final Permissions permissions;

  /// Non null : ticket créé hors ligne, encore dans la file d'attente d'envoi (référence locale).
  final String? localRef;
  bool get pending => localRef != null;

  Ticket({
    required this.id,
    required this.titre,
    required this.description,
    required this.statut,
    required this.priorite,
    required this.categorieId,
    required this.categorie,
    required this.technicien,
    required this.dateLimite,
    required this.enRetard,
    required this.photoUrl,
    required this.nbPhotos,
    required this.nonLus,
    required this.createdAt,
    required this.nbCommentaires,
    this.commentaires = const [],
    this.photos = const [],
    this.historique = const [],
    this.permissions = const Permissions(),
    this.localRef,
  });

  factory Ticket.fromJson(Map<String, dynamic> j) => Ticket(
        id: j['id'] as int,
        titre: j['titre'] as String,
        description: j['description'] as String,
        statut: j['statut'] as String,
        priorite: j['priorite'] as String,
        categorieId: j['categorie_id'] as int,
        categorie: j['categorie'] as String,
        technicien: j['technicien'] as String?,
        dateLimite: j['date_limite'] as String?,
        enRetard: j['en_retard'] == true,
        photoUrl: j['photo_url'] as String?,
        nbPhotos: (j['nb_photos'] ?? 0) as int,
        nonLus: (j['non_lus'] ?? 0) as int,
        createdAt: j['created_at'] as String,
        nbCommentaires: (j['nb_commentaires'] ?? 0) as int,
        commentaires: ((j['commentaires'] ?? []) as List)
            .map((c) => Comment.fromJson(c as Map<String, dynamic>))
            .toList(),
        photos: ((j['photos'] ?? []) as List)
            .map((p) => TicketPhoto.fromJson(p as Map<String, dynamic>))
            .toList(),
        historique: ((j['historique'] ?? []) as List)
            .map((h) => HistoryEntry.fromJson(h as Map<String, dynamic>))
            .toList(),
        permissions: j['permissions'] is Map<String, dynamic>
            ? Permissions.fromJson(j['permissions'] as Map<String, dynamic>)
            : const Permissions(),
      );

  /// Sert à enregistrer le ticket dans le cache du téléphone (même format que l'API).
  Map<String, dynamic> toJson() => {
        'id': id,
        'titre': titre,
        'description': description,
        'statut': statut,
        'priorite': priorite,
        'categorie_id': categorieId,
        'categorie': categorie,
        'technicien': technicien,
        'date_limite': dateLimite,
        'en_retard': enRetard,
        'photo_url': photoUrl,
        'nb_photos': nbPhotos,
        'non_lus': nonLus,
        'created_at': createdAt,
        'nb_commentaires': nbCommentaires,
        'commentaires': commentaires.map((c) => c.toJson()).toList(),
        'photos': photos.map((p) => p.toJson()).toList(),
        'historique': historique.map((h) => h.toJson()).toList(),
        'permissions': permissions.toJson(),
      };
}

/// Une page de résultats (pagination côté serveur).
class TicketPage {
  final List<Ticket> items;
  final int page;
  final int totalPages;
  final int total;

  TicketPage({required this.items, required this.page, required this.totalPages, required this.total});
}

/// Un appareil connecté au compte.
class DeviceSession {
  final int id;
  final String appareil;
  final String derniereActivite;
  final bool courante;

  DeviceSession({
    required this.id,
    required this.appareil,
    required this.derniereActivite,
    required this.courante,
  });

  factory DeviceSession.fromJson(Map<String, dynamic> j) => DeviceSession(
        id: j['id'] as int,
        appareil: j['appareil'] as String,
        derniereActivite: j['derniere_activite'] as String,
        courante: j['courante'] == true,
      );
}
