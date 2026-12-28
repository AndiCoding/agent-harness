# Design

This folder is the source of truth for mockups, briefs and design decisions. A published artifact (for example on claude.ai) is only a copy for viewing.

## Reading rules
- Check the status first. Build only from mockups marked **chosen**.
- Open the PNG before the source file, which is much longer.
- If `decisions.md` and a mockup disagree, `decisions.md` wins.
- Never hand-edit an exported mockup. Change the original and export it again.

## Layout
- `decisions.md`: design decisions, open choices first.
- `<ISSUE>/`: brief and mockup for one issue.
- `screens/<ISSUE>/`: mockups when the design canvas is on (`.agents/bin/design`); the brief stays in `<ISSUE>/`. `board.json`, `comments.json` and `tokens.json` belong to the canvas.
- `mockups/`: boards shared by several issues, each with a PNG.
- Architecture diagrams are not here: they live beside the architecture docs (`docs/architecture/` by default). User flows are design and stay here.

## Mockups
| Picture | Issue | Status | Source |
|---|---|---|---|
<!-- | ![](ABC-1/mockup.png) | ABC-1 | proposed / chosen / rejected / built | ABC-1/mockup.html | -->
