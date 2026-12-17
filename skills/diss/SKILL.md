---
name: diss
description: "Record a lesson from a mistake and save it to CLAUDE.md"
disable-model-invocation: true
argument-hint: [what went wrong]
---

The user is pointing out a problem with what you just did. Here is their feedback: $ARGUMENTS

Step 1: Briefly acknowledge the issue.
Step 2: Extract the lesson. What should you do differently next time? Turn it into a clear, actionable rule in one or two sentences.
Step 3: Read the CLAUDE.md file in the project root. Understand its structure and existing content. Then decide where this lesson fits best. If there is a relevant section, add the lesson there naturally as part of the existing content. If no section fits, create a short new section with an appropriate name. Do not create a generic Lessons Learned section. Do not use date prefixes. Do not make it look like a log. Write it as if it was always part of the documentation.
Step 4: Tell the user you got it and briefly show what you added