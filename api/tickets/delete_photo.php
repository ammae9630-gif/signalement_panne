<?php
require_once __DIR__ . '/../bootstrap.php';
require_method('POST');
$user = require_auth();

$in = json_input();
require_fields($in, ['id', 'photo_id']);
$ticket = load_ticket((int) $in['id'], $user);
require_can_edit($user, $ticket);
$id = (int) $ticket['id'];

$st = db()->prepare('SELECT id, fichier FROM ticket_photo WHERE id = ? AND ticket_id = ?');
$st->execute([(int) $in['photo_id'], $id]);
$photo = $st->fetch();
if (!$photo) json_error('Photo introuvable', 404);

db()->prepare('DELETE FROM ticket_photo WHERE id = ?')->execute([(int) $photo['id']]);
delete_photo_files([$photo['fichier']]);
log_history($id, $user['id'], 'photo', '1 photo supprimée', null);
json_response(['photos' => ticket_photos($id)]);
