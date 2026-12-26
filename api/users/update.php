<?php
// Un admin change le rôle / active-désactive un compte, ou réinitialise son mot de passe.
// Garde-fou : un admin ne peut pas se rétrograder ni se désactiver (sinon plus d'admin).
require_once __DIR__ . '/../bootstrap.php';
require_method('POST');
$me = require_auth(['admin']);

$in = json_input();
require_fields($in, ['id']);
$id = (int) $in['id'];

$st = db()->prepare('SELECT id, role, actif FROM utilisateur WHERE id = ?');
$st->execute([$id]);
$target = $st->fetch();
if (!$target) json_error('Utilisateur introuvable', 404);

$sets = [];
$vals = [];
$errors = [];

if (isset($in['role'])) {
    if (!in_array($in['role'], ROLES, true)) {
        $errors['role'] = 'Valeurs : ' . implode(', ', ROLES);
    } elseif ($id === $me['id'] && $in['role'] !== 'admin') {
        $errors['role'] = 'Vous ne pouvez pas retirer votre propre rôle admin';
    } else {
        $sets[] = 'role = ?';
        $vals[] = $in['role'];
    }
}
if (isset($in['actif'])) {
    $actif = filter_var($in['actif'], FILTER_VALIDATE_BOOLEAN) ? 1 : 0;
    if ($id === $me['id'] && $actif === 0) {
        $errors['actif'] = 'Vous ne pouvez pas désactiver votre propre compte';
    } else {
        $sets[] = 'actif = ?';
        $vals[] = $actif;
    }
}
if (isset($in['mot_de_passe']) && $in['mot_de_passe'] !== '') {
    if (($e = password_error((string) $in['mot_de_passe'])) !== null) {
        $errors['mot_de_passe'] = $e;
    } else {
        $sets[] = 'mot_de_passe = ?';
        $vals[] = password_hash((string) $in['mot_de_passe'], PASSWORD_DEFAULT);
    }
}
if ($errors) json_error('Données invalides', 422, $errors);
if (!$sets)  json_error('Rien à modifier', 422);

$vals[] = $id;
db()->prepare('UPDATE utilisateur SET ' . implode(', ', $sets) . ' WHERE id = ?')->execute($vals);

// Compte désactivé, mot de passe réinitialisé ou rôle changé : on coupe ses sessions
if (isset($in['actif']) || isset($in['mot_de_passe']) || isset($in['role'])) {
    if ($id !== $me['id']) {
        db()->prepare('DELETE FROM session_connexion WHERE utilisateur_id = ?')->execute([$id]);
    }
}
// Un technicien rétrogradé / désactivé ne doit plus rester assigné
if ((isset($in['role']) && $in['role'] === 'employe') || (isset($in['actif']) && !filter_var($in['actif'], FILTER_VALIDATE_BOOLEAN))) {
    db()->prepare("UPDATE ticket SET technicien_id = NULL WHERE technicien_id = ? AND statut IN ('ouvert','en_cours')")->execute([$id]);
}
json_response(['message' => 'Utilisateur mis à jour']);
