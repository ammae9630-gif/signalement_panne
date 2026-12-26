<?php
// Techniciens et admins actifs : pour la liste « assigner à ».
require_once __DIR__ . '/../bootstrap.php';
require_method('GET');
$user = require_auth();
if (!is_staff($user)) json_error('Accès refusé pour votre rôle', 403);

$rows = db()->query("SELECT id, nom FROM utilisateur WHERE role IN ('technicien','admin') AND actif = 1 ORDER BY nom")->fetchAll();
foreach ($rows as &$r) $r['id'] = (int) $r['id'];
json_response($rows);
