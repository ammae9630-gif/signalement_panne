# 🔧 Diag-Sol (signalement de pannes)

Application complète : **API PHP** + **site web technicien** + **application mobile Flutter employé**.

| Partie | Dossier | Rôle |
|---|---|---|
| Base de données | `database/` | `schema.sql` (9 tables), `seed.sql` (démo), `migration_v2.sql` (mise à jour d'une v1) |
| API PHP | `api/` | Authentification (sessions multi-appareils), tickets, commentaires, administration, statistiques, photos multiples, export CSV |
| Web | `web/` | Technicien/admin : filtres, tri, pagination, assignation, statuts, commentaires, graphiques, administration |
| Mobile | `mobile/` | Employé : signaler (plusieurs photos), rechercher, modifier, suivre, répondre, profil |
| Documentation | `docs/` | `GUIDE.md` (installation), `MISE_A_JOUR_V2.md` (nouveautés + migration), `MODE_HORS_LIGNE.md` (V3 : mobile hors ligne), `MCD.md`, collection Postman |

➡️ **Commencez par [`docs/GUIDE.md`](docs/GUIDE.md).**

## Démarrage rapide (5 minutes)

1. Copier le dossier du projet dans `htdocs/` de XAMPP, démarrer **Apache** et **MySQL**.
2. phpMyAdmin → importer `database/schema.sql` puis `database/seed.sql`.
3. Ouvrir `http://localhost/diag-sol/web/` → connexion `tech@demo.com` / `Tech1234!`.
4. Mobile : voir le guide (section « Application Flutter »).

## Comptes de démonstration

| Rôle | Email | Mot de passe |
|---|---|---|
| Technicien | tech@demo.com | Tech1234! |
| Employé | employe@demo.com | Employe1234! |
| Employé | awa@demo.com, fatou@demo.com | Employe1234! |
| Technicien | tech2@demo.com | Tech1234! |
| Administrateur | admin@demo.com | Admin1234! |

Code pour créer un compte technicien : `TECH2026` (modifiable dans `api/config/config.php`).
