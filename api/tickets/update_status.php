<?php
// Changement de statut (technicien ou admin). Gère la date de résolution et l'historique.
require_once __DIR__ . '/../bootstrap.php';
require_method('POST');
$user = require_auth(['technicien', 'admin']);

$in = json_input();
require_fields($in, ['id', 'statut']);
$statut = (string) $in['statut'];
if (!in_array($statut, STATUTS, true)) {
    json_error('Données invalides', 422, ['statut' => 'Valeurs : ' . implode(', ', STATUTS)]);
}
$ticket = load_ticket((int) $in['id'], $user);
$id = (int) $ticket['id'];

if ($ticket['statut'] !== $statut) {
    $closing = in_array($statut, ['resolu', 'ferme'], true);
    $resolu  = $closing ? ($ticket['resolu_at'] === null ? 'CURRENT_TIMESTAMP' : 'resolu_at') : 'NULL';
    db()->prepare("UPDATE ticket SET statut = ?, resolu_at = $resolu, updated_at = CURRENT_TIMESTAMP WHERE id = ?")
        ->execute([$statut, $id]);
    log_history($id, $user['id'], 'statut', $ticket['statut'], $statut);

    // Un technicien qui prend en charge un ticket non assigné se l'assigne automatiquement
    if ($statut === 'en_cours' && $ticket['technicien_id'] === null && $user['role'] === 'technicien') {
        db()->prepare('UPDATE ticket SET technicien_id = ? WHERE id = ?')->execute([$user['id'], $id]);
        log_history($id, $user['id'], 'assignation', null, $user['nom']);
    }
}
json_response(format_ticket(load_ticket($id, $user)));
