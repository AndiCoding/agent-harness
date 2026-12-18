---
name: design
description: Design before code. Writes a one-page design brief and the cheapest mockup that answers the question (wireframe, flow or single-file HTML), gets a ui-critic review, and proposes linking both on the board issue. Use at gate 2 for any new screen, flow or landing page, or when the user says /design.
---
# Design before code

Lightweight, not a hard gate: it makes the shape cheap to change before code exists. Skip it for copy tweaks or a change inside one existing screen (fast lane).

## Steps
1. **Brief.** Copy `.agents/templates/design-brief.md` to `docs/design/<ISSUE>/brief.md` and fill it (≤ 1 page). Ask the user one question at a time for what is missing (skill `intake-qa` style).
2. **Mockup, cheapest first.** Stop at the first one that answers the open question:
   - ASCII wireframe in the brief (layout, hierarchy, one primary action per screen)
   - flow as a Mermaid diagram in the brief (screens and transitions, including error and empty paths)
   - `docs/design/<ISSUE>/mockup.html`: one file, no CDN or external fonts, system font stack, real copy (no lorem ipsum), light and dark via `prefers-color-scheme`, each state from the brief visible (use `<section id="state-…">`). For native apps, follow HIG or Material 3 in spirit; it is a sketch, not the build.
   If the agent can publish a private artifact (for example a Claude artifact), it may do so as well and put the link in the brief. The files in `docs/design/` stay the source.
3. **Screenshots.** With a browser MCP (Playwright or Chrome DevTools, see `.agents/bin/detect --mcp`), save light, dark and 200 % text screenshots of the mockup to `.agents/work/scratch/<ISSUE>/design/`. Without one, ask the user to open the file.
4. **Review.** Brief the `ui-critic` agent (gate 2 mode) with the brief, the mockup and the screenshots. On `FIX`, apply the TOP3 and review once more; after two rounds, show the user whatever is left. `BLOCK` (WCAG or platform fit < 2) goes to the user before anything else.
5. **Show the user.** Paths, the verdict line, TOP3. The user accepts the shape or asks for changes. That OK closes gate 2.
6. **Board.** Ask board-scout to `propose` a comment on the issue linking the brief and mockup (paths or PR link). Write it only after the user's yes.
7. **Hand off.** `/handoff` records the design paths; the build (gate 3–4) references the brief, and gate 5's ui-critic compares the built screens with it.

## Output
`docs/design/<ISSUE>/brief.md` and, if made, `docs/design/<ISSUE>/mockup.html`, committed with the feature branch so the PR shows design and code together.
