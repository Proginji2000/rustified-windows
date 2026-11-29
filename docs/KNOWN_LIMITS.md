# Limites connues (à conserver ; ne pas contourner)
1. **Identité Unix partagée** : Claude, workers Codex, service et MCP tournent tous sous `codex-qualif`. Pas d'isolation entre agents ni entre workspaces ; seule la séparation `gh-broker` protège les identifiants GitHub. Conséquence : aucun secret, jeton ou donnée personnelle dans les prompts, fichiers ou handoffs.
2. **Sandbox Codex et git** : `.git` / `.git/worktrees/*` est en lecture seule pour les workers → ils ne commitent pas ; le coordinateur commite.
3. **Un écrivain par projet** (dispatcher) : parallélisme seulement entre projets enregistrés distincts.
4. **Transmission automatique du contexte** : absente pour les jobs simples (le rappel mémoire n'existe que pour les tâches de mission) ; `memory_recall` explicite possible. Utiliser les handoffs versionnés (scripts/ctx-*.sh). BACKLOG.
5. **Fencing des missions** : `stale_coordinator_fenced` / `blocked` reproductible (audit de p21-ctx-transfer-01, annulée). Pas de mission pour l'instant. BACKLOG.
6. **Hint `needs:["github"]`** inféré à tort d'un prompt mentionnant GitHub. Éviter ce mot dans les prompts de worker.
7. **C:\RustifiedLab** : `Utilisateurs authentifiés : Modify` hérité → ne jamais exécuter de code depuis ce dossier avec des droits élevés (voir admin-gate/).
8. **Opérations sensibles** (Hyper-V, DISM, ISO, disque, réseau, admin) : interdites aux agents tant que le canal admin-gate n'est pas installé, qualifié, et limité à ses verbes.
9. WinRust reste public ; le broker ne crée que des dépôts privés. Supermemory `writesEnabled=false` à conserver.
10. Quota codex-default ~74 % (reset 2026-12-03) : préserver, préférer Luna/Terra.
