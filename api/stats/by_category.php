<?php
// Statistiques par catégorie et par statut (technicien ou admin). Conservé pour la compatibilité.
require_once __DIR__ . '/../bootstrap.php';
require_method('GET');
require_auth(['technicien', 'admin']);

$cats = db()->query(
    "SELECT c.id, c.nom,
            COUNT(t.id) AS total,
            COALESCE(SUM(CASE WHEN t.statut = 'ouvert'   THEN 1 ELSE 0 END), 0) AS ouverts,
            COALESCE(SUM(CASE WHEN t.statut = 'en_cours' THEN 1 ELSE 0 END), 0) AS en_cours,
            COALESCE(SUM(CASE WHEN t.statut = 'resolu'   THEN 1 ELSE 0 END), 0) AS resolus,
            COALESCE(SUM(CASE WHEN t.statut = 'ferme'    THEN 1 ELSE 0 END), 0) AS fermes
     FROM categorie c LEFT JOIN ticket t ON t.categorie_id = c.id
     GROUP BY c.id, c.nom ORDER BY total DESC, c.nom"
)->fetchAll();
foreach ($cats as &$c) {
    foreach ($c as $k => $v) if ($k !== 'nom') $c[$k] = (int) $v;
}

$statuts = array_fill_keys(STATUTS, 0);
foreach (db()->query('SELECT statut, COUNT(*) AS n FROM ticket GROUP BY statut')->fetchAll() as $r) {
    $statuts[$r['statut']] = (int) $r['n'];
}
json_response(['total' => array_sum($statuts), 'par_statut' => $statuts, 'par_categorie' => $cats]);
