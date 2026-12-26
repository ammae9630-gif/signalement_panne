<?php
// Modification d'un ticket : le staff toujours ; l'employé propriétaire tant que le ticket est « ouvert ».
require_once __DIR__ . '/../bootstrap.php';
require_method('POST');
$user = require_auth();

$in = json_input();
require_fields($in, ['id']);
$ticket = load_ticket((int) $in['id'], $user);
require_can_edit($user, $ticket);

$d = ticket_input($in, true);
if (!$d) json_error('Rien à modifier', 422);

// On ne garde que ce qui change réellement, et on le note dans l'historique
$labels = ['titre' => 'Titre', 'description' => 'Description', 'priorite' => 'Priorité',
           'categorie_id' => 'Catégorie', 'date_limite' => 'Date limite'];
$sets = [];
$vals = [];
$log  = [];
foreach ($d as $k => $v) {
    $old = $ticket[$k];
    if ((string) $old === (string) $v) continue;
    $sets[] = "$k = ?";
    $vals[] = $v;
    if ($k === 'categorie_id') {
        $st = db()->prepare('SELECT nom FROM categorie WHERE id = ?');
        $st->execute([$v]);
        $log[] = [$labels[$k], $ticket['categorie'], (string) $st->fetchColumn()];
    } elseif ($k === 'description') {
        $log[] = [$labels[$k], null, 'modifiée'];
    } else {
        $log[] = [$labels[$k], $old === null ? '—' : (string) $old, $v === null ? '—' : (string) $v];
    }
}
if ($sets) {
    $vals[] = (int) $ticket['id'];
    db()->prepare('UPDATE ticket SET ' . implode(', ', $sets) . ', updated_at = CURRENT_TIMESTAMP WHERE id = ?')->execute($vals);
    foreach ($log as [$champ, $old, $new]) {
        log_history((int) $ticket['id'], $user['id'], 'modification', $old === null ? $champ : "$champ : $old", $new);
    }
}
json_response(format_ticket(load_ticket((int) $ticket['id'], $user)));
