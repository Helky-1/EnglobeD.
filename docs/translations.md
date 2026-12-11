# Translations (Englobed)

Comment les traductions sont produites et importées. Règles source :
[localization.md](localization.md).

## Flux

1. Packet source (clés, anglais, commentaires, plurals).
2. Traduction + **revue indépendante** hors Git (batch borné).
3. Import via `tools/l10n-import.py` seulement — agents / PR ne touchent pas
   directement `Localizable.xcstrings`.
4. Snapshot `tools/l10n-source-snapshot.json` mis à jour **après** checks.

## Politique

Modèle + revue acceptable pour livrer une app non anglaise-only ; corrections
utilisateurs bienvenues. Contexte fort dans les commentaires de clés.

## Interdits

- Édition manuelle de la catalog.
- Avancer le snapshot avant sync/import valides.
- Mélanger des clés hors périmètre Englobed (serveurs, trackers, iOS-only)
  dans de nouveaux packets sans nettoyage.
