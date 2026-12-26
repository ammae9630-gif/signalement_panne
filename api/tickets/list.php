<?php
// Liste paginée, filtrée et triée. Un employé ne voit que ses tickets ; le staff voit tout.
// Voir helpers/ticket_filters.php pour la liste des paramètres.
require_once __DIR__ . '/../bootstrap.php';
require_method('GET');
$user = require_auth();

[$where, $params] = ticket_filters($user);
$order = ticket_order();
[$page, $per] = pagination_params(20, 100);

$st = db()->prepare('SELECT COUNT(*) FROM ticket t JOIN categorie c ON c.id = t.categorie_id' . $where);
$st->execute($params);
$total = (int) $st->fetchColumn();

$limit  = (int) $per;
$offset = (int) (($page - 1) * $per);
$st = db()->prepare(ticket_select($user['id']) . $where . $order . " LIMIT $limit OFFSET $offset");
$st->execute($params);

json_response(array_map('format_ticket', $st->fetchAll()), 200, pagination_meta($page, $per, $total));
