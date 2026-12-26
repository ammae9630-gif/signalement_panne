<?php
// Ajout d'un commentaire (staff : sur tout ticket ; employé : sur ses tickets).
require_once __DIR__ . '/../bootstrap.php';
require_method('POST');
$user = require_auth();

$in = json_input();
require_fields($in, ['ticket_id', 'contenu']);
$contenu = trim((string) $in['contenu']);
if (str_len($contenu) < 1 || str_len($contenu) > 2000) {
    json_error('Données invalides', 422, ['contenu' => 'Entre 1 et 2000 caractères']);
}
$ref = client_ref_param($in['client_ref'] ?? null);
$ticket = load_ticket((int) $in['ticket_id'], $user);   // 404 / 403 gérés ici
$tid = (int) $ticket['id'];

$id = false;
$status = 201;
if ($ref !== null) {
    // Synchronisation rejouée : le commentaire existe déjà, on ne le recrée pas.
    $st = db()->prepare('SELECT id FROM commentaire WHERE utilisateur_id = ? AND client_ref = ?');
    $st->execute([$user['id'], $ref]);
    $id = $st->fetchColumn();
    $status = 200;
}
if ($id === false) {
    db()->prepare('INSERT INTO commentaire (ticket_id, utilisateur_id, contenu, client_ref) VALUES (?, ?, ?, ?)')
        ->execute([$tid, $user['id'], $contenu, $ref]);
    $id = (int) db()->lastInsertId();
    $status = 201;
    db()->prepare('UPDATE ticket SET updated_at = CURRENT_TIMESTAMP WHERE id = ?')->execute([$tid]);
}
$id = (int) $id;

$st = db()->prepare(
    'SELECT cm.id, cm.contenu, cm.created_at, u.nom AS auteur, u.role AS role_auteur, cm.utilisateur_id
     FROM commentaire cm JOIN utilisateur u ON u.id = cm.utilisateur_id WHERE cm.id = ?'
);
$st->execute([$id]);
$c = $st->fetch();
$c['id'] = (int) $c['id'];
$c['utilisateur_id'] = (int) $c['utilisateur_id'];
json_response($c, $status);
