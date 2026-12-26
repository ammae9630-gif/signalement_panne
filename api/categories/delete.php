<?php
// Suppression refusée (409) si des tickets utilisent encore la catégorie.
require_once __DIR__ . '/../bootstrap.php';
require_method('POST');
require_auth(['admin']);

$in = json_input();
require_fields($in, ['id']);
$id = (int) $in['id'];

$st = db()->prepare('SELECT id FROM categorie WHERE id = ?');
$st->execute([$id]);
if (!$st->fetch()) json_error('Catégorie introuvable', 404);

$st = db()->prepare('SELECT COUNT(*) FROM ticket WHERE categorie_id = ?');
$st->execute([$id]);
$n = (int) $st->fetchColumn();
if ($n > 0) json_error("Impossible : $n ticket(s) utilisent cette catégorie", 409);

db()->prepare('DELETE FROM categorie WHERE id = ?')->execute([$id]);
json_response(['message' => 'Catégorie supprimée']);
