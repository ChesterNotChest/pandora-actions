## Context
Review baseline: 35e6a80d, including dev 27427eea.
## Goals / Non-Goals
Fix all three review findings while preserving approved layout and business restrictions.
## Decisions
- Outer Semantics owns the tap action, gated by canSubmit; child semantics remain excluded.
- Show pending published comment separately with 已发表 until its id appears in a server page, then remove pending display and retain server order.
- Keep runSpacing only for journal tags.
## Risks / Trade-offs
Semantics tests do not constitute physical TalkBack or VoiceOver acceptance. Pagination strategy remains unchanged.
