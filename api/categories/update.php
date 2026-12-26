<?php
require_once __DIR__ . '/../bootstrap.php';
require_once __DIR__ . '/../helpers/categories.php';
require_method('POST');
require_auth(['admin']);

$in = json_input();
require_fields($in, ['id']);
$id = (int) $in['id'];
[$nom, $desc] = category_input($in);

$st = db()->prepare('SELECT id FROM categorie WHERE id = ?');
$st->execute([$id]);
if (!$st->fetch()) json_error('Catégorie introuvable', 404);
if (category_name_taken($nom, $id)) json_error('Cette catégorie existe déjà', 409, ['nom' => 'Nom déjà utilisé']);

db()->prepare('UPDATE categorie SET nom = ?, description = ? WHERE id = ?')->execute([$nom, $desc, $id]);
json_response(['id' => $id, 'nom' => $nom, 'description' => $desc]);
