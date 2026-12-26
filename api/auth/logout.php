<?php
// Vraie déconnexion : la session est supprimée côté serveur (le jeton ne marche plus).
// {"tous": true} déconnecte aussi tous les AUTRES appareils.
require_once __DIR__ . '/../bootstrap.php';
require_method('POST');
$user = require_auth();
$in   = json_input();

if (!empty($in['tous'])) {
    db()->prepare('DELETE FROM session_connexion WHERE utilisateur_id = ?')->execute([$user['id']]);
} else {
    db()->prepare('DELETE FROM session_connexion WHERE id = ?')->execute([$user['session_id']]);
}
json_response(['message' => 'Déconnecté']);
