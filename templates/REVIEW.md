# Review guide

The AI reviewer reads this file. Keep it short and specific to this project.

## Blockers (must fix before merge)

- Bugs: wrong results, crashes, unhandled errors, races.
- Security: secrets in code, injection, unchecked input at trust boundaries.
- Missing tests for new behavior or bug fixes.
- <project-specific rule>

## Worth mentioning (not blocking)

- Naming, readability, simpler alternatives.
- Docs or comments that no longer match the code.

## Ignore

- Formatting and anything `make lint` already enforces.
- Generated files: <paths>
