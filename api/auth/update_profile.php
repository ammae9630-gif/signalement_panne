<?php
// Modification du nom et de l'email de son propre profil.
require_once __DIR__ . '/../bootstrap.php';
require_method('POST');
$user = require_auth();
$in   = json_input();
require_fields($in, ['nom', 'email']);

$nom   = trim((string) $in['nom']);
$email = strtolower(trim((string) $in['email']));
$errors = [];
if (str_len($nom) < 2 || str_len($nom) > 100)    $errors['nom'] = 'Entre 2 et 100 caractères';
if (!filter_var($email, FILTER_VALIDATE_EMAIL) || strlen($email) > 150) $errors['email'] = 'Adresse email invalide';
if ($errors) json_error('Données invalides', 422, $errors);

$st = db()->prepare('SELECT id FROM utilisateur WHERE email = ? AND id <> ?');
$st->execute([$email, $user['id']]);
if ($st->fetch()) json_error('Cet email est déjà utilisé', 409);

db()->prepare('UPDATE utilisateur SET nom = ?, email = ? WHERE id = ?')->execute([$nom, $email, $user['id']]);
json_response(['id' => $user['id'], 'nom' => $nom, 'email' => $email, 'role' => $user['role']]);
