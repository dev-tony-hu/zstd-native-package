# Publish Workflow

This document is the canonical release playbook for publishing:
- `SystemIOCompression.Zstandard`
- `SystemIOCompression.Zstandard.Backporting`

Workflow file:
- `.github/workflows/PublishSystemIOCompressionPackages.yml`

## When to run

Run this workflow when:
- code changes are release-ready,
- package version has been updated,
- CI/tests are green.

Trigger mode:
- `workflow_dispatch` only.

## Version management

Package version is centralized in:
- `Directory.Build.props` -> `ZstandardPackageVersion`

Before publishing:
1. Update `ZstandardPackageVersion`.
2. Commit and push.
3. Ensure changelog/release notes are ready.

## Required secrets and permissions

Required secret:
- `NUGET_DEPLOY_KEY` (NuGet API key)

Workflow permissions:
- `contents: write` (create/push tag, create release)
- `packages: write` (push GitHub Packages)

## End-to-end flow

1. `precheck-version`
- Resolves package versions from csproj (evaluated by MSBuild).
- Verifies `SystemIOCompression.Zstandard` and `Backporting` versions are aligned.
- Checks if tag `v<PackageVersion>` already exists on origin.

2. Skip guard
- If tag exists: publishing/release jobs are skipped.
- If tag does not exist: continue.

3. `publish-github-packages`
- Restore/build/test/pack.
- Push nupkg to GitHub Packages.

4. `compatibility-validation`
- Restores `tests/PackageCompatibility.Validation`.
- Package sources are explicitly ordered:
  - GitHub Packages (primary)
  - NuGet.org (fallback for legacy dependencies)
- Runs on runtime matrix:
  - `linux-x64`
  - `osx-arm64`
  - `win-x64`

5. `publish-nuget`
- Downloads packaged artifacts.
- Pushes to NuGet.org (`--skip-duplicate` with duplicate-safe handling).

6. `create-tag-and-release`
- Runs only after NuGet publish success.
- Creates and pushes tag `v<PackageVersion>`.
- Creates GitHub Release and uploads package artifacts.

## Operational notes

- Tag creation happens after package publish success by design.
- If a version was already published/tagged, re-running workflow will no-op by precheck.
- Compatibility tests are part of release gate; failures block NuGet publish.

## Quick checklist

1. Update `ZstandardPackageVersion`.
2. Update `CHANGELOG.md`.
3. Merge to release-ready commit.
4. Run `Publish System.IO.Compression.Zstandard Packages` via `workflow_dispatch`.
5. Confirm:
   - GitHub Packages publish succeeded
   - compatibility validation passed
   - NuGet publish succeeded
   - tag and GitHub Release were created
