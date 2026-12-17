# Classification Rules

## [A]/[H] — Verification Steps

Default to `[A]`. Only use `[H]` when human visual/physical interaction is required.

**Use [H] for:**
- Visual/UI inspection (layout, styling, animations)
- Browser interaction (clicking through flows, forms)
- Browser DevTools (Network, Application, Console panels)
- Subjective experience (perceived speed, smoothness)
- Cross-browser/device testing
- Accessibility (screen reader, keyboard nav)

**Use [A] for:** HTTP requests, shell commands, build/compile, JSON/output comparison, process/port checks.

**[H] format:** exact URL + observation point + `→ 是/否`

---

## [AUTO]/[AUTO_SERVICE]/[MANUAL] — Preparation Items

Used in `## 验收前准备` section.

- **[AUTO]** — one-shot command: `- [ ] [AUTO] desc: \`command\``
- **[AUTO/SERVICE]** — long-running service: `- [ ] [AUTO/SERVICE] desc: \`command\` (port: NNNN)`
- **[MANUAL]** — human-only action: `- [ ] [MANUAL] desc`

Default to [AUTO]. Only use [MANUAL] for: browser UI observation, physical devices, third-party GUI systems, subjective judgment.
