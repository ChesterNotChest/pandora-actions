## Why
PR #45 review identified missing save semantics, unclear pending comment state and unintended task tag spacing.
## What Changes
- Enable semantic save activation under canSubmit.
- Label recently published comments outside the current page.
- Restore task tag spacing and add regression coverage.
## Capabilities
### New Capabilities
None.
### Modified Capabilities
- `frontend--field-journal`: accessible save and pending comment state.
## Impact
Frontend only; no API or backend changes.
