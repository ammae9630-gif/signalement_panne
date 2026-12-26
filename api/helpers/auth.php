<?php
// Authentification par jeton ("Bearer token") avec SESSIONS.
//
// Fonctionnement :
//   1. login/register -> le serveur génère un jeton aléatoire (64 caractères) et le renvoie.
//      En base, on ne garde que son empreinte SHA-256, avec l'appareil et la date d'expiration.
//   2. chaque requête protégée envoie  Authorization: Bearer <jeton>
//   3. require_auth() retrouve la session (non expirée, compte actif) et contrôle le rôle.
// Un même compte peut avoir plusieurs sessions : un téléphone ET un ordinateur en même temps.

function bearer_token(): ?string
{
    $header = $_SERVER['HTTP_AUTHORIZATION'] ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION'] ?? '';
    if ($header === '' && function_exists('getallheaders')) {
        foreach (getallheaders() as $name => $value) {
            if (strtolower($name) === 'authorization') {
                $header = $value;
            }
        }
    }
    if (preg_match('/^Bearer\s+(\S+)$/i', $header, $m)) {
        return $m[1];
    }
    return null;
}

function client_ip(): string
{
    // On n'utilise pas X-Forwarded-For : il peut être falsifié par le client.
    return substr($_SERVER['REMOTE_ADDR'] ?? '0.0.0.0', 0, 45);
}

// Nom de l'appareil : fourni par l'application ("Mobile Flutter", "Web") ou à défaut le navigateur
function device_name(array $in): string
{
    $name = trim((string) ($in['appareil'] ?? ''));
    if ($name === '') {
        $name = $_SERVER['HTTP_USER_AGENT'] ?? 'Inconnu';
    }
    $name = preg_replace('/[\x00-\x1F]/', '', $name);
    return function_exists('mb_substr') ? mb_substr($name, 0, 100) : substr($name, 0, 100);
}

function issue_token(int $userId, string $appareil): string
{
    $ttl   = (int) cfg('token_ttl_days', 30);
    $token = bin2hex(random_bytes(32));
    $now   = now_str();

    // Ménage : on supprime les sessions expirées
    db()->prepare('DELETE FROM session_connexion WHERE expire_le < ?')->execute([$now]);

    $st = db()->prepare(
        'INSERT INTO session_connexion (utilisateur_id, token_hash, appareil, created_at, derniere_activite, expire_le)
         VALUES (?, ?, ?, ?, ?, ?)'
    );
    $st->execute([$userId, hash('sha256', $token), $appareil, $now, $now, now_str(time() + $ttl * 86400)]);
    return $token;
}

// Utilisateur de la requête en cours (ou null) ; contient aussi session_id
function current_user(): ?array
{
    $token = bearer_token();
    if ($token === null) {
        return null;
    }
    $st = db()->prepare(
        'SELECT s.id AS session_id, s.derniere_activite, u.id, u.nom, u.email, u.role
         FROM session_connexion s JOIN utilisateur u ON u.id = s.utilisateur_id
         WHERE s.token_hash = ? AND s.expire_le > ? AND u.actif = 1'
    );
    $st->execute([hash('sha256', $token), now_str()]);
    $row = $st->fetch();
    if (!$row) {
        return null;
    }
    // On note l'activité au maximum toutes les 5 minutes (évite une écriture à chaque requête)
    if (time() - strtotime($row['derniere_activite']) > 300) {
        db()->prepare('UPDATE session_connexion SET derniere_activite = ? WHERE id = ?')
            ->execute([now_str(), $row['session_id']]);
    }
    $row['id']         = (int) $row['id'];
    $row['session_id'] = (int) $row['session_id'];
    unset($row['derniere_activite']);
    return $row;
}

// Exige un utilisateur connecté, et éventuellement un rôle précis.
function require_auth(array $roles = []): array
{
    $user = current_user();
    if (!$user) {
        json_error('Authentification requise', 401);
    }
    if ($roles && !in_array($user['role'], $roles, true)) {
        json_error('Accès refusé pour votre rôle', 403);
    }
    return $user;
}

// Technicien ou admin
function is_staff(array $user): bool
{
    return in_array($user['role'], ['technicien', 'admin'], true);
}

// ---------- Limitation des tentatives de connexion (anti « brute force ») ----------

function login_check_rate_limit(string $email): void
{
    $window = (int) cfg('login_window_minutes', 15);
    $since  = now_str(time() - $window * 60);

    // Ménage : on oublie les échecs de plus d'un jour
    db()->prepare('DELETE FROM tentative_connexion WHERE created_at < ?')->execute([now_str(time() - 86400)]);

    $st = db()->prepare('SELECT COUNT(*) FROM tentative_connexion WHERE email = ? AND created_at >= ?');
    $st->execute([$email, $since]);
    $byEmail = (int) $st->fetchColumn();

    $st = db()->prepare('SELECT COUNT(*) FROM tentative_connexion WHERE ip = ? AND created_at >= ?');
    $st->execute([client_ip(), $since]);
    $byIp = (int) $st->fetchColumn();

    if ($byEmail >= (int) cfg('login_max_attempts', 5) || $byIp >= (int) cfg('login_max_attempts_ip', 20)) {
        header('Retry-After: ' . ($window * 60));
        json_error("Trop de tentatives échouées. Réessayez dans $window minutes.", 429);
    }
}

function login_record_failure(string $email): void
{
    db()->prepare('INSERT INTO tentative_connexion (email, ip, created_at) VALUES (?, ?, ?)')
        ->execute([$email, client_ip(), now_str()]);
}

function login_clear_failures(string $email): void
{
    db()->prepare('DELETE FROM tentative_connexion WHERE email = ?')->execute([$email]);
}
