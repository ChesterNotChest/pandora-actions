# Anvil Schema

This directory contains the runtime schema component of the
`ChesterNotChest/anvil` fork: `schema.yaml` and six artifact templates. The
repository-root `LICENSE` covers these files. This is a derived fork, not the
upstream `jikkujoyce/openspec-schemas` repository and not an official
Fission-AI OpenSpec component.

- Installation and client skill paths: [INSTALL.md](../../INSTALL.md)
- Workflow, review, test-plan, and mapping semantics: [README.md](../../README.md)
- Source, fork, and hashes: [PROVENANCE.md](../../PROVENANCE.md)
- License: [LICENSE](../../LICENSE)

The two custom skills are outside this schema directory at
`skills/anvil-workflow/` and `skills/anvil-test-plan/`. They are installed
separately by the client.

There is intentionally no `templates/verify.md` in this revision. The official
`openspec-verify-change` workflow owns implementation verification.
