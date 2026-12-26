<?php
// Validation commune à la création et à la modification d'un ticket.
// Retourne les valeurs nettoyées ; $partial = true : seuls les champs présents sont contrôlés.
function ticket_input(array $in, bool $partial = false): array
{
    $out = [];
    $errors = [];

    if (!$partial || array_key_exists('titre', $in)) {
        $v = trim((string) ($in['titre'] ?? ''));
        if (str_len($v) < 3 || str_len($v) > 150) $errors['titre'] = 'Entre 3 et 150 caractères';
        $out['titre'] = $v;
    }
    if (!$partial || array_key_exists('description', $in)) {
        $v = trim((string) ($in['description'] ?? ''));
        if (str_len($v) < 5 || str_len($v) > 5000) $errors['description'] = 'Entre 5 et 5000 caractères';
        $out['description'] = $v;
    }
    if (!$partial || array_key_exists('priorite', $in)) {
        $v = (string) ($in['priorite'] ?? 'normale');
        if (!in_array($v, PRIORITES, true)) $errors['priorite'] = 'Valeurs : ' . implode(', ', PRIORITES);
        $out['priorite'] = $v;
    }
    if (!$partial || array_key_exists('categorie_id', $in)) {
        $v = (int) ($in['categorie_id'] ?? 0);
        $st = db()->prepare('SELECT id FROM categorie WHERE id = ?');
        $st->execute([$v]);
        if (!$st->fetch()) $errors['categorie_id'] = 'Catégorie inexistante';
        $out['categorie_id'] = $v;
    }
    if (array_key_exists('date_limite', $in)) {
        $out['date_limite'] = parse_date_limite($in['date_limite']);   // peut arrêter avec une erreur 422
    }
    if ($errors) json_error('Données invalides', 422, $errors);
    return $out;
}

// Identifiant « client_ref » envoyé par le mobile pour une création faite hors ligne (facultatif).
// Format strict : 8 à 64 caractères parmi lettres, chiffres, tiret et souligné.
function client_ref_param($raw): ?string
{
    if ($raw === null || $raw === '') {
        return null;
    }
    $ref = (string) $raw;
    if (!preg_match('/^[A-Za-z0-9_-]{8,64}$/', $ref)) {
        json_error('Données invalides', 422, ['client_ref' => '8 à 64 caractères : lettres, chiffres, - et _']);
    }
    return $ref;
}
