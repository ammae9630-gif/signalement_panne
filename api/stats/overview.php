<?php
// Tableau de bord complet (technicien ou admin) : tout ce qu'il faut pour la page Statistiques.
require_once __DIR__ . '/../bootstrap.php';
require_method('GET');
$user = require_auth(['technicien', 'admin']);
$pdo  = db();

$one = function (string $sql, array $p = []) use ($pdo) {
    $st = $pdo->prepare($sql);
    $st->execute($p);
    return $st->fetchColumn();
};

// Par statut / priorité (les valeurs absentes valent 0)
$statuts = array_fill_keys(STATUTS, 0);
foreach ($pdo->query('SELECT statut, COUNT(*) n FROM ticket GROUP BY statut')->fetchAll() as $r) $statuts[$r['statut']] = (int) $r['n'];
$priorites = array_fill_keys(PRIORITES, 0);
foreach ($pdo->query('SELECT priorite, COUNT(*) n FROM ticket GROUP BY priorite')->fetchAll() as $r) $priorites[$r['priorite']] = (int) $r['n'];

// Par catégorie
$cats = $pdo->query(
    'SELECT c.id, c.nom, COUNT(t.id) AS total FROM categorie c LEFT JOIN ticket t ON t.categorie_id = c.id
     GROUP BY c.id, c.nom ORDER BY total DESC, c.nom'
)->fetchAll();
foreach ($cats as &$c) { $c['id'] = (int) $c['id']; $c['total'] = (int) $c['total']; }

// 6 derniers mois : créés / résolus (mois sans ticket = 0)
$months = [];
for ($i = 5; $i >= 0; $i--) {
    $months[date('Y-m', strtotime("first day of -$i month"))] = ['mois' => date('Y-m', strtotime("first day of -$i month")), 'crees' => 0, 'resolus' => 0];
}
$since = date('Y-m-01 00:00:00', strtotime('first day of -5 month'));
$st = $pdo->prepare('SELECT ' . sql_month('created_at') . ' m, COUNT(*) n FROM ticket WHERE created_at >= ? GROUP BY m');
$st->execute([$since]);
foreach ($st->fetchAll() as $r) if (isset($months[$r['m']])) $months[$r['m']]['crees'] = (int) $r['n'];
$st = $pdo->prepare('SELECT ' . sql_month('resolu_at') . ' m, COUNT(*) n FROM ticket WHERE resolu_at IS NOT NULL AND resolu_at >= ? GROUP BY m');
$st->execute([$since]);
foreach ($st->fetchAll() as $r) if (isset($months[$r['m']])) $months[$r['m']]['resolus'] = (int) $r['n'];

// Charge par technicien
$techs = $pdo->query(
    "SELECT u.id, u.nom,
            COALESCE(SUM(CASE WHEN t.statut IN ('ouvert','en_cours') THEN 1 ELSE 0 END), 0) AS en_cours,
            COALESCE(SUM(CASE WHEN t.statut IN ('resolu','ferme') THEN 1 ELSE 0 END), 0) AS termines
     FROM utilisateur u LEFT JOIN ticket t ON t.technicien_id = u.id
     WHERE u.role IN ('technicien','admin') AND u.actif = 1
     GROUP BY u.id, u.nom ORDER BY en_cours DESC, u.nom"
)->fetchAll();
foreach ($techs as &$t) { $t['id'] = (int) $t['id']; $t['en_cours'] = (int) $t['en_cours']; $t['termines'] = (int) $t['termines']; }

// Temps moyen de résolution (heures)
$avgMin = $one('SELECT AVG(' . sql_minutes_between('created_at', 'resolu_at') . ') FROM ticket WHERE resolu_at IS NOT NULL');

json_response([
    'total'          => array_sum($statuts),
    'par_statut'     => $statuts,
    'par_priorite'   => $priorites,
    'par_categorie'  => $cats,
    'par_mois'       => array_values($months),
    'par_technicien' => $techs,
    'en_retard'      => (int) $one("SELECT COUNT(*) FROM ticket WHERE date_limite IS NOT NULL AND date_limite < ? AND statut IN ('ouvert','en_cours')", [date('Y-m-d')]),
    'non_assignes'   => (int) $one("SELECT COUNT(*) FROM ticket WHERE technicien_id IS NULL AND statut IN ('ouvert','en_cours')"),
    'mes_tickets'    => (int) $one("SELECT COUNT(*) FROM ticket WHERE technicien_id = ? AND statut IN ('ouvert','en_cours')", [$user['id']]),
    'temps_moyen_resolution_h' => $avgMin === null ? null : round((float) $avgMin / 60, 1),
]);
