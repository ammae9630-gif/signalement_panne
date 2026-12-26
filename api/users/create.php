<?php
// Un admin crée un compte avec n'importe quel rôle.
require_once __DIR__ . '/../bootstrap.php';
require_method('POST');
require_auth(['admin']);

$in = json_input();
require_fields($in, ['nom', 'email', 'mot_de_passe', 'role']);
$nom   = trim((string) $in['nom']);
$email = strtolower(trim((string) $in['email']));
$role  = (string) $in['role'];

$errors = [];
if (str_len($nom) < 2 || str_len($nom) > 100)    $errors['nom'] = 'Entre 2 et 100 caractères';
if (!filter_var($email, FILTER_VALIDATE_EMAIL) || strlen($email) > 150) $errors['email'] = 'Adresse email invalide';
if (($e = password_error((string) $in['mot_de_passe'])) !== null) $errors['mot_de_passe'] = $e;
if (!in_array($role, ROLES, true))               $errors['role'] = 'Valeurs : ' . implode(', ', ROLES);
if ($errors) json_error('Données invalides', 422, $errors);

$st = db()->prepare('SELECT id FROM utilisateur WHERE email = ?');
$st->execute([$email]);
if ($st->fetch()) json_error('Cet email est déjà utilisé', 409);

db()->prepare('INSERT INTO utilisateur (nom, email, mot_de_passe, role) VALUES (?, ?, ?, ?)')
    ->execute([$nom, $email, password_hash((string) $in['mot_de_passe'], PASSWORD_DEFAULT), $role]);
json_response(['id' => (int) db()->lastInsertId(), 'nom' => $nom, 'email' => $email, 'role' => $role, 'actif' => true], 201);
