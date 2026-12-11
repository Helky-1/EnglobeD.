# Attested Apple maintenance windows

Outil de préparation — **pas** une autorisation de reclaim disque. N’écrit pas
`rollout-policy-v1`, ne résout pas les leases, ne stoppe pas les writers, ne
supprime pas les ressources de build. Un merge de feature n’active pas un
cleanup global.

## Compatibilité

Les clients de build utilisent le protocole de lease v1. Vendor byte-for-byte
les helpers sous `tools/lib/apple_build_lease*` et
`tools/with-apple-build-lease.sh` (hashes : voir l’historique Plozz / 
`tools/apple-maintenance-policy.py protocol`).

```bash
tools/with-apple-build-lease.sh app/whole-release-lane -- command arguments
```

Envelopper **toute** la lane (génération, resolve, signature, builds, gaps).
Pas une commande à la fois. Python : authentifier et passer les descripteurs
de lease (`tools/run-bounded.py`) ; jamais `close_fds=False`.

## Englobed

Distribution sideload (Codemagic + Signulous) — pas TestFlight/fastlane comme
chemin produit. Les leases restent utiles si plusieurs agents partagent une
machine de build Apple ; ne pas contourner un build bloqué en purgeant caches
partagés.
