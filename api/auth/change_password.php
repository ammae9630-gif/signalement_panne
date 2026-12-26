<?php
// Changement de mot de passe : exige l'ancien ; les AUTRES appareils sont déconnectés.
require_once __DIR__ . '/../bootstrap.php';
require_method('POST');
$user = require_auth();
$in   = json_input();
require_fields($in, ['ancien', 'nouveau']);

$st = db()->prepare('SELECT mot_de_passe FROM utilisateur WHERE id = ?');
$st->execute([$user['id']]);
if (!password_verify((string) $in['ancien'], (string) $st->fetchColumn())) {
    json_error('Données invalides', 422, ['ancien' => 'Mot de passe actuel incorrect']);
}
if (($e = password_error((string) $in['nouveau'])) !== null) {
    json_error('Données invalides', 422, ['nouveau' => $e]);
}
if ($in['nouveau'] === $in['ancien']) {
    json_error('Données invalides', 422, ['nouveau' => "Doit être différent de l'ancien"]);
}

db()->prepare('UPDATE utilisateur SET mot_de_passe = ? WHERE id = ?')
    ->execute([password_hash((string) $in['nouveau'], PASSWORD_DEFAULT), $user['id']]);
db()->prepare('DELETE FROM session_connexion WHERE utilisateur_id = ? AND id <> ?')
    ->execute([$user['id'], $user['session_id']]);

json_response(['message' => 'Mot de passe modifié']);
