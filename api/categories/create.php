<?php
require_once __DIR__ . '/../bootstrap.php';
require_once __DIR__ . '/../helpers/categories.php';
require_method('POST');
require_auth(['admin']);

[$nom, $desc] = category_input(json_input());
if (category_name_taken($nom)) json_error('Cette catégorie existe déjà', 409, ['nom' => 'Nom déjà utilisé']);

db()->prepare('INSERT INTO categorie (nom, description) VALUES (?, ?)')->execute([$nom, $desc]);
json_response(['id' => (int) db()->lastInsertId(), 'nom' => $nom, 'description' => $desc, 'nb_tickets' => 0], 201);
