# Redémarrage contrôlé pour charger b8b9d34 (action ROOT : `codex-admin`)
Constat : `agent-workspace.service` (système, PID 102245 depuis le 2026-11-17) et `aw-engine-mcp` ouverts avant 15:09 UTC gardent l'ancien `server/db.js`. Les nouveaux MCP (mémoire, engine) chargent déjà le correctif. Le service n'a pas besoin du redémarrage tant qu'il reste ouvert (docs/SQLITE_BUSY_STARTUP.md) : à planifier, pas urgent.
1. (`codex-qualif`) `node ~/projects/rustified-windows/scripts/pre-restart-check.mjs` → doit afficher `SAFE` (couvre toutes les sessions : base partagée). Sinon attendre ou annuler les travaux concernés.
2. (`codex-admin`) `sudo systemctl restart agent-workspace` (unité `Restart=always`).
3. Vérifier : `systemctl is-active agent-workspace` ; `curl -s 127.0.0.1:8787/api/health` ; `ps -o lstart= -p $(systemctl show -p MainPID --value agent-workspace)` postérieur à 15:09 UTC ; `engine_runtime_status` : baux `dispatcher` et `runs` renouvelés.
4. Retour arrière : `git -C ~/projects/agent-workspace revert b8b9d34` puis même redémarrage (aucune migration de données).
Les clients MCP déjà ouverts (autres sessions Claude) rechargent le correctif à leur prochain démarrage ; ne pas les tuer.
