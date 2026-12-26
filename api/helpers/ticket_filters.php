<?php
// Filtres, tri et pagination de la liste des tickets (utilisés par list.php et export.php).
//
// Paramètres GET acceptés :
//   statut=ouvert,en_cours   priorite=haute   categorie_id=3
//   technicien_id=me | none | 4      q=texte (ou numéro du ticket)
//   en_retard=1     du=2026-01-01     au=2026-12-31
//   sort=created_at|updated_at|titre|priorite|statut|date_limite|categorie   order=asc|desc
//   page=1   per_page=20

// Liste de valeurs séparées par des virgules, chacune devant appartenir à $allowed
function csv_param(string $name, array $allowed): array
{
    if (!isset($_GET[$name]) || trim((string) $_GET[$name]) === '') {
        return [];
    }
    $values = array_unique(array_filter(array_map('trim', explode(',', (string) $_GET[$name])), 'strlen'));
    foreach ($values as $v) {
        if (!in_array($v, $allowed, true)) {
            json_error("Valeur invalide pour « $name »", 422, [$name => 'Valeurs : ' . implode(', ', $allowed)]);
        }
    }
    return array_values($values);
}

// Retourne [clause WHERE (ou chaîne vide), paramètres]
function ticket_filters(array $user): array
{
    $where  = [];
    $params = [];

    // Un employé ne voit que ses propres tickets, quoi qu'il demande
    if (!is_staff($user)) {
        $where[]  = 't.utilisateur_id = ?';
        $params[] = $user['id'];
    }

    foreach (['statut' => STATUTS, 'priorite' => PRIORITES] as $col => $allowed) {
        $vals = csv_param($col, $allowed);
        if ($vals) {
            $where[] = "t.$col IN (" . implode(',', array_fill(0, count($vals), '?')) . ')';
            $params  = array_merge($params, $vals);
        }
    }

    if (!empty($_GET['categorie_id'])) {
        $where[]  = 't.categorie_id = ?';
        $params[] = (int) $_GET['categorie_id'];
    }

    if (isset($_GET['technicien_id']) && $_GET['technicien_id'] !== '') {
        $t = (string) $_GET['technicien_id'];
        if ($t === 'none') {
            $where[] = 't.technicien_id IS NULL';
        } elseif ($t === 'me') {
            $where[]  = 't.technicien_id = ?';
            $params[] = $user['id'];
        } else {
            $where[]  = 't.technicien_id = ?';
            $params[] = (int) $t;
        }
    }

    if (isset($_GET['q']) && trim((string) $_GET['q']) !== '') {
        $q    = trim((string) $_GET['q']);
        $like = '%' . sql_like_escape($q) . '%';
        $cond = "(t.titre LIKE ? ESCAPE '!' OR t.description LIKE ? ESCAPE '!'";
        $params[] = $like;
        $params[] = $like;
        // « 12 » ou « #12 » retrouve aussi le ticket numéro 12
        if (preg_match('/^#?(\d{1,9})$/', $q, $m)) {
            $cond    .= ' OR t.id = ?';
            $params[] = (int) $m[1];
        }
        $where[] = $cond . ')';
    }

    if (!empty($_GET['en_retard'])) {
        $where[]  = "(t.date_limite IS NOT NULL AND t.date_limite < ? AND t.statut IN ('ouvert','en_cours'))";
        $params[] = date('Y-m-d');
    }

    foreach (['du' => ['>=', ' 00:00:00'], 'au' => ['<=', ' 23:59:59']] as $key => [$op, $suffix]) {
        if (!empty($_GET[$key])) {
            $d = (string) $_GET[$key];
            if (!valid_date($d)) {
                json_error('Données invalides', 422, [$key => 'Format attendu : AAAA-MM-JJ']);
            }
            $where[]  = "t.created_at $op ?";
            $params[] = $d . $suffix;
        }
    }

    return [$where ? ' WHERE ' . implode(' AND ', $where) : '', $params];
}

// Clause ORDER BY (liste blanche : jamais de valeur du client directement dans le SQL)
function ticket_order(): string
{
    $sort  = (string) ($_GET['sort'] ?? 'created_at');
    $order = strtolower((string) ($_GET['order'] ?? 'desc'));
    if (!in_array($order, ['asc', 'desc'], true)) {
        json_error('Données invalides', 422, ['order' => 'Valeurs : asc, desc']);
    }
    $dir = strtoupper($order);

    $columns = [
        'created_at'  => 't.created_at',
        'updated_at'  => 't.updated_at',
        'titre'       => 't.titre',
        'priorite'    => "CASE t.priorite WHEN 'haute' THEN 3 WHEN 'normale' THEN 2 ELSE 1 END",
        'statut'      => "CASE t.statut WHEN 'ouvert' THEN 1 WHEN 'en_cours' THEN 2 WHEN 'resolu' THEN 3 ELSE 4 END",
        'date_limite' => 't.date_limite',
        'categorie'   => 'c.nom',
    ];
    if (!isset($columns[$sort])) {
        json_error('Données invalides', 422, ['sort' => 'Valeurs : ' . implode(', ', array_keys($columns))]);
    }
    // Pour la date limite, les tickets sans échéance passent toujours en dernier
    $first = $sort === 'date_limite' ? '(t.date_limite IS NULL) ASC, ' : '';
    return " ORDER BY $first{$columns[$sort]} $dir, t.id DESC";
}
