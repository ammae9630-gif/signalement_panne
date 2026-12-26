<?php
// Journal des événements d'un ticket (table historique_ticket).
// type : creation | statut | assignation | modification | photo

function log_history(int $ticketId, ?int $userId, string $type, ?string $ancienne = null, ?string $nouvelle = null): void
{
    $st = db()->prepare(
        'INSERT INTO historique_ticket (ticket_id, utilisateur_id, type_action, ancienne_valeur, nouvelle_valeur)
         VALUES (?, ?, ?, ?, ?)'
    );
    // Les valeurs sont tronquées à la taille de la colonne (255)
    $cut = function (?string $s) {
        if ($s === null) {
            return null;
        }
        return function_exists('mb_substr') ? mb_substr($s, 0, 255) : substr($s, 0, 255);
    };
    $st->execute([$ticketId, $userId, $type, $cut($ancienne), $cut($nouvelle)]);
}

function ticket_history(int $ticketId): array
{
    $st = db()->prepare(
        'SELECT h.id, h.type_action, h.ancienne_valeur, h.nouvelle_valeur, h.created_at, u.nom AS auteur
         FROM historique_ticket h LEFT JOIN utilisateur u ON u.id = h.utilisateur_id
         WHERE h.ticket_id = ? ORDER BY h.created_at ASC, h.id ASC'
    );
    $st->execute([$ticketId]);
    $rows = $st->fetchAll();
    foreach ($rows as &$r) {
        $r['id'] = (int) $r['id'];
    }
    return $rows;
}
