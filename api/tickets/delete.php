<?php
// Suppression d'un ticket (et de ses photos sur le disque). Mêmes droits que la modification.
require_once __DIR__ . '/../bootstrap.php';
require_method('POST');
$user = require_auth();

$in = json_input();
require_fields($in, ['id']);
$ticket = load_ticket((int) $in['id'], $user);
require_can_edit($user, $ticket);

$st = db()->prepare('SELECT fichier FROM ticket_photo WHERE ticket_id = ?');
$st->execute([(int) $ticket['id']]);
$files = $st->fetchAll(PDO::FETCH_COLUMN);

// Les commentaires, photos, historique sont supprimés en cascade (ON DELETE CASCADE)
db()->prepare('DELETE FROM ticket WHERE id = ?')->execute([(int) $ticket['id']]);
delete_photo_files($files);
json_response(['message' => 'Ticket supprimé']);
