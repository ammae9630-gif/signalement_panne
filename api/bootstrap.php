<?php
// Fichier chargé en première ligne par CHAQUE endpoint.
declare(strict_types=1);

header('Content-Type: application/json; charset=utf-8');

require_once __DIR__ . '/config/database.php';
require_once __DIR__ . '/helpers/sql.php';
require_once __DIR__ . '/helpers/response.php';
require_once __DIR__ . '/helpers/validator.php';
require_once __DIR__ . '/helpers/auth.php';
require_once __DIR__ . '/helpers/upload.php';
require_once __DIR__ . '/helpers/history.php';
require_once __DIR__ . '/helpers/format.php';
require_once __DIR__ . '/helpers/ticket_filters.php';
require_once __DIR__ . '/helpers/ticket_input.php';

date_default_timezone_set((string) cfg('timezone', 'Africa/Niamey'));

send_cors();

// Toute erreur inattendue (ex. base inaccessible) devient une réponse JSON propre
// au lieu d'une page d'erreur PHP qui révélerait des détails techniques.
set_exception_handler(function (Throwable $e) {
    error_log('[API] ' . $e->getMessage());
    json_error('Erreur interne du serveur', 500);
});
