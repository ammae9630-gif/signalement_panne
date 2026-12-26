<?php
// Liste des catégories (avec le nombre de tickets : utile à l'écran d'administration).
require_once __DIR__ . '/../bootstrap.php';
require_method('GET');
require_auth();

$rows = db()->query(
    'SELECT c.id, c.nom, c.description, COUNT(t.id) AS nb_tickets
     FROM categorie c LEFT JOIN ticket t ON t.categorie_id = c.id
     GROUP BY c.id, c.nom, c.description ORDER BY c.nom'
)->fetchAll();
foreach ($rows as &$r) {
    $r['id']         = (int) $r['id'];
    $r['nb_tickets'] = (int) $r['nb_tickets'];
}
json_response($rows);
