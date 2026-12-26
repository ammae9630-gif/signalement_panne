<?php
// Validation commune à categories/create.php et categories/update.php
function category_input(array $in): array
{
    require_fields($in, ['nom']);
    $nom  = trim((string) $in['nom']);
    $desc = trim((string) ($in['description'] ?? ''));
    $errors = [];
    if (str_len($nom) < 2 || str_len($nom) > 80) $errors['nom'] = 'Entre 2 et 80 caractères';
    if (str_len($desc) > 255)                    $errors['description'] = '255 caractères maximum';
    if ($errors) json_error('Données invalides', 422, $errors);
    return [$nom, $desc === '' ? null : $desc];
}

function category_name_taken(string $nom, int $exceptId = 0): bool
{
    $st = db()->prepare('SELECT id FROM categorie WHERE LOWER(nom) = LOWER(?) AND id <> ?');
    $st->execute([$nom, $exceptId]);
    return (bool) $st->fetch();
}
