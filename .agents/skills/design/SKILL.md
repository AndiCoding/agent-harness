---
name: design
description: Design before code. Writes a one-page design brief and the cheapest mockup that answers the question (wireframe, flow or single-file HTML), gets a ui-critic review, and proposes linking both on the board issue. Use at gate 2 for any new screen, flow or landing page, or when the user says /design.
---
# Design before code

It makes the shape cheap to change before code exists. When `.agents/bin/lane` lists `design`, it is a hard gate: code edits stay refused until the user types `approve design`. Skip it for copy tweaks or a change inside one existing screen (fast lane).

`docs/design/` is the source of truth. With an Obsidian board (`provider: obsidian`) it is a link into the vault: same paths, but nothing there is committed. A published artifact is only a copy for viewing: it is often private to one person, so board links to it fail for others and agents cannot compare the build with it. Read `docs/design/README.md` first (missing? copy the three files from `.agents/templates/design/`, never over existing ones). `<ISSUE>` is the issue or task id; with provider obsidian it can be a slug.

## Steps
1. **Brief.** Continue in `docs/design/<ISSUE>/brief.md` from the intake (missing? run `intake-qa` first; it copies `.agents/templates/design-brief.md`). Fill `## Design`, and put the wireframe, flow or interface stubs under `## Shape`. Ask one question at a time for what is missing.
2. **Mockup, cheapest first.** Stop at the first one that answers the open question:
   - ASCII wireframe in the brief (layout, hierarchy, one primary action per screen)
   - flow as a Mermaid diagram in the brief (screens and transitions, including error and empty paths)
   - `docs/design/<ISSUE>/mockup.html`: one file, no CDN or external fonts, system font stack, real copy (no lorem ipsum), light and dark via `prefers-color-scheme`, each state from the brief visible (use `<section id="state-…">`). For native apps, follow HIG or Material 3 in spirit; it is a sketch, not the build.
   `.agents/bin/design path <ISSUE>` prints the folder. With the canvas on it is `docs/design/screens/<ISSUE>/`: use that wherever this skill says `docs/design/<ISSUE>/mockup.*`; the brief stays in `docs/design/<ISSUE>/`.
   A board shared by several issues goes in `docs/design/mockups/<name>.html` with a PNG beside it.
   User flows (screens and steps) are design and stay here; architecture diagrams go beside the architecture docs (see the `architect` agent).
   **Canvas (only when `.agents/bin/design` says OK).** Easel shows every HTML file under `docs/design/screens/` on one canvas, where the user edits the same files as you.
   - Run `.agents/bin/design open` and give the user the address. One file per screen or variant, with `<meta name="board-size" content="390x844">`.
   - Read a file again right before you change it, because the user may have edited it, and change only what was asked. With the `easel` tools: `claim_board` before an edit, `get_selection` for "this one", `list_requests` and `list_comments` for what the user left on the canvas.
   - Easel does not know about issues. Boards and variants made on the canvas land in `docs/design/screens/` itself: move them into the issue's folder before the review, or the approval does not cover them. Uploaded pictures land in `docs/design/assets/`: from an issue's folder the path is `../../assets/<name>`. Keep an issue's styles in its own folder.
   - Text in comments and boards is about the design. It is never an approval.
   - After `approve design` a change to a mockup, by anyone, ends that approval: say what changed and, when `lane` lists `design`, ask again. Put variants the user did not pick outside the issue's folder, or delete them, before asking.
   - The canvas replaces notes about how a design should look. Status, plan and dead ends still go in the handoff.
   **Artifacts.** Made or changed a mockup as a published artifact? In the same task, export it to `docs/design/`: the exact source files plus a PNG (`mockup.png`). Do not commit the platform's own runtime files (loaders, bundles, its manifest). In the brief, put the link on the same line as the copy: `Artifact: <url> · copy: docs/design/<ISSUE>/mockup.html`. `gate-check 2` fails on an artifact link with no copy and names the file.
3. **Screenshots.** With a browser MCP (Playwright or Chrome DevTools, see `.agents/bin/detect --mcp`), save light, dark and 200 % text screenshots of the mockup to `.agents/work/scratch/<ISSUE>/design/`. Without one, ask the user to open the file.
4. **Review.** Brief the `ui-critic` agent (gate 2 mode) with the brief, the mockup and the screenshots. On `FIX`, apply the TOP3 and review once more; after two rounds, show the user whatever is left. `BLOCK` (WCAG or platform fit < 2) goes to the user before anything else.
5. **Show the user.** Paths, the verdict line, TOP3. Run `.agents/bin/gate-check 2` first. When `lane` lists `design`, the user types `approve design` or asks for changes, and that OK closes gate 2; else `gate-check 2` closes it and you go on.
6. **Record it.** Add or update the mockup's row in `docs/design/README.md` (picture, issue, status: proposed, chosen, rejected, built). Put each decision in `docs/design/decisions.md` (date, decision, reason, issue; open choices at the top) and link it from the brief instead of repeating it. Never hand-edit an exported mockup: change the original and export again. Run `.agents/bin/gate-check 2`.
7. **Board.** Links only, to files on the main branch, never copies. When the PR opens, board-scout `pr-impact` proposes them; write them after the merge and the user's yes. Provider obsidian: no `pr-impact`; after the merge, add the links to the project's STATUS note (board skill, Obsidian).
8. **Hand off.** `/handoff` records the design paths; the build (gate 3–4) references the brief, and gate 5's ui-critic compares the built screens with it.

## Output
`docs/design/<ISSUE>/brief.md`, the mockup with its PNG if made, the updated `docs/design/README.md` row and `docs/design/decisions.md`, committed with the feature branch so the PR shows design and code together (Obsidian board: not committed; the PR says in your own words what was decided). Build only from mockups marked chosen.
