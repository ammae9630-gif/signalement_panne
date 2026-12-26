<?php
// Connexion avec limitation des tentatives (5 échecs / 15 min par email, 20 par IP).
require_once __DIR__ . '/../bootstrap.php';
require_method('POST');

$in = json_input();
require_fields($in, ['email', 'mot_de_passe']);
$email = strtolower(trim((string) $in['email']));

login_check_rate_limit($email);

$st = db()->prepare('SELECT id, nom, email, mot_de_passe, role, actif FROM utilisateur WHERE email = ?');
$st->execute([$email]);
$user = $st->fetch();

// Même message si l'email n'existe pas ou si le mot de passe est faux (on ne révèle pas les comptes).
if (!$user || !password_verify((string) $in['mot_de_passe'], $user['mot_de_passe'])) {
    login_record_failure($email);
    json_error('Email ou mot de passe incorrect', 401);
}
if ((int) $user['actif'] !== 1) {
    json_error("Ce compte est désactivé. Contactez un administrateur.", 403);
}

login_clear_failures($email);

json_response([
    'token' => issue_token((int) $user['id'], device_name($in)),
    'user'  => ['id' => (int) $user['id'], 'nom' => $user['nom'], 'email' => $user['email'], 'role' => $user['role']],
]);
