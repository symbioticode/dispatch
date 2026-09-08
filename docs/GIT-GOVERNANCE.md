# Git repository governance

## Source of truth and publication path

GitLabC `fst/dispatch`, branch `main`, is the source of truth. Changes produced
on `dispatch-01` are packaged under `kbm-outbound\gitlab_commit` and applied by
the FST relay. GitHub `symbioticode/dispatch` is a mirror, not an independent
publication channel.

## Credential scope observed on 2026-09-07

- The repository has only a GitHub `origin`; no GitLab remote is configured.
- A dedicated GitHub private deploy key is present on `dispatch-01`. Its prior
  successful force-with-lease push proves technical GitHub write capability.
- A real GitLab fetch succeeded using the approved PAT only in process memory,
  with interactive credential helpers disabled. No GitLab write was attempted.

The repository configuration sets a deliberately invalid push URL for `origin`.
Normal `git push origin` therefore fails locally while fetch remains available.
This is a guardrail against accidental recurrence, not cryptographic revocation:
an administrator who names the GitHub URL and private key explicitly can still
bypass it. Full physical scoping requires the GitHub deploy key to be revoked or
changed to read-only at GitHub by its owner; that external action is pending.

The dedicated SSH key cannot administer its own deploy-key settings. On
2026-09-08, the owner confirmed that this write key remains the intended Codex
channel for synchronizing the GitHub mirror after a GitLab publication. It must
not be used to publish GitHub first. The invalid default push URL remains the
accidental-push guard; an explicitly authorized mirror synchronization may name
the GitHub URL and key only after the relay confirms the canonical GitLab HEAD.

This owner decision supersedes immediate key revocation. Consequently, the
strict O1.7 criterion "only the relay has write access" is not claimed as met;
the accepted control is sequencing plus explicit authorization.

No PAT, private key, MSI, or other credential/package belongs in Git or in an
outbound commit package.
