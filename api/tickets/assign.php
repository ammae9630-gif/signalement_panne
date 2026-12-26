<?php
// Assigner un ticket à un technicien (ou le désassigner avec technicien_id = null).
require_once __DIR__ . '/../bootstrap.php';
require_method('POST');
$user = require_auth(['technicien', 'admin']);

$in = json_input();
require_fields($in, ['id']);
$ticket = load_ticket((int) $in['id'], $user);
$id = (int) $ticket['id'];

$techId = (isset($in['technicien_id']) && $in['technicien_id'] !== '') ? (int) $in['technicien_id'] : null;
$newName = null;
if ($techId !== null) {
    $st = db()->prepare("SELECT nom FROM utilisateur WHERE id = ? AND role IN ('technicien','admin') AND actif = 1");
    $st->execute([$techId]);
    $newName = $st->fetchColumn();
    if ($newName === false) {
        json_error('Données invalides', 422, ['technicien_id' => 'Technicien introuvable ou inactif']);
    }
}

$current = $ticket['technicien_id'] === null ? null : (int) $ticket['technicien_id'];
if ($current !== $techId) {
    db()->prepare('UPDATE ticket SET technicien_id = ?, updated_at = CURRENT_TIMESTAMP WHERE id = ?')->execute([$techId, $id]);
    log_history($id, $user['id'], 'assignation', $ticket['technicien'], $newName === null ? null : (string) $newName);
}
json_response(format_ticket(load_ticket($id, $user)));
