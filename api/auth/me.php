<?php
// Profil de l'utilisateur connecté + sa session courante.
require_once __DIR__ . '/../bootstrap.php';
require_method('GET');
$user = require_auth();
unset($user['session_id']);
json_response($user);
