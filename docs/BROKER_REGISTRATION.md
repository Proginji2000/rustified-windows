# Enregistrement de `Proginji2000/rustified-windows` dans le broker (préparé, NON exécuté)
Slug : `rustified-windows`. État vérifié : `aw-gh repo-view rustified-windows` → code 4 (non enregistré). Ne pas contourner.
## Action administrateur (compte `codex-admin`, une fois)
```
sudo /usr/local/libexec/aw-gh-admin allow rustified-windows
```
## Vérification (compte `codex-qualif`, lecture seule)
```
sudo -n -u gh-broker /usr/local/libexec/aw-gh whoami                 # broker=gh-broker authenticated=yes
sudo -n -u gh-broker /usr/local/libexec/aw-gh repo-view rustified-windows   # code 0 attendu, dépôt privé
```
## Après enregistrement uniquement (coordinateur)
```
git -C ~/projects/rustified-windows remote add origin https://github.com/Proginji2000/rustified-windows.git   # sans identifiant
B=$(mktemp --suffix=.bundle); git -C ~/projects/rustified-windows bundle create "$B" main && sudo -n -u gh-broker /usr/local/libexec/aw-gh push rustified-windows - main < "$B"; rm -f "$B"
```
Réserves : le broker n'a ni clone, ni pull, ni PR ; un push d'un historique local indépendant de a99a15f serait refusé/divergent → importer d'abord le dépôt existant par bundle (voir RUNBOOK). WinRust : ne pas enregistrer ici (public, hors périmètre).
