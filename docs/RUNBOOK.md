# Rustified Windows — exploitation (VM9501)

## Rôles
- **Coordinateur (Claude)** seul : commits, intégration/merge, GitHub (broker), fichiers de handoff, accès pc-principal/pc-wsl.
- **Workers (Codex)** : écrivent des fichiers dans leur propre workspace uniquement. Ni `git commit`, ni GitHub, ni pc-principal, ni secret, ni opération sensible (Hyper-V, DISM, ISO, disque, réseau) : voir docs/KNOWN_LIMITS.md.
- Un projet Agent Workspace **réellement distinct par agent écrivain** (jamais deux enregistrements du même chemin, jamais de lien symbolique).

## État de l'outillage (preuves : QUALIF-REPORT du dépôt p21-qualif-rustified-ws)
- pc-principal / `p21-exec` : rustc/cargo 1.100.1 `stable-x86_64-pc-windows-msvc` (`%USERPROFILE%\.cargo\bin`, PATH utilisateur), MSVC Build Tools 14.44, rc.exe, oscdimg.exe, Dism.exe.
- pc-wsl `p21-ubuntu` : rustc 1.100.1 (déjà installé, ne pas réinstaller).
- VM9501 : pas de Rust (build via pc-principal ou pc-wsl).

## Lancer une mission (jobs simples ; pas de mission tant que le fencing est défaillant)
1. `memory_recall` du projet `rustified-windows` (id e41fd41c-4cf0-4639-93be-d8faa52995b9).
2. `engine_advise` (`from:"claude"`), annoncer le plan.
3. Écrire le brief dans `main`, puis le handoff :
   `echo "<décisions>" | scripts/ctx-pack.sh <id> <commits|-> <fichiers...>` ; `git add handoff && git commit` ; `scripts/ctx-verify.sh <id>`.
4. Un workspace par écrivain : `scripts/new-agent-workspace.sh a` (crée projet enregistré `rustified-windows-a`, branche `agent/a`). Après un nouveau commit sur main : `git -C ~/projects/rustified-windows-a merge --ff-only main`.
5. `engine_submit` : **un job par écrivain**, `projectId` = celui de son workspace (chaque job en parallèle ; deux écrivains sur le même projet sont sérialisés). Chaque prompt commence par :
   `Lis handoff/<id>.md puis exécute scripts/ctx-verify.sh <id>. Si le résultat n'est pas "CONTEXT OK", STOP et rapporte. Travaille uniquement dans ce dossier. Ne commite pas, n'utilise ni git push ni GitHub. Termine par des lignes DECISION:/RESULT: et la liste des fichiers modifiés.`
6. Revue : un job `write:false` sur le projet principal ou un workspace dédié, avec le même préambule de handoff (le relecteur lit les fichiers d'autres workspaces par chemin absolu indiqué dans le brief).
7. `engine_wait` (60–120 s, `since`=signature) ; `engine_evidence` pour les rapports.
8. Coordinateur : relit le diff de chaque workspace, `git -C <ws> add -A && git -C <ws> commit` (auteur coordinateur), puis merge `--no-ff` dans `main` du projet principal. Rollback : `git revert -m 1 <merge>`.
9. Build Windows : `git archive --format=zip -o /tmp/<n>.zip main` ; `scripts/rw-win-run.sh scripts/win-build.ps1 /tmp/<n>.zip` n'exécute pas avec arguments : utiliser `ssh pc-principal 'powershell -NoProfile -File C:\P21Workspace\<script> -Name <n>'` après copie (voir scripts/rw-win-run.sh). Linux : `ssh pc-principal 'wsl.exe -d p21-ubuntu --cd ~ -- bash -lc "export PATH=$HOME/.cargo/bin:$PATH; …"' </dev/null`.
10. Ne pas publier : pas de push tant que le dépôt n'est pas enregistré (docs/BROKER_REGISTRATION.md).

## Première mission suggérée (M1, bootstrap, sans secret)
A : workspace Cargo `rw-core` + `rw-cli` (std seulement) et tests. B : `Test-QualifEnv.ps1` (déjà qualifié, branche `qualif/agent-b-pwsh` du dépôt de qualification) adapté au dépôt. C : revue croisée après vérification de handoff. Le code existant de `rustified-windows` (HEAD a99a15f) n'est **pas** lisible depuis VM9501 : le broker n'a ni clone ni pull ; il faut un `git bundle` livré par Quentin dans `C:\P21Workspace\import`, importé ensuite par le coordinateur.
