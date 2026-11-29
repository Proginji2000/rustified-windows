# Canal administratif restreint Hyper-V / DISM pour RustifiedLab (PRÉPARÉ, NON INSTALLÉ)
Principe : l'agent (`p21-exec`, non admin) dépose une requête JSON dans `C:\RustifiedLab\gate\inbox` ; une tâche planifiée SYSTEM (`RL-AdminGate`, 1/min) la valide et exécute un verbe de la liste blanche, puis écrit le résultat dans `outbox`. Aucun privilège général accordé.
- Verbes : `vm-list`, `vm-status`, `vm-start`, `vm-stop` (arrêt propre), `vm-checkpoint`, `vm-restore` (VM nommées `RL-*` uniquement) ; `dism-wiminfo`, `dism-mount` (lecture seule), `dism-unmount` (/Discard). Pas de `/Online`, pas d'`Apply-Image`, pas de disque, pas de réseau, pas de commande libre.
- Chemins : sous `C:\RustifiedLab\images` et `\mount` ; `..`, liens symboliques/junctions refusés.
- Code et config dans `C:\ProgramData\RustifiedLabGate` (admins seuls) ; le dossier lab (modifiable par tous les utilisateurs authentifiés) n'héberge jamais de code exécuté. Le propriétaire du fichier requête doit être `p21-exec`.
- Journal : `C:\RustifiedLab\logs\gate.log`.
## Installation (administrateur, PowerShell élevé, après relecture)
```
cd <dossier admin-gate copié>; .\Install-RLAdminGate.ps1        # retrait : .\Install-RLAdminGate.ps1 -Uninstall
```
## Usage (p21-exec) : `.\rl-request.ps1 -Verb vm-status -Args @{vm='RL-lab1'}`
## Vérifié sans élévation (2026-11-29, mode `-ValidateOnly`) : 11 cas, 3 acceptés conformes, 8 rejetés (VM hors RL-*, injection, `..`, chemin hors lab, mountdir système, verbe libre, id invalide). **Non vérifié** : exécution réelle Hyper-V/DISM, ACL appliquées, tâche SYSTEM — qualification à faire après installation.
## Limites : fenêtre TOCTOU entre validation et DISM sur un fichier image modifiable par l'agent (impact : lecture seule) ; un administrateur reste nécessaire pour toute extension de verbes.
