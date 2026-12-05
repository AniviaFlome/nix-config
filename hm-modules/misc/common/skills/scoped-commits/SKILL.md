---
name: scoped-commits
description: "Write, amend, review, or split Git commit messages in the Scoped Commits format (scope: description, per scopedcommits.com) that leads with the affected subsystem, module, or package. Use this skill whenever the user asks to commit changes, draft a commit message, rewrite or review commit history, or split a diff into atomic commits — even if they don't explicitly mention 'scoped commits'."
---

# Scoped Commits

Write clear, scannable Git commit messages using the **Scoped Commits** convention ([scopedcommits.com](https://scopedcommits.com)): lead with the affected subsystem, area, or module so contributors, debuggers, and incident responders can immediately tell *what* changed when scanning `git log`.

## Format

```text
<scope>: <description>

[optional body]

[optional trailer(s)]
```

- **`<scope>`**: The subsystem, module, package, or area touched by the commit.
- **`<description>`**: A short, imperative summary of the change (~50–72 chars, no trailing period).
- **`[optional body]`**: Context explaining *why* the change was made (root cause, trade-offs, constraints), wrapped at ~72 chars. Skip restating the diff.
- **`[optional trailer(s)]`**: Structured metadata (`Closes #42`, `Jira-Ticket: PROJ-123`, `Co-authored-by: ...`, `Signed-off-by: ...`).

## Why Scope First (and NOT Conventional Commits)

When reading a commit log—whether catching up on a codebase, bisecting a bug, or triaging a production outage—the most important signal is **which area of the codebase was touched**.

Do **not** prefix commits with Conventional Commit types (`feat:`, `fix:`, `chore:`, `refactor:`, `docs:`, `ci:`, `style:`, `test:`, or `fix(auth):`) **unless** the target repository's own recent `git log` or contributing guide explicitly mandates Conventional Commits.

## Workflow

1. **Inspect the working tree**: Run `git status` and `git diff` (both staged and unstaged) to see every modified file and hunk.
2. **Match repository conventions**: Run `git log -n 20 --oneline` to adopt the repo's existing scope vocabulary and style (e.g., `hm-modules/git: ...`, `pkgs/ripgrep: 14.1.0 -> 14.1.1`, `net/http/cookiejar: ...`, `i2c: virtio: ...`).
3. **Check atomicity**: If the diff touches unrelated subsystems, split the changes (or propose splitting them) into separate atomic commits—one per scope—rather than lumping them under a vague message.
4. **Draft and validate**:
   - Lead with the most specific meaningful `<scope>`.
   - Use imperative present tense in `<description>` ("add", "fix", "remove", "reject"—not "added" or "fixes").
   - Keep the subject line concise (<=72 chars) with no trailing period.
   - Add a body whenever the *why* isn't obvious from the subject alone.

## Scope Selection Guidelines

- **Single subsystem or module**: `auth: reject expired refresh tokens`
- **Nested subsystem**: Use `/` or `: ` to match the repo's convention:
  - `hm-modules/antigravity: add scoped-commits skill`
  - `net/http/cookiejar: add godoc links`
  - `i2c: virtio: mark device ready before registering adapter`
- **Multiple closely related scopes**:
  - Prefer a broader encompassing scope when one fits (`hm-modules: ...`).
  - Or list scopes separated by a comma (`auth, api: propagate request ID`).
  - For repo-wide sweeps (formatting, mechanical renames), use `treewide:`, `all:`, or `global:`.
- **Special commits (reverts, merges)**: Use standard Git format or include the original scope naturally—don't force an artificial scope.
- **Ticket / issue references**: Either place the ticket in parentheses after the scope or put it in a trailer:
  - `auth (PROJ-123): reject expired refresh tokens`
  - Or in the trailer: `Jira-Ticket: PROJ-123` / `Closes #123`

## Changelogs

Commit logs are for **contributors**; changelogs are for **end users**. Do not dump raw git logs verbatim into a changelog or distort commit messages just to feed a changelog generator.

## Examples

**Good:**
```text
internal/auth: guard against nil claims on expired refresh tokens

Token parsing returned nil claims when the refresh token had already
expired, causing a panic on the subsequent subject lookup. Return
ErrTokenExpired explicitly so callers can prompt re-authentication.
```

```text
ripgrep (INFRA-402): 14.1.0 -> 14.1.1
```

```text
hm-modules/git: ignore .agents directory
```

```text
auth, billing: pass correlation ID through webhook retries
```

**Avoid (Conventional Commits / vague):**
```text
fix(auth): fix nil pointer panic          # Conventional Commit prefix
chore: update git and nix configs         # Vague + unrelated scopes bundled
feat: add new feature.                    # Missing scope + trailing period
```
