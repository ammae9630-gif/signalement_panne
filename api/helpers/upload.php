<?php
// Réception sécurisée de PLUSIEURS photos (le "défi technique" du projet).
// Sécurité : on ne fait jamais confiance au nom ni à l'extension envoyés par le client.
//   - on vérifie le vrai type MIME du contenu (finfo)
//   - on génère un nom aléatoire
//   - on limite la taille et le nombre de photos
//   - on valide TOUTES les photos avant d'en enregistrer une seule

// Liste normalisée des fichiers reçus sous un nom de champ ("photos" ou "photo").
// PHP organise $_FILES['photos'] différemment selon qu'il y a un ou plusieurs fichiers.
function uploaded_files_from(string $key): array
{
    if (!isset($_FILES[$key])) {
        return [];
    }
    $f    = $_FILES[$key];
    $list = [];
    if (is_array($f['name'])) {
        foreach (array_keys($f['name']) as $i) {
            $list[] = [
                'name'     => $f['name'][$i],
                'tmp_name' => $f['tmp_name'][$i],
                'error'    => $f['error'][$i],
                'size'     => $f['size'][$i],
            ];
        }
    } else {
        $list[] = $f;
    }
    // On ignore les champs fichier laissés vides
    return array_values(array_filter($list, function ($x) {
        return ($x['error'] ?? UPLOAD_ERR_NO_FILE) !== UPLOAD_ERR_NO_FILE;
    }));
}

// Toutes les photos de la requête : champ "photos[]" (plusieurs) ou "photo" (une seule)
function incoming_photos(): array
{
    return array_merge(uploaded_files_from('photos'), uploaded_files_from('photo'));
}

// Si le corps de la requête dépasse post_max_size, PHP vide $_POST et $_FILES sans erreur :
// on le détecte pour donner un message clair.
function check_post_too_large(): void
{
    if (($_SERVER['REQUEST_METHOD'] ?? '') === 'POST'
        && empty($_POST) && empty($_FILES)
        && (int) ($_SERVER['CONTENT_LENGTH'] ?? 0) > 0
        && stripos($_SERVER['CONTENT_TYPE'] ?? '', 'multipart/form-data') !== false) {
        json_error("Envoi trop volumineux : limite du serveur dépassée (voir post_max_size dans php.ini)", 413);
    }
}

function is_valid_photo_name(string $name): bool
{
    return (bool) preg_match('/^[a-f0-9]{32}\.(jpg|png|webp)$/', $name);
}

// Supprime des fichiers du dossier uploads (seulement des noms que nous avons générés)
function delete_photo_files(array $names): void
{
    $dir = cfg('upload_dir', __DIR__ . '/../uploads/');
    foreach ($names as $name) {
        if (is_string($name) && is_valid_photo_name($name) && is_file($dir . $name)) {
            @unlink($dir . $name);
        }
    }
}

// Vérifie puis enregistre les photos ; retourne les noms de fichiers créés.
function save_photos(array $files): array
{
    if (!$files) {
        return [];
    }
    $max     = (int) cfg('max_upload', 5 * 1024 * 1024);
    $allowed = ['image/jpeg' => 'jpg', 'image/png' => 'png', 'image/webp' => 'webp'];
    $finfo   = new finfo(FILEINFO_MIME_TYPE);

    // 1) on valide tout
    $plan = [];
    foreach ($files as $f) {
        if ($f['error'] !== UPLOAD_ERR_OK) {
            json_error("Échec de l'envoi d'une photo (code {$f['error']})", 400);
        }
        if ($f['size'] > $max) {
            json_error('Photo trop lourde (' . round($max / 1048576) . ' Mo maximum)', 413);
        }
        $mime = $finfo->file($f['tmp_name']);
        if (!isset($allowed[$mime])) {
            json_error('Format non autorisé (JPG, PNG ou WEBP uniquement)', 415);
        }
        $plan[] = [$f['tmp_name'], $allowed[$mime]];
    }

    // 2) on enregistre
    $dir = cfg('upload_dir', __DIR__ . '/../uploads/');
    if (!is_dir($dir)) {
        mkdir($dir, 0755, true);
    }
    $saved = [];
    foreach ($plan as [$tmp, $ext]) {
        $name = bin2hex(random_bytes(16)) . '.' . $ext;
        if (!move_uploaded_file($tmp, $dir . $name)) {
            delete_photo_files($saved);
            json_error("Impossible d'enregistrer la photo", 500);
        }
        $saved[] = $name;
    }
    return $saved;
}

function photo_count(int $ticketId): int
{
    $st = db()->prepare('SELECT COUNT(*) FROM ticket_photo WHERE ticket_id = ?');
    $st->execute([$ticketId]);
    return (int) $st->fetchColumn();
}

// Refuse si le ticket dépasserait le nombre maximal de photos
function ensure_photo_quota(int $existing, int $incoming): void
{
    $max = (int) cfg('max_photos', 5);
    if ($existing + $incoming > $max) {
        json_error("$max photos maximum par ticket", 422, ['photos' => "$max photos maximum par ticket"]);
    }
}

function attach_photos(int $ticketId, array $names): void
{
    $st = db()->prepare('INSERT INTO ticket_photo (ticket_id, fichier) VALUES (?, ?)');
    foreach ($names as $n) {
        $st->execute([$ticketId, $n]);
    }
}
