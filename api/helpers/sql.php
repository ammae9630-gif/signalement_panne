<?php
// Petites fonctions SQL qui dépendent du moteur (MySQL en production,
// SQLite seulement pour les tests automatiques).

function db_driver(): string
{
    return db()->getAttribute(PDO::ATTR_DRIVER_NAME);
}

// Mois d'une colonne date, au format 2026-11
function sql_month(string $col): string
{
    return db_driver() === 'sqlite' ? "strftime('%Y-%m', $col)" : "DATE_FORMAT($col, '%Y-%m')";
}

// Nombre de minutes entre deux colonnes date
function sql_minutes_between(string $from, string $to): string
{
    return db_driver() === 'sqlite'
        ? "((julianday($to) - julianday($from)) * 1440)"
        : "TIMESTAMPDIFF(MINUTE, $from, $to)";
}

// Échappe % et _ pour un LIKE ... ESCAPE '!'
function sql_like_escape(string $s): string
{
    return str_replace(['!', '%', '_'], ['!!', '!%', '!_'], $s);
}

// Date/heure PHP au format SQL (utilisée pour les sessions et la limitation de tentatives)
function now_str(?int $timestamp = null): string
{
    return date('Y-m-d H:i:s', $timestamp ?? time());
}
