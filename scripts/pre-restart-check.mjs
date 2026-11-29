#!/usr/bin/env node
// Read-only. Exit 0 = no active work in ANY session (all clients share the one workspace.db). Used before restarting agent-workspace.service.
import { createRequire } from 'node:module';
const require = createRequire('/home/codex-qualif/projects/agent-workspace/package.json');
const Database = require('better-sqlite3');
const db = new Database(process.env.AW_DB_PATH || '/home/codex-qualif/projects/agent-workspace/data/workspace.db', { readonly: true, timeout: 15000 });
const q = (sql) => db.prepare(sql).all();
const tasks = q("SELECT t.key,t.status,j.title FROM engine_tasks t JOIN engine_jobs j ON j.id=t.job_id WHERE t.status IN ('ready','dispatching','dispatched','running','uncertain','pending') AND j.status NOT IN ('completed','cancelled','failed')");
const missions = q("SELECT id,status FROM engine_missions WHERE status IN ('active','waiting','draft')");
const uncertain = q('SELECT task_id FROM engine_uncertain_launches WHERE resolved_at IS NULL');
const runs = q("SELECT id,status FROM runs WHERE status IN ('queued','running','starting')").length;
const report = { activeTasks: tasks, liveMissions: missions, uncertainLaunches: uncertain.length, activeRuns: runs };
console.log(JSON.stringify(report, null, 1));
const blocked = tasks.length + missions.length + uncertain.length + runs;
console.log(blocked ? `NOT SAFE: ${blocked} active item(s)` : 'SAFE: no active work (blocked/cancelled/completed items ignored)');
process.exit(blocked ? 1 : 0);
