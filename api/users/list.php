<?php
require_once __DIR__ . '/../bootstrap.php';
require_method('GET');
require_auth(['admin']);

$rows = db()->query(
    'SELECT u.id, u.nom, u.email, u.role, u.actif, u.created_at,
            (SELECT COUNT(*) FROM ticket t WHERE t.utilisateur_id = u.id) AS nb_tickets
     FROM utilisateur u ORDER BY u.nom'
)->fetchAll();
foreach ($rows as &$r) {
    $r['id']         = (int) $r['id'];
    $r['actif']      = (int) $r['actif'] === 1;
    $r['nb_tickets'] = (int) $r['nb_tickets'];
}
json_response($rows);
