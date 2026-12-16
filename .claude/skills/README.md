# Project skills

Claude Code loads every folder here as a project skill.

| Skill | Source | Commit | License |
|---|---|---|---|
| ui-ux-pro-max | https://github.com/nextlevelbuilder/ui-ux-pro-max-skill (`.claude/skills/ui-ux-pro-max`, tests removed) | 2201485 | MIT |
| stop-slop | https://github.com/hardikpandya/stop-slop | 8da1f03 | MIT |
| argent-* (6 skills) | https://github.com/software-mansion/argent (`packages/skills/skills`) | 1ff6286 | Apache-2.0 |

Superpowers is not copied here: it is a Claude Code plugin (`obra/superpowers`).

## Argent needs its MCP server

The argent-* skills only describe how to use Argent's tools. They do nothing until the
Argent MCP server runs on a Mac (iOS Simulator) or a machine with the Android emulator:

```bash
npx argent@latest init
```

Argent sends telemetry by default; turn it off with `argent telemetry disable`.

## ui-ux-pro-max needs Python 3

Its search script (`scripts/search.py`) uses the Python standard library only.
