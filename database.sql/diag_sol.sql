-- phpMyAdmin SQL Dump
-- version 5.2.1
-- https://www.phpmyadmin.net/
--
-- Hôte : 127.0.0.1
-- Généré le : ven. 25 déc. 2026 à 23:46
-- Version du serveur : 10.4.32-MariaDB
-- Version de PHP : 8.2.12

SET SQL_MODE = "NO_AUTO_VALUE_ON_ZERO";
START TRANSACTION;
SET time_zone = "+00:00";


/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!40101 SET NAMES utf8mb4 */;

--
-- Base de données : `diag_sol`
--

-- --------------------------------------------------------

--
-- Structure de la table `categorie`
--

CREATE TABLE `categorie` (
  `id` int(10) UNSIGNED NOT NULL,
  `nom` varchar(80) NOT NULL,
  `description` varchar(255) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Déchargement des données de la table `categorie`
--

INSERT INTO `categorie` (`id`, `nom`, `description`) VALUES
(1, 'Réseau / Internet', 'Connexion lente, Wi-Fi, câble réseau'),
(2, 'Imprimante', 'Bourrage, toner, impression impossible'),
(3, 'Ordinateur', 'Poste qui ne démarre pas, lenteur, écran'),
(4, 'Électricité', 'Prise, éclairage, coupure'),
(5, 'Climatisation', 'Climatiseur en panne ou bruyant'),
(6, 'Autre', 'Toute autre panne');

-- --------------------------------------------------------

--
-- Structure de la table `commentaire`
--

CREATE TABLE `commentaire` (
  `id` int(10) UNSIGNED NOT NULL,
  `ticket_id` int(10) UNSIGNED NOT NULL,
  `utilisateur_id` int(10) UNSIGNED NOT NULL,
  `contenu` text NOT NULL,
  `client_ref` varchar(64) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Déchargement des données de la table `commentaire`
--

INSERT INTO `commentaire` (`id`, `ticket_id`, `utilisateur_id`, `contenu`, `client_ref`, `created_at`) VALUES
(1, 1, 1, 'Je vérifie le routeur ce matin.', NULL, '2026-11-16 14:45:32'),
(2, 1, 2, 'Merci, toujours coupé pour le moment.', NULL, '2026-11-17 00:45:32'),
(3, 3, 1, 'Carte mère remplacée, le poste fonctionne.', NULL, '2026-11-16 06:45:32'),
(4, 5, 4, 'Le disjoncteur de la salle B est défectueux, pièce commandée.', NULL, '2026-11-16 06:45:32'),
(5, 12, 5, 'Un technicien passe demain matin.', NULL, '2026-11-17 12:45:32'),
(6, 15, 1, 'patiente un peu', NULL, '2026-11-19 02:08:21'),
(7, 15, 2, 'd\'accord', NULL, '2026-11-19 02:08:56'),
(8, 15, 1, 'nous sommes entrains de faire le nécessaire pour résoudre à vos problème', NULL, '2026-11-19 02:10:17'),
(9, 15, 2, 'Merci à votre équipe pour la nécessité de répondre à mon problème', NULL, '2026-11-19 02:11:11'),
(10, 15, 1, 'nous allons t\'installer sur autres pour continuer ton travail avant d\'en trouver la solution', NULL, '2026-11-19 02:13:03'),
(11, 16, 1, 'je passais chez vous dans un instant', NULL, '2026-11-20 09:09:53'),
(12, 16, 2, 'D\'accord je vous attends avec enthousiasme', 'u2-hobztrd6iw-4c9g3v', '2026-11-20 09:11:31'),
(13, 17, 1, 'dans un instant', NULL, '2026-11-20 09:14:53'),
(14, 17, 2, 'D\'accord désolé de ne pas vous informer très tôt', 'u2-hobzxr8r2c-qaw05a', '2026-11-20 09:15:33');

-- --------------------------------------------------------

--
-- Structure de la table `commentaire_lu`
--

CREATE TABLE `commentaire_lu` (
  `ticket_id` int(10) UNSIGNED NOT NULL,
  `utilisateur_id` int(10) UNSIGNED NOT NULL,
  `dernier_commentaire_id` int(10) UNSIGNED NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Déchargement des données de la table `commentaire_lu`
--

INSERT INTO `commentaire_lu` (`ticket_id`, `utilisateur_id`, `dernier_commentaire_id`) VALUES
(1, 2, 2),
(6, 2, 0),
(12, 2, 5),
(15, 1, 10),
(15, 2, 10),
(16, 1, 12),
(16, 2, 12),
(17, 1, 14),
(17, 2, 14);

-- --------------------------------------------------------

--
-- Structure de la table `historique_ticket`
--

CREATE TABLE `historique_ticket` (
  `id` int(10) UNSIGNED NOT NULL,
  `ticket_id` int(10) UNSIGNED NOT NULL,
  `utilisateur_id` int(10) UNSIGNED DEFAULT NULL,
  `type_action` enum('creation','statut','assignation','modification','photo') NOT NULL,
  `ancienne_valeur` varchar(255) DEFAULT NULL,
  `nouvelle_valeur` varchar(255) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Déchargement des données de la table `historique_ticket`
--

INSERT INTO `historique_ticket` (`id`, `ticket_id`, `utilisateur_id`, `type_action`, `ancienne_valeur`, `nouvelle_valeur`, `created_at`) VALUES
(1, 1, 2, 'creation', NULL, 'Wi-Fi coupé au bureau 3', '2026-11-16 06:45:32'),
(2, 2, 2, 'creation', NULL, 'Imprimante bloquée', '2026-11-17 06:45:32'),
(3, 3, 3, 'creation', NULL, 'PC qui ne démarre plus', '2026-11-15 06:45:32'),
(4, 4, 3, 'creation', NULL, 'Climatiseur bruyant', '2026-11-18 01:45:32'),
(5, 5, 6, 'creation', NULL, 'Coupure de courant en salle B', '2026-11-14 06:45:32'),
(6, 6, 2, 'creation', NULL, 'Souris sans fil hors service', '2026-10-29 06:45:32'),
(7, 7, 3, 'creation', NULL, 'Écran qui clignote', '2026-10-14 06:45:32'),
(8, 8, 6, 'creation', NULL, 'Prise murale défectueuse', '2026-09-29 06:45:32'),
(9, 9, 2, 'creation', NULL, 'Switch réseau en panne', '2026-09-09 06:45:32'),
(10, 10, 6, 'creation', NULL, 'Imprimante : toner vide', '2026-08-15 06:45:32'),
(11, 11, 3, 'creation', NULL, 'Clavier défectueux', '2026-07-21 06:45:32'),
(12, 12, 2, 'creation', NULL, 'Climatisation en panne (direction)', '2026-11-17 06:45:32'),
(13, 13, 6, 'creation', NULL, 'Lenteur du réseau', '2026-11-12 06:45:32'),
(14, 14, 3, 'creation', NULL, 'Lampe grillée dans le couloir', '2026-06-21 06:45:32'),
(16, 1, 1, 'assignation', NULL, 'Moussa Technicien', '2026-11-16 07:45:32'),
(17, 1, 1, 'statut', 'ouvert', 'en_cours', '2026-11-16 08:45:32'),
(18, 3, 1, 'assignation', NULL, 'Moussa Technicien', '2026-11-15 08:45:32'),
(19, 3, 1, 'statut', 'ouvert', 'en_cours', '2026-11-15 09:45:32'),
(20, 3, 1, 'statut', 'en_cours', 'resolu', '2026-11-16 06:45:32'),
(21, 5, 4, 'assignation', NULL, 'Aïcha Technicienne', '2026-11-15 06:45:32'),
(22, 5, 4, 'statut', 'ouvert', 'en_cours', '2026-11-15 06:45:32'),
(23, 12, 5, 'assignation', NULL, 'Admin Système', '2026-11-17 10:45:32'),
(24, 12, 5, 'statut', 'ouvert', 'en_cours', '2026-11-17 11:45:32'),
(25, 13, 1, 'assignation', NULL, 'Moussa Technicien', '2026-11-18 19:57:12'),
(26, 15, 2, 'creation', NULL, 'plante de système d\'exploitation', '2026-11-19 02:06:28'),
(27, 15, 1, 'statut', 'ouvert', 'en_cours', '2026-11-19 02:07:53'),
(28, 15, 1, 'assignation', NULL, 'Moussa Technicien', '2026-11-19 02:07:53'),
(29, 15, 1, 'assignation', 'Moussa Technicien', 'Admin Système', '2026-11-19 02:11:27'),
(30, 15, 1, 'photo', NULL, '1 photo(s) ajoutée(s)', '2026-11-19 02:13:45'),
(31, 15, 1, 'assignation', 'Admin Système', 'Moussa Technicien', '2026-11-19 06:43:16'),
(32, 16, 2, 'creation', NULL, 'capture d\'écran', '2026-11-20 09:07:08'),
(33, 16, 2, 'photo', NULL, '3 photo(s) ajoutée(s)', '2026-11-20 09:07:52'),
(34, 17, 2, 'creation', NULL, 'Court circuit', '2026-11-20 09:14:23');

-- --------------------------------------------------------

--
-- Structure de la table `session_connexion`
--

CREATE TABLE `session_connexion` (
  `id` int(10) UNSIGNED NOT NULL,
  `utilisateur_id` int(10) UNSIGNED NOT NULL,
  `token_hash` char(64) NOT NULL,
  `appareil` varchar(100) NOT NULL DEFAULT 'Inconnu',
  `created_at` datetime NOT NULL,
  `derniere_activite` datetime NOT NULL,
  `expire_le` datetime NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Déchargement des données de la table `session_connexion`
--

INSERT INTO `session_connexion` (`id`, `utilisateur_id`, `token_hash`, `appareil`, `created_at`, `derniere_activite`, `expire_le`) VALUES
(2, 2, 'bc64f3bcdaf8853c08bdb0a6488206e5be45a3f3a540c338c7e46940c525480a', 'Mobile Flutter', '2026-11-18 14:14:58', '2026-11-18 14:35:00', '2026-12-18 14:14:58'),
(3, 1, '783c44f00eeaefba3de862b012f74014a5239fa1b771e9394484798bf643734b', 'Web (Win32)', '2026-11-18 20:59:14', '2026-11-20 22:09:59', '2026-12-18 20:59:14'),
(4, 2, '4f9c2e930eae6cd3ce97220c06772d5e888f5a38fdae29a15547e5d62712ff76', 'Mobile Flutter', '2026-11-19 02:26:12', '2026-11-19 02:36:47', '2026-12-19 02:26:12'),
(5, 2, '6197d6d717942c2a5e83f764f673e0140e5f42695917dd60c1517b4e702d5313', 'Mobile Flutter', '2026-11-19 03:04:11', '2026-11-19 03:20:11', '2026-12-19 03:04:11'),
(6, 2, '1534bdbddbb6cbba5361169951e694396b5b8ad3ddbadbd5a847454092254e95', 'Mobile Flutter', '2026-11-20 10:04:19', '2026-11-20 10:14:22', '2026-12-20 10:04:19');

-- --------------------------------------------------------

--
-- Structure de la table `tentative_connexion`
--

CREATE TABLE `tentative_connexion` (
  `id` int(10) UNSIGNED NOT NULL,
  `email` varchar(150) NOT NULL,
  `ip` varchar(45) NOT NULL,
  `created_at` datetime NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Structure de la table `ticket`
--

CREATE TABLE `ticket` (
  `id` int(10) UNSIGNED NOT NULL,
  `titre` varchar(150) NOT NULL,
  `description` text NOT NULL,
  `statut` enum('ouvert','en_cours','resolu','ferme') NOT NULL DEFAULT 'ouvert',
  `priorite` enum('basse','normale','haute') NOT NULL DEFAULT 'normale',
  `date_limite` date DEFAULT NULL,
  `utilisateur_id` int(10) UNSIGNED NOT NULL,
  `categorie_id` int(10) UNSIGNED NOT NULL,
  `technicien_id` int(10) UNSIGNED DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  `resolu_at` datetime DEFAULT NULL,
  `client_ref` varchar(64) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Déchargement des données de la table `ticket`
--

INSERT INTO `ticket` (`id`, `titre`, `description`, `statut`, `priorite`, `date_limite`, `utilisateur_id`, `categorie_id`, `technicien_id`, `created_at`, `updated_at`, `resolu_at`, `client_ref`) VALUES
(1, 'Wi-Fi coupé au bureau 3', 'Plus aucune connexion depuis ce matin dans tout le bureau 3.', 'en_cours', 'haute', '2026-11-19', 2, 1, 1, '2026-11-16 06:45:32', '2026-11-18 06:45:32', NULL, NULL),
(2, 'Imprimante bloquée', 'Bourrage papier récurrent sur l\'imprimante du couloir.', 'ouvert', 'normale', NULL, 2, 2, NULL, '2026-11-17 06:45:32', '2026-11-18 06:45:32', NULL, NULL),
(3, 'PC qui ne démarre plus', 'Écran noir au démarrage, voyant allumé.', 'resolu', 'haute', NULL, 3, 3, 1, '2026-11-15 06:45:32', '2026-11-18 06:45:32', '2026-11-16 07:45:32', NULL),
(4, 'Climatiseur bruyant', 'Bruit métallique dans la salle de réunion.', 'ouvert', 'basse', '2026-11-28', 3, 5, NULL, '2026-11-18 01:45:32', '2026-11-18 06:45:32', NULL, NULL),
(5, 'Coupure de courant en salle B', 'Les prises de la salle B ne sont plus alimentées.', 'en_cours', 'haute', '2026-11-17', 6, 4, 4, '2026-11-14 06:45:32', '2026-11-18 06:45:32', NULL, NULL),
(6, 'Souris sans fil hors service', 'La souris ne répond plus malgré le changement de pile.', 'ferme', 'basse', NULL, 2, 3, 4, '2026-10-29 06:45:32', '2026-11-18 06:45:32', '2026-10-31 07:45:32', NULL),
(7, 'Écran qui clignote', 'L\'écran du poste 12 clignote par intermittence.', 'resolu', 'normale', NULL, 3, 3, 1, '2026-10-14 06:45:32', '2026-11-18 06:45:32', '2026-10-16 07:45:32', NULL),
(8, 'Prise murale défectueuse', 'La prise du bureau 7 chauffe et sent le brûlé.', 'ferme', 'normale', NULL, 6, 4, 5, '2026-09-29 06:45:32', '2026-11-18 06:45:32', '2026-10-02 07:45:32', NULL),
(9, 'Switch réseau en panne', 'Le switch de l\'étage 2 ne s\'allume plus.', 'resolu', 'haute', NULL, 2, 1, 5, '2026-09-09 06:45:32', '2026-11-18 06:45:32', '2026-09-10 07:45:32', NULL),
(10, 'Imprimante : toner vide', 'Plus de toner noir sur l\'imprimante de la comptabilité.', 'resolu', 'basse', NULL, 6, 2, 4, '2026-08-15 06:45:32', '2026-11-18 06:45:32', '2026-08-16 07:45:32', NULL),
(11, 'Clavier défectueux', 'Plusieurs touches ne fonctionnent plus.', 'ferme', 'normale', NULL, 3, 3, 1, '2026-07-21 06:45:32', '2026-11-18 06:45:32', '2026-07-23 07:45:32', NULL),
(12, 'Climatisation en panne (direction)', 'Le climatiseur du bureau de la direction ne refroidit plus.', 'en_cours', 'haute', '2026-11-21', 2, 5, 5, '2026-11-17 06:45:32', '2026-11-18 06:45:32', NULL, NULL),
(13, 'Lenteur du réseau', 'Le réseau est très lent en fin de journée.', 'ouvert', 'normale', '2026-11-16', 6, 1, 1, '2026-11-12 06:45:32', '2026-11-18 19:57:12', NULL, NULL),
(14, 'Lampe grillée dans le couloir', 'La lampe du couloir nord est grillée.', 'resolu', 'basse', NULL, 3, 4, 4, '2026-06-21 06:45:32', '2026-11-18 06:45:32', '2026-06-22 07:45:32', NULL),
(15, 'plante de système d\'exploitation', 'l\'ordinateur ne démarre pas', 'en_cours', 'normale', '2026-11-22', 2, 3, 1, '2026-11-19 02:06:28', '2026-11-19 06:43:16', NULL, NULL),
(16, 'capture d\'écran', 'le desktops hp élite Book refuse de faire le capture d\'écran', 'ouvert', 'normale', '2026-11-23', 2, 3, NULL, '2026-11-20 09:07:08', '2026-11-20 09:11:31', NULL, 'u2-hobzpepjzi-1xybcn4'),
(17, 'Court circuit', 'court circuit au niveau de prise', 'ouvert', 'normale', '2026-11-17', 2, 4, NULL, '2026-11-20 09:14:23', '2026-11-20 09:15:33', NULL, 'u2-hobzw2fe6j-vl39un');

-- --------------------------------------------------------

--
-- Structure de la table `ticket_photo`
--

CREATE TABLE `ticket_photo` (
  `id` int(10) UNSIGNED NOT NULL,
  `ticket_id` int(10) UNSIGNED NOT NULL,
  `fichier` varchar(255) NOT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Déchargement des données de la table `ticket_photo`
--

INSERT INTO `ticket_photo` (`id`, `ticket_id`, `fichier`, `created_at`) VALUES
(1, 15, 'ee8c60ee5504b7f9f760e4ed79349b7a.jpg', '2026-11-19 02:06:28'),
(2, 15, '14a177aca9a53b4ef2a2ecf3177b335b.jpg', '2026-11-19 02:06:28'),
(3, 15, 'c2086f68c4022a09f0f4416b085bff3f.jpg', '2026-11-19 02:06:28'),
(4, 15, '6c487a277d3728fc3e6de8e6f9cefab7.jpg', '2026-11-19 02:06:28'),
(5, 15, 'd0688ed40daf0862f33c5afa4f7cf752.png', '2026-11-19 02:13:45'),
(6, 16, '2c38a50de3990faa2dabefd4f97c98b0.jpg', '2026-11-20 09:07:51'),
(7, 16, '2670fc43499bf40ff669655061d093d1.jpg', '2026-11-20 09:07:51'),
(8, 16, '3893d9a86bcd768a45ad710378a86ccb.jpg', '2026-11-20 09:07:51'),
(9, 17, '1e53b66c0fe7f1a07f1783eb13daa5d9.jpg', '2026-11-20 09:14:23'),
(10, 17, '4045fc1d5083f1fcdc8b625175e957b7.jpg', '2026-11-20 09:14:23');

-- --------------------------------------------------------

--
-- Structure de la table `utilisateur`
--

CREATE TABLE `utilisateur` (
  `id` int(10) UNSIGNED NOT NULL,
  `nom` varchar(100) NOT NULL,
  `email` varchar(150) NOT NULL,
  `mot_de_passe` varchar(255) NOT NULL,
  `role` enum('employe','technicien','admin') NOT NULL DEFAULT 'employe',
  `actif` tinyint(1) NOT NULL DEFAULT 1,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Déchargement des données de la table `utilisateur`
--

INSERT INTO `utilisateur` (`id`, `nom`, `email`, `mot_de_passe`, `role`, `actif`, `created_at`) VALUES
(1, 'Moussa Technicien', 'tech@demo.com', '$2y$10$uHTl3Iu3iXjwBrZ..ZRGju3XgCOYsQit/nT/qJolEZQRLJZOOd4Rm', 'technicien', 1, '2026-11-18 06:45:32'),
(2, 'Ibrahim Employé', 'employe@demo.com', '$2y$10$/wG4tdRah//Borujje/mnu1YcoSGwscSSTfldZKJvrLde4NysOaLi', 'employe', 1, '2026-11-18 06:45:32'),
(3, 'Awa Employée', 'awa@demo.com', '$2y$10$SsEILxbcivAozVMEYJSsneJVy6SumXiIF1hlOMw/mvaUCZjGeEzge', 'employe', 1, '2026-11-18 06:45:32'),
(4, 'Aïcha Technicienne', 'tech2@demo.com', '$2y$10$uHTl3Iu3iXjwBrZ..ZRGju3XgCOYsQit/nT/qJolEZQRLJZOOd4Rm', 'technicien', 1, '2026-11-18 06:45:32'),
(5, 'Admin Système', 'admin@demo.com', '$2y$10$jGreJgIctvbZ3p4z5M1eoOTiibgYV0VDo3WRG2B6jORFZjsNdLo5y', 'admin', 1, '2026-11-18 06:45:32'),
(6, 'Fatou Employée', 'fatou@demo.com', '$2y$10$SsEILxbcivAozVMEYJSsneJVy6SumXiIF1hlOMw/mvaUCZjGeEzge', 'employe', 1, '2026-11-18 06:45:32');

--
-- Index pour les tables déchargées
--

--
-- Index pour la table `categorie`
--
ALTER TABLE `categorie`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `nom` (`nom`);

--
-- Index pour la table `commentaire`
--
ALTER TABLE `commentaire`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_commentaire_client_ref` (`utilisateur_id`,`client_ref`),
  ADD KEY `idx_commentaire_ticket` (`ticket_id`);

--
-- Index pour la table `commentaire_lu`
--
ALTER TABLE `commentaire_lu`
  ADD PRIMARY KEY (`ticket_id`,`utilisateur_id`),
  ADD KEY `fk_lu_utilisateur` (`utilisateur_id`);

--
-- Index pour la table `historique_ticket`
--
ALTER TABLE `historique_ticket`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_histo_utilisateur` (`utilisateur_id`),
  ADD KEY `idx_histo_ticket` (`ticket_id`);

--
-- Index pour la table `session_connexion`
--
ALTER TABLE `session_connexion`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `token_hash` (`token_hash`),
  ADD KEY `idx_session_utilisateur` (`utilisateur_id`);

--
-- Index pour la table `tentative_connexion`
--
ALTER TABLE `tentative_connexion`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_tentative_email` (`email`,`created_at`),
  ADD KEY `idx_tentative_ip` (`ip`,`created_at`);

--
-- Index pour la table `ticket`
--
ALTER TABLE `ticket`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_ticket_client_ref` (`utilisateur_id`,`client_ref`),
  ADD KEY `idx_ticket_statut` (`statut`),
  ADD KEY `idx_ticket_categorie` (`categorie_id`),
  ADD KEY `idx_ticket_utilisateur` (`utilisateur_id`),
  ADD KEY `idx_ticket_technicien` (`technicien_id`);

--
-- Index pour la table `ticket_photo`
--
ALTER TABLE `ticket_photo`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_photo_ticket` (`ticket_id`);

--
-- Index pour la table `utilisateur`
--
ALTER TABLE `utilisateur`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `email` (`email`);

--
-- AUTO_INCREMENT pour les tables déchargées
--

--
-- AUTO_INCREMENT pour la table `categorie`
--
ALTER TABLE `categorie`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=7;

--
-- AUTO_INCREMENT pour la table `commentaire`
--
ALTER TABLE `commentaire`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=15;

--
-- AUTO_INCREMENT pour la table `historique_ticket`
--
ALTER TABLE `historique_ticket`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=35;

--
-- AUTO_INCREMENT pour la table `session_connexion`
--
ALTER TABLE `session_connexion`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=7;

--
-- AUTO_INCREMENT pour la table `tentative_connexion`
--
ALTER TABLE `tentative_connexion`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT pour la table `ticket`
--
ALTER TABLE `ticket`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=18;

--
-- AUTO_INCREMENT pour la table `ticket_photo`
--
ALTER TABLE `ticket_photo`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=11;

--
-- AUTO_INCREMENT pour la table `utilisateur`
--
ALTER TABLE `utilisateur`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=7;

--
-- Contraintes pour les tables déchargées
--

--
-- Contraintes pour la table `commentaire`
--
ALTER TABLE `commentaire`
  ADD CONSTRAINT `fk_commentaire_ticket` FOREIGN KEY (`ticket_id`) REFERENCES `ticket` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `fk_commentaire_utilisateur` FOREIGN KEY (`utilisateur_id`) REFERENCES `utilisateur` (`id`) ON DELETE CASCADE;

--
-- Contraintes pour la table `commentaire_lu`
--
ALTER TABLE `commentaire_lu`
  ADD CONSTRAINT `fk_lu_ticket` FOREIGN KEY (`ticket_id`) REFERENCES `ticket` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `fk_lu_utilisateur` FOREIGN KEY (`utilisateur_id`) REFERENCES `utilisateur` (`id`) ON DELETE CASCADE;

--
-- Contraintes pour la table `historique_ticket`
--
ALTER TABLE `historique_ticket`
  ADD CONSTRAINT `fk_histo_ticket` FOREIGN KEY (`ticket_id`) REFERENCES `ticket` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `fk_histo_utilisateur` FOREIGN KEY (`utilisateur_id`) REFERENCES `utilisateur` (`id`) ON DELETE SET NULL;

--
-- Contraintes pour la table `session_connexion`
--
ALTER TABLE `session_connexion`
  ADD CONSTRAINT `fk_session_utilisateur` FOREIGN KEY (`utilisateur_id`) REFERENCES `utilisateur` (`id`) ON DELETE CASCADE;

--
-- Contraintes pour la table `ticket`
--
ALTER TABLE `ticket`
  ADD CONSTRAINT `fk_ticket_categorie` FOREIGN KEY (`categorie_id`) REFERENCES `categorie` (`id`),
  ADD CONSTRAINT `fk_ticket_technicien` FOREIGN KEY (`technicien_id`) REFERENCES `utilisateur` (`id`) ON DELETE SET NULL,
  ADD CONSTRAINT `fk_ticket_utilisateur` FOREIGN KEY (`utilisateur_id`) REFERENCES `utilisateur` (`id`) ON DELETE CASCADE;

--
-- Contraintes pour la table `ticket_photo`
--
ALTER TABLE `ticket_photo`
  ADD CONSTRAINT `fk_photo_ticket` FOREIGN KEY (`ticket_id`) REFERENCES `ticket` (`id`) ON DELETE CASCADE;
COMMIT;

/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
