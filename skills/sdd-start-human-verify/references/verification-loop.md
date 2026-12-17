# AI-Driven Verification Loop — Core Logic

Process each pending (`#### - [ ]`) item in order.

## Display item overview

Display: `[N.M] [验收项名称] — 共 X 个步骤（自动: Y, 人工: Z）`

## Execute sub-steps sequentially

Parse the `**操作步骤:**` section. Each numbered step starts with `[A]` or `[H]`.

### `[A]` steps — automated execution

1. Extract the command from backticks in the step
2. Execute via Bash
3. Compare actual output: `→ 期望包含:` checks substring match, `→ 期望精确:` checks exact match
4. **Match** → display `✓ [步骤描述]`
5. **Mismatch** → analyze the cause, attempt to fix (up to **3 rounds**)
   - If fixed → display `✓ [步骤描述]（重试后通过）`
   - Still failing after 3 rounds → **stop entire verification**: mark current item `#### - [!]`, update file, display failure summary for all items processed so far, and exit

### `[H]` steps — invoke human with micro-instruction

1. Display the precise micro-instruction text from the step (everything before `→`)
2. Use `AskUserQuestion` with exactly 2 options: **「是」** / **「否」**
3. **「是」** → display `✓ [步骤描述]`
4. **「否」** → enter **fix-and-reverify loop** (up to **3 rounds**):
   a. Ask the user in plain text (do NOT use AskUserQuestion): "请描述观察到的异常情况："
   b. AI analyzes the issue and fixes the code
   c. After fix, display: "已修复，请重新刷新页面/重新操作后再次检查。"
   d. Re-display the micro-instruction and re-ask via `AskUserQuestion`: **「是」** / **「否」**
   e. **「是」** → display `✓ [步骤描述]（修复后通过）`, break
   f. **「否」** → go back to (a), decrement remaining rounds
   g. After 3 failed rounds → **stop entire verification**: mark current item `#### - [!]`, update file, display failure summary for all items processed so far, and exit

## Determine item result

After all sub-steps:

- **All passed** (including fix-and-reverify passes) → mark `#### - [x]`, immediately update file, display `✓ [N.M] [名称]`
- **Any failed** → mark `#### - [!]`, immediately update file, display `✗ [N.M] [名称]` with list of failed steps

## Special handling: pure automated items (all [A])

Execute all automatically with no human interaction. Mark result and display accordingly.

## Display progress

After each item, display: `[N/Total] 已处理 — 通过: X, 不通过: Y`

## Continue to next pending item

Repeat for the next `#### - [ ]` item until all are processed.
