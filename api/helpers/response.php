<?php
// Outils pour produire des réponses JSON homogènes.
//   succès : {"success": true,  "data": ..., "meta": {...}}   (meta : seulement pour les listes paginées)
//   erreur : {"success": false, "message": "...", "errors": {...}}

function send_cors(): void
{
    header('Access-Control-Allow-Origin: *');
    header('Access-Control-Allow-Headers: Content-Type, Authorization');
    header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
    // Le navigateur envoie une requête OPTIONS de "pré-vérification" : on répond vide.
    if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') {
        http_response_code(204);
        exit;
    }
}

function json_response($data, int $code = 200, ?array $meta = null)
{
    http_response_code($code);
    $body = ['success' => true, 'data' => $data];
    if ($meta !== null) {
        $body['meta'] = $meta;
    }
    echo json_encode($body, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

function json_error(string $message, int $code = 400, array $errors = [])
{
    http_response_code($code);
    $body = ['success' => false, 'message' => $message];
    if ($errors) {
        $body['errors'] = $errors;
    }
    echo json_encode($body, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

function require_method(string $method): void
{
    if (($_SERVER['REQUEST_METHOD'] ?? '') !== $method) {
        json_error("Méthode non autorisée (attendu : $method)", 405);
    }
}

// Lit le corps JSON de la requête ; accepte aussi un formulaire classique.
function json_input(): array
{
    $raw = file_get_contents('php://input');
    if ($raw !== false && trim($raw) !== '') {
        $data = json_decode($raw, true);
        if (!is_array($data)) {
            json_error('Corps de requête JSON invalide', 400);
        }
        return $data;
    }
    return $_POST;
}

// Pagination : ?page=2&per_page=20
function pagination_params(int $defaultPer = 20, int $maxPer = 100): array
{
    $page = max(1, (int) ($_GET['page'] ?? 1));
    $per  = (int) ($_GET['per_page'] ?? $defaultPer);
    if ($per < 1) {
        $per = $defaultPer;
    }
    if ($per > $maxPer) {
        $per = $maxPer;
    }
    return [$page, $per];
}

function pagination_meta(int $page, int $perPage, int $total): array
{
    return [
        'page'        => $page,
        'per_page'    => $perPage,
        'total'       => $total,
        'total_pages' => max(1, (int) ceil($total / $perPage)),
    ];
}

// URL de base de l'API (ex. http://192.168.1.10/diag-sol/api)
function api_base_url(): string
{
    $scheme = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off') ? 'https' : 'http';
    $dir    = rtrim(str_replace('\\', '/', dirname(dirname($_SERVER['SCRIPT_NAME']))), '/');
    return $scheme . '://' . $_SERVER['HTTP_HOST'] . $dir;
}
