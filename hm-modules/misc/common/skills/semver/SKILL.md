---
name: semver
description: "Apply Semantic Versioning 2.0.0 (semver.org) to decide version bumps (major, minor, patch), validate version strings, compare version precedence, handle 0.y.z initial development, pre-release identifiers (-alpha.1, -rc.1), build metadata (+sha), and tag releases. Use this skill whenever versioning, cutting a release, bumping a version, checking breaking changes, or comparing/validating SemVer strings comes up."
---

# Semantic Versioning (SemVer 2.0.0)

Apply [Semantic Versioning 2.0.0](https://semver.org) accurately and consistently, deciding version bumps from **actual public API and behavioral changes** rather than mechanically parsing commit prefixes.

## Format & Grammar

```text
MAJOR.MINOR.PATCH[-PRERELEASE][+BUILD]
```

- **Core (`MAJOR.MINOR.PATCH`)**: Three non-negative integers separated by `.` with **no leading zeroes** (`0.1.0` is valid; `01.2.3` and `1.02.0` are invalid).
- **Pre-release (`-PRERELEASE`)**: Hyphen followed by dot-separated non-empty identifiers from `[0-9A-Za-z-]`. **Numeric identifiers MUST NOT have leading zeroes** (`1.2.3-01` is invalid; `1.2.3-01a` is valid because it is alphanumeric).
- **Build metadata (`+BUILD`)**: Plus followed by dot-separated non-empty identifiers from `[0-9A-Za-z-]`. Leading zeroes are allowed here (`1.0.0+001` is valid).

## Bump Decision Rules (API-Driven)

Determine the bump by inspecting the **actual diff against the public API contract** since the last release—exported symbols, CLI flags/exit codes, config schemas, Nix module options, wire protocols, and documented behavior—not by looking for `feat:` / `fix:` commit prefixes.

### Stable (`>= 1.0.0`)
- **`MAJOR` (`X.0.0`)**: Incompatible / breaking changes to the public API. Resets `MINOR` and `PATCH` to `0`.
- **`MINOR` (`x.Y.0`)**: Backward-compatible new functionality **or** marking existing public API as deprecated (while keeping it functional). Resets `PATCH` to `0`.
- **`PATCH` (`x.y.Z`)**: Backward-compatible bug fixes, or internal refactors/performance improvements that do not alter the public API.

### Initial Development (`0.y.z`)
- The public API is not yet stable and anything may change at any time.
- **Practical convention**: Bump `0.Y.0` (minor) for breaking changes and `0.y.Z` (patch) for backward-compatible features and fixes.
- **Graduating to `1.0.0`**: Recommend `1.0.0` when the software is used in production, users depend on a stable public API, or backward compatibility is now a commitment—do not force `1.0.0` automatically on a `0.y.z` breaking change unless the project is ready to stabilize.

## Pre-Release & Build Metadata Semantics

- A pre-release version has **lower** precedence than its associated normal version: `1.0.0-alpha < 1.0.0-rc.1 < 1.0.0`.
- **Build metadata MUST be ignored** when determining version precedence: `1.0.0+build.1` and `1.0.0+build.2` have **equal** precedence.

## Precedence Comparison Rules

1. Compare `MAJOR`, `MINOR`, and `PATCH` numerically (`1.0.0 < 2.0.0 < 2.1.0 < 2.1.1`).
2. If core versions are equal and one has a pre-release, the **normal version wins** (`1.0.0-rc.1 < 1.0.0`).
3. If both have pre-release tags, compare dot-separated identifiers left-to-right until a difference is found:
   - **Both numeric**: compare as integers (`1.0.0-beta.2 < 1.0.0-beta.11`).
   - **Both non-numeric**: compare lexically in ASCII sort order (`1.0.0-alpha < 1.0.0-beta`).
   - **Numeric vs. non-numeric**: numeric **always** has lower precedence (`1.0.0-alpha.1 < 1.0.0-alpha.beta`).
   - **Prefix match**: the shorter identifier list has lower precedence (`1.0.0-alpha < 1.0.0-alpha.1`).
4. Ignore any `+BUILD` suffix.

## Release & Tagging Workflow

1. **Find current version & tag convention**: Check `git tag --sort=-v:refname | head -n 10` and version manifests (`package.json`, `Cargo.toml`, `pyproject.toml`, `flake.nix`, etc.). Match the repo's tag prefix (e.g., git tag `v1.5.0` for SemVer `1.5.0`).
2. **Inspect changes since last release**: Run `git log <last-tag>..HEAD` and `git diff <last-tag>..HEAD`.
3. **Classify impact**: Map concrete public API/behavior changes to `MAJOR`, `MINOR`, or `PATCH` (or `0.y.z` rules).
4. **Report recommendation**: State `current -> next`, bump level, and a concise rationale calling out any breaking changes or deprecations.
5. **Immutability**: Never modify or re-tag an already-released version—always publish a new version.

## Examples

- **Precedence order (lowest to highest)**:
  `1.0.0-alpha < 1.0.0-alpha.1 < 1.0.0-alpha.beta < 1.0.0-beta < 1.0.0-beta.2 < 1.0.0-beta.11 < 1.0.0-rc.1 < 1.0.0`
  (`1.0.0+build.1 == 1.0.0+build.2`, both equal in precedence to `1.0.0`)
- **Deprecation on `v1.4.2`**: Adding `--json` and deprecating `--legacy-out` (still working) -> **`1.5.0` (`MINOR`)**, not `2.0.0`.
- **Breaking change on `0.8.3`**: Removing exported `parseLegacy()` -> **`0.9.0`** (with a note on `0.y.z` instability and when to cut `1.0.0`).
- **Invalid SemVer strings**: `01.2.3` (leading zero in `MAJOR`), `1.2.3-01` (leading zero in numeric pre-release identifier), `1.2` (missing `PATCH`).
