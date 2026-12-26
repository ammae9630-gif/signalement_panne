<?php
// Inscription : employé par défaut ; technicien seulement avec le code secret.
// Un administrateur ne peut PAS s'inscrire seul : il est créé par un autre admin (ou en base).
require_once __DIR__ . '/../bootstrap.php';
require_method('POST');

$in = json_input();
require_fields($in, ['nom', 'email', 'mot_de_passe']);

$nom   = trim((string) $in['nom']);
$email = strtolower(trim((string) $in['email']));
$pass  = (string) $in['mot_de_passe'];

$errors = [];
if (str_len($nom) < 2 || str_len($nom) > 100)    $errors['nom'] = 'Entre 2 et 100 caractères';
if (!filter_var($email, FILTER_VALIDATE_EMAIL) || strlen($email) > 150) $errors['email'] = 'Adresse email invalide';
if (($e = password_error($pass)) !== null)       $errors['mot_de_passe'] = $e;
if ($errors) json_error('Données invalides', 422, $errors);

$role = 'employe';
if (($in['role'] ?? '') === 'technicien') {
    if (!hash_equals((string) cfg('tech_code', ''), (string) ($in['code_technicien'] ?? ''))) {
        json_error('Code technicien incorrect', 403);
    }
    $role = 'technicien';
}

$st = db()->prepare('SELECT id FROM utilisateur WHERE email = ?');
$st->execute([$email]);
if ($st->fetch()) {
    json_error('Cet email est déjà utilisé', 409);
}

$st = db()->prepare('INSERT INTO utilisateur (nom, email, mot_de_passe, role) VALUES (?, ?, ?, ?)');
$st->execute([$nom, $email, password_hash($pass, PASSWORD_DEFAULT), $role]);
$id = (int) db()->lastInsertId();

json_response([
    'token' => issue_token($id, device_name($in)),
    'user'  => ['id' => $id, 'nom' => $nom, 'email' => $email, 'role' => $role],
], 201);
