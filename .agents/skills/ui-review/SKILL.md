---
name: ui-review
description: Rubric for grading UI (SwiftUI, Compose, web) on platform fit, WCAG 2.2 AA, information design, states, not-generic look and copy. Use at gate 2 and gate 5 for any UI change, by the ui-critic agent or a second reviewer.
---
# UI review rubric

Inputs: screenshots per screen in light, dark and the largest text size, plus the view code.
Cheap repeatable screenshots: Roborazzi or Paparazzi (Compose), swift-snapshot-testing (SwiftUI).
Deterministic checks belong in tests: XCTest `performAccessibilityAudit()`, Compose accessibility checks (ATF), Android Lint accessibility, a contrast check over color tokens.

Score each 0–3 with evidence (screenshot region or file:line):

| Dimension | Checks |
|---|---|
| Platform fit | Apple HIG / Material 3 / Fluent as fits. Native controls, standard shortcuts, expected placement |
| WCAG 2.2 AA | Contrast 4.5:1 text, 3:1 UI parts; targets ≥ 24 px; visible focus, full keyboard use; VoiceOver/TalkBack labels; Dynamic Type / font scaling; reduced motion; color never the only signal |
| Information design | One clear primary action per screen; hierarchy at a glance; density right for the user |
| States | Empty, loading, error, offline, partial data, very long names, many items |
| Not generic | No AI-default look: purple-blue gradients, glass everywhere, identical card grids, emoji as icons, one font weight, everything centered, filler copy. One deliberate visual idea per screen tied to the product |
| Copy | Specific short labels; errors say what to do next |

End with the three changes that would raise the score most.
Gate: below 2 on WCAG or platform fit fails.
