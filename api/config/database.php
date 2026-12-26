<?php
// Configuration + connexion PDO unique.

function config(): array
{
    static $config = null;
    if ($config === null) {
        $config = require __DIR__ . '/config.php';
    }
    return $config;
}

// Lit une clé de config avec une valeur par défaut :
// un ancien config.php (version 1) continue donc de fonctionner.
function cfg(string $key, $default = null)
{
    $c = config();
    return array_key_exists($key, $c) ? $c[$key] : $default;
}

function db(): PDO
{
    static $pdo = null;
    if ($pdo === null) {
        $c   = config()['db'];
        $dsn = "mysql:host={$c['host']};dbname={$c['name']};charset={$c['charset']}";
        $pdo = new PDO($dsn, $c['user'], $c['pass'], [
            PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,   // erreurs SQL = exceptions
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES   => false,                    // vraies requêtes préparées
        ]);
    }
    return $pdo;
}
