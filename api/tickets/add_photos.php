<?php
// Ajouter des photos à un ticket existant (multipart : photos[]).
require_once __DIR__ . '/../bootstrap.php';
require_method('POST');
$user = require_auth();
check_post_too_large();

require_fields($_POST, ['id']);
$ticket = load_ticket((int) $_POST['id'], $user);
require_can_edit($user, $ticket);
$id = (int) $ticket['id'];

$photos = incoming_photos();
if (!$photos) json_error('Données invalides', 422, ['photos' => 'Aucune photo reçue']);
ensure_photo_quota(photo_count($id), count($photos));
$names = save_photos($photos);
attach_photos($id, $names);
db()->prepare('UPDATE ticket SET updated_at = CURRENT_TIMESTAMP WHERE id = ?')->execute([$id]);
log_history($id, $user['id'], 'photo', null, count($names) . ' photo(s) ajoutée(s)');

json_response(['photos' => ticket_photos($id)], 201);
