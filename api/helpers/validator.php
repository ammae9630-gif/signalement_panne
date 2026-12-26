<?php
// Vérification des champs reçus (exigence : "vérification des champs").

const STATUTS   = ['ouvert', 'en_cours', 'resolu', 'ferme'];
const PRIORITES = ['basse', 'normale', 'haute'];
const ROLES     = ['employe', 'technicien', 'admin'];

// Refuse la requête si un champ obligatoire est absent ou vide.
function require_fields(array $data, array $fields): void
{
    $missing = [];
    foreach ($fields as $f) {
        if (!isset($data[$f]) || trim((string) $data[$f]) === '') {
            $missing[] = $f;
        }
    }
    if ($missing) {
        json_error('Champs obligatoires manquants', 422, ['champs' => $missing]);
    }
}

function str_len(string $s): int
{
    return function_exists('mb_strlen') ? mb_strlen($s) : strlen($s);
}

// Vrai si $s est une vraie date au format AAAA-MM-JJ (le 2026-02-31 est refusé)
function valid_date(string $s): bool
{
    $d = DateTime::createFromFormat('Y-m-d', $s);
    return $d !== false && $d->format('Y-m-d') === $s;
}

// Date limite : vide -> null (pas de date), invalide -> erreur 422
function parse_date_limite($value): ?string
{
    if ($value === null) {
        return null;
    }
    $value = trim((string) $value);
    if ($value === '') {
        return null;
    }
    if (!valid_date($value)) {
        json_error('Données invalides', 422, ['date_limite' => 'Format attendu : AAAA-MM-JJ']);
    }
    return $value;
}

// Retourne un message d'erreur si le mot de passe est trop faible, sinon null
function password_error(string $pass): ?string
{
    $min = (int) cfg('password_min', 8);
    if (strlen($pass) < $min) {
        return "$min caractères minimum";
    }
    if (strlen($pass) > 200) {
        return '200 caractères maximum';
    }
    return null;
}
