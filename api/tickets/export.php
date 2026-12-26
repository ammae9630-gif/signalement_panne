<?php
// Export CSV des tickets (mêmes filtres que la liste, sans pagination). Ouvrable dans Excel.
require_once __DIR__ . '/../bootstrap.php';
require_method('GET');
$user = require_auth();

[$where, $params] = ticket_filters($user);
$st = db()->prepare(ticket_select($user['id']) . $where . ticket_order() . ' LIMIT 5000');
$st->execute($params);

header_remove('Content-Type');
header('Content-Type: text/csv; charset=utf-8');
header('Content-Disposition: attachment; filename="tickets_' . date('Y-m-d') . '.csv"');

// Protection « injection de formules » : Excel exécute une cellule qui commence par = + - @
$safe = function ($v) {
    $v = (string) $v;
    return ($v !== '' && strpbrk($v[0], "=+-@\t\r") !== false) ? "'" . $v : $v;
};

$out = fopen('php://output', 'w');
fwrite($out, "\xEF\xBB\xBF");                       // BOM UTF-8 : Excel affiche bien les accents
$sep = ';';                                          // séparateur attendu par Excel en français
fputcsv($out, ['ID', 'Titre', 'Catégorie', 'Statut', 'Priorité', 'Auteur', 'Technicien',
               'Date limite', 'En retard', 'Créé le', 'Résolu le', 'Description'], $sep);
foreach ($st->fetchAll() as $r) {
    $t = format_ticket($r);
    fputcsv($out, [
        $t['id'], $safe($t['titre']), $safe($t['categorie']), $t['statut'], $t['priorite'], $safe($t['auteur']),
        $safe($t['technicien'] ?? ''), $t['date_limite'] ?? '', $t['en_retard'] ? 'oui' : 'non',
        $t['created_at'], $t['resolu_at'] ?? '', $safe(preg_replace('/\s+/', ' ', $t['description'])),
    ], $sep);
}
fclose($out);
exit;
