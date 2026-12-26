<?php
// Configuration générale de l'API : à adapter à votre machine.
// (Les clés absentes de ce fichier prennent une valeur par défaut : voir cfg() dans database.php)
return [
    'db' => [
        'host'    => 'localhost',
        'name'    => 'diag_sol',
        'user'    => 'root',
        'pass'    => '',            // XAMPP : vide par défaut
        'charset' => 'utf8mb4',
    ],

    // Code secret à fournir pour créer soi-même un compte "technicien"
    // (sans lui, toute inscription crée un simple "employé").
    // Le rôle "admin" ne s'obtient jamais par inscription : un admin promeut un compte.
    'tech_code' => 'TECH2026',

    // Photos
    'upload_dir' => __DIR__ . '/../uploads/',
    'max_upload' => 5 * 1024 * 1024,   // 5 Mo par photo
    'max_photos' => 5,                 // photos par ticket

    // Sécurité des connexions
    'token_ttl_days'        => 30,     // durée de vie d'un jeton (puis il faut se reconnecter)
    'password_min'          => 8,      // longueur minimale d'un nouveau mot de passe
    'login_max_attempts'    => 5,      // échecs autorisés par email ...
    'login_max_attempts_ip' => 20,     // ... et par adresse IP
    'login_window_minutes'  => 15,     // ... pendant cette fenêtre de temps

    'timezone' => 'Africa/Niamey',
];
