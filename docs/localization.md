# Localization (Englobed / tvOS)

Contrat d’ingénierie des chaînes. Pipeline de revue :
[translations.md](translations.md).

## Modèle

L’UI vit surtout dans des packages Swift ; le shell `App/` reste mince. Au
runtime, les lookups résolvent contre **`Bundle.main`**. Une **seule** catalog
app (`App/Resources/Localizable.xcstrings` — chemin hérité possible) est la
source des traductions tvOS.

- Pas de `.xcstrings` par module Feature.
- **Top Shelf** est un bundle séparé : ses chaînes n’entrent pas dans la catalog
  app (le sync les exclut).
- Pas de cible iOS/iPadOS à synchroniser pour Englobed.

## Ajouter / changer une chaîne

1. Écrire la chaîne en Swift (règles ci-dessous).
2. `tools/l10n-sync.py` (préférer `--platform tvos` en itération ; un passage
   complet avant merge si le tool l’exige encore).
3. Committer Swift **et** catalog ensemble.

```sh
tools/l10n-sync.py --platform tvos
tools/l10n-sync.py --check
```

Ne pas éditer `Localizable.xcstrings` à la main. Ne pas avancer le snapshot
source avant les checks.

## Règles source

- Anglais source finalisé avec le mainteneur avant traduction.
- Commentaires traducteur : où la chaîne apparaît, sens des placeholders.
- Clés sémantiques distinctes pour les homographes.
- Plurals Apple réels ; pas de concaténation de phrases traduites.
- Pas de marques / codecs / contenu runtime dans la copy UI.

## Hors scope

Traductions communautaires PR directes sur la catalog, sync dual iOS+tvOS comme
contrat Englobed, chaînes pour serveurs/trackers/shares/musique hors produit.
