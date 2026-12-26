<?php
// Liste des appareils connectés au compte (multi-appareils).
require_once __DIR__ . '/../bootstrap.php';
require_method('GET');
$user = require_auth();

$st = db()->prepare(
    'SELECT id, appareil, created_at, derniere_activite, expire_le
     FROM session_connexion WHERE utilisateur_id = ? AND expire_le > ? ORDER BY derniere_activite DESC'
);
$st->execute([$user['id'], now_str()]);
$rows = $st->fetchAll();
foreach ($rows as &$r) {
    $r['id']      = (int) $r['id'];
    $r['courante'] = $r['id'] === $user['session_id'];
}
json_response($rows);
