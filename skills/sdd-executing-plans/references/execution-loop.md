# Execution Loop

Execute Tasks **strictly in order** (Task 1, Task 2, Task 3...). No batching, no pauses between Tasks.

## Step Type Identification

Steps are identified by the section header they appear under:
- **`**执行步骤:**`** → execution steps (implement code changes)
- **`**检查步骤:**`** → check steps (run verification commands)
- **`**End-to-end verification:**`** → Acceptance Task verification (treated as check steps)

## Per-Task Procedure

For each Task:

1. **Execute all execution steps** (under `**执行步骤:**`):
   - Process each `- [ ]` step in order
   - After completing a step, **immediately** update the plan file: change `- [ ]` to `- [x]`
   - **Skip** steps already marked `- [x]` (resumed execution)

2. **Run all check steps** (under `**检查步骤:**` or `**End-to-end verification:**`) using the `Bash` tool:
   - Execute each `- [ ]` check command via `Bash`
   - After a check passes, **immediately** update the plan file: change `- [ ]` to `- [x]`
   - **Skip** checks already marked `- [x]` (resumed execution)

3. **Handle execution step failures:**
   - Analyze the failure and attempt self-fix
   - **Maximum 5 retry rounds per execution step**
   - If still failing after 5 rounds → Task is **BLOCKED**, go to Blocking section

4. **Handle check step failures:**
   - Analyze the failure output
   - Attempt to fix the issue (already-checked execution steps remain `- [x]` — do NOT uncheck them)
   - Re-run the failed check command
   - **Maximum 5 retry rounds per check item**
   - If still failing after 5 rounds → Task is **BLOCKED**, go to Blocking section

5. **Progress feedback** — after each Task completes, print:
   `✅ Task N/M 完成: [任务名]`

6. A Task is **completed** when all execution steps and check steps are `- [x]`. Proceed to next Task.

The Acceptance Task (if present) is treated identically — execute its steps and run its verifications like any other Task.

## Blocking → Immediate Stop

When blocked (5 retries exhausted on any step or verification item):

1. **Stop entire execution immediately** — do NOT skip to the next Task
2. Proceed directly to Phase 3 (Completion)

## Constraints

- **No batch-review pauses** — run all Tasks continuously without waiting for user confirmation between Tasks
- **Two-state checkboxes only**: `- [ ]` (pending) and `- [x]` (completed) — no other states
- **Do not generate acceptance checklist** — that is handled by `sdd-plan-human-verify`
