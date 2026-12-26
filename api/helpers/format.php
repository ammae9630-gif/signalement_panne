<?php
// Lecture d'un ticket, mise en forme JSON, droits sur un ticket.

// Requête de base réutilisée par la liste, le détail et l'export.
// $meId est l'utilisateur connecté : il sert à compter SES commentaires non lus.
// (C'est un entier issu de la base, converti en int : il est inséré sans risque d'injection.)
function ticket_select(int $meId): string
{
    $me = (int) $meId;
    return "SELECT t.id, t.titre, t.description, t.statut, t.priorite, t.date_limite,
        t.utilisateur_id, t.categorie_id, t.technicien_id, t.created_at, t.updated_at, t.resolu_at,
        c.nom AS categorie, u.nom AS auteur, tech.nom AS technicien,
        (SELECT COUNT(*) FROM commentaire cm WHERE cm.ticket_id = t.id) AS nb_commentaires,
        (SELECT COUNT(*) FROM commentaire cm
           WHERE cm.ticket_id = t.id AND cm.utilisateur_id <> $me
             AND cm.id > COALESCE((SELECT l.dernier_commentaire_id FROM commentaire_lu l
                                   WHERE l.ticket_id = t.id AND l.utilisateur_id = $me), 0)) AS non_lus,
        (SELECT COUNT(*) FROM ticket_photo p WHERE p.ticket_id = t.id) AS nb_photos,
        (SELECT p2.fichier FROM ticket_photo p2 WHERE p2.ticket_id = t.id ORDER BY p2.id LIMIT 1) AS photo_principale
    FROM ticket t
    JOIN categorie c   ON c.id = t.categorie_id
    JOIN utilisateur u ON u.id = t.utilisateur_id
    LEFT JOIN utilisateur tech ON tech.id = t.technicien_id";
}

function photo_url(string $fichier): string
{
    return api_base_url() . '/uploads/' . $fichier;
}

// Transforme une ligne SQL de ticket en objet prêt pour le JSON.
function format_ticket(array $t): array
{
    $t['photo_url'] = !empty($t['photo_principale']) ? photo_url($t['photo_principale']) : null;
    unset($t['photo_principale']);

    $t['en_retard'] = !empty($t['date_limite'])
        && $t['date_limite'] < date('Y-m-d')
        && in_array($t['statut'], ['ouvert', 'en_cours'], true);

    foreach (['id', 'utilisateur_id', 'categorie_id', 'nb_commentaires', 'non_lus', 'nb_photos'] as $k) {
        if (isset($t[$k])) {
            $t[$k] = (int) $t[$k];
        }
    }
    $t['technicien_id'] = $t['technicien_id'] !== null ? (int) $t['technicien_id'] : null;
    return $t;
}

// Toutes les photos d'un ticket : [{id, url}]
function ticket_photos(int $ticketId): array
{
    $st = db()->prepare('SELECT id, fichier FROM ticket_photo WHERE ticket_id = ? ORDER BY id');
    $st->execute([$ticketId]);
    $out = [];
    foreach ($st->fetchAll() as $r) {
        $out[] = ['id' => (int) $r['id'], 'url' => photo_url($r['fichier'])];
    }
    return $out;
}

// Ce que l'utilisateur a le droit de faire sur ce ticket (l'interface s'en sert pour afficher les boutons ;
// les endpoints, eux, revérifient toujours côté serveur).
function ticket_permissions(array $user, array $ticket): array
{
    $staff    = is_staff($user);
    $owner    = (int) $ticket['utilisateur_id'] === (int) $user['id'];
    $editable = $staff || ($owner && $ticket['statut'] === 'ouvert');
    return [
        'modifier'       => $editable,
        'supprimer'      => $editable,
        'ajouter_photo'  => $editable,
        'changer_statut' => $staff,
        'assigner'       => $staff,
        'commenter'      => $staff || $owner,
    ];
}

// Charge un ticket (ligne SQL brute) : 404 s'il n'existe pas, 403 si un employé veut le ticket d'un autre.
function load_ticket(int $id, array $user): array
{
    $st = db()->prepare(ticket_select((int) $user['id']) . ' WHERE t.id = ?');
    $st->execute([$id]);
    $ticket = $st->fetch();
    if (!$ticket) {
        json_error('Ticket introuvable', 404);
    }
    if (!is_staff($user) && (int) $ticket['utilisateur_id'] !== (int) $user['id']) {
        json_error('Accès refusé à ce ticket', 403);
    }
    return $ticket;
}

// Exige le droit de modifier le ticket (staff, ou employé propriétaire tant que le ticket est « ouvert »)
function require_can_edit(array $user, array $ticket): void
{
    if (!ticket_permissions($user, $ticket)['modifier']) {
        if (!is_staff($user) && $ticket['statut'] !== 'ouvert') {
            json_error("Ce ticket est déjà pris en charge : vous ne pouvez plus le modifier", 403);
        }
        json_error('Accès refusé', 403);
    }
}

// Marque tous les commentaires du ticket comme lus pour cet utilisateur
function mark_comments_read(int $ticketId, int $userId): void
{
    $st = db()->prepare('SELECT COALESCE(MAX(id), 0) FROM commentaire WHERE ticket_id = ?');
    $st->execute([$ticketId]);
    $max = (int) $st->fetchColumn();

    $st = db()->prepare('SELECT dernier_commentaire_id FROM commentaire_lu WHERE ticket_id = ? AND utilisateur_id = ?');
    $st->execute([$ticketId, $userId]);
    $current = $st->fetchColumn();

    if ($current === false) {
        db()->prepare('INSERT INTO commentaire_lu (ticket_id, utilisateur_id, dernier_commentaire_id) VALUES (?, ?, ?)')
            ->execute([$ticketId, $userId, $max]);
    } elseif ($max > (int) $current) {
        db()->prepare('UPDATE commentaire_lu SET dernier_commentaire_id = ? WHERE ticket_id = ? AND utilisateur_id = ?')
            ->execute([$max, $ticketId, $userId]);
    }
}
