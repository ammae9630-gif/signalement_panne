<?php
// Création d'un ticket par un EMPLOYÉ (multipart/form-data : champs texte + photos[]).
require_once __DIR__ . '/../bootstrap.php';
require_method('POST');
$user = require_auth(['employe']);
check_post_too_large();

$in = $_POST;
$ref = client_ref_param($in['client_ref'] ?? null);
if ($ref !== null) {
    // Synchronisation rejouée (réponse perdue côté mobile) : on renvoie le ticket déjà créé, sans doublon.
    $st = db()->prepare('SELECT id FROM ticket WHERE utilisateur_id = ? AND client_ref = ?');
    $st->execute([$user['id'], $ref]);
    $existing = $st->fetchColumn();
    if ($existing !== false) {
        json_response(format_ticket(load_ticket((int) $existing, $user)), 200);
    }
}
require_fields($in, ['titre', 'description', 'categorie_id']);
$d      = ticket_input($in);
$photos = incoming_photos();
ensure_photo_quota(0, count($photos));
$names  = save_photos($photos);            // valide TOUT avant d'écrire

try {
    db()->beginTransaction();
    db()->prepare(
        'INSERT INTO ticket (titre, description, priorite, date_limite, utilisateur_id, categorie_id, client_ref)
         VALUES (?, ?, ?, ?, ?, ?, ?)'
    )->execute([$d['titre'], $d['description'], $d['priorite'], $d['date_limite'] ?? null, $user['id'], $d['categorie_id'], $ref]);
    $id = (int) db()->lastInsertId();
    attach_photos($id, $names);
    log_history($id, $user['id'], 'creation', null, $d['titre']);
    db()->commit();
} catch (Throwable $e) {
    if (db()->inTransaction()) db()->rollBack();
    delete_photo_files($names);
    throw $e;
}

json_response(format_ticket(load_ticket($id, $user)), 201);
