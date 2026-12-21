# Multiverse: The Last Stand — build kit

You run DeepSeek Harness (dsh). Claude supervises from chat: it cannot see or control your harness, so you carry reports back and forth.

## One-time setup
1. Install Node.js, Git and Godot 4.8 (standard build, not .NET). Put Godot on PATH as `godot`.
2. Unzip this kit into an empty folder, then run `git init && git add -A && git commit -m "kit"`. The `.dsh` folder is hidden; check it was copied.
3. Run `npx @deepseek-ai/dsh web`. It is a developer preview, so note the version you get and keep using it: `npx @deepseek-ai/dsh@<version> web`.
4. Settings → Models: paste your API key, pick `deepseek-flash`. Choose this folder as the workspace. Keep command approvals ON.
5. Never paste the API key into a file in this folder.

## The loop (every task)
1. New session (short context = cheaper). Paste one task from `prompts/TASKS.md`.
2. Agent finishes and prints a REPORT.
3. You play the game and run the "You check" line.
4. Paste to Claude: the REPORT, what you saw, a screenshot, and money spent so far.
5. Claude replies with PASS or a fix prompt. On PASS: `git commit`.

Broke? `git restore . && git clean -fd` returns to the last commit (this deletes uncommitted files).

## Read order
docs/01-scope → 02-game-design → 03-art-direction → 04-architecture → 05-budget → prompts/TASKS
