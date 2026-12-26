<?php
// Détail : ticket + photos + commentaires + historique + droits. Marque les commentaires comme lus.
require_once __DIR__ . '/../bootstrap.php';
require_method('GET');
$user = require_auth();

$ticket = load_ticket((int) ($_GET['id'] ?? 0), $user);
$id = (int) $ticket['id'];

$st = db()->prepare(
    'SELECT cm.id, cm.contenu, cm.created_at, u.nom AS auteur, u.role AS role_auteur, cm.utilisateur_id
     FROM commentaire cm JOIN utilisateur u ON u.id = cm.utilisateur_id
     WHERE cm.ticket_id = ? ORDER BY cm.created_at ASC, cm.id ASC'
);
$st->execute([$id]);
$comments = $st->fetchAll();
foreach ($comments as &$c) {
    $c['id'] = (int) $c['id'];
    $c['utilisateur_id'] = (int) $c['utilisateur_id'];
}

mark_comments_read($id, (int) $user['id']);

$data = format_ticket($ticket);
$data['non_lus']      = 0;
$data['photos']       = ticket_photos($id);
$data['commentaires'] = $comments;
$data['historique']   = ticket_history($id);
$data['permissions']  = ticket_permissions($user, $ticket);
json_response($data);
