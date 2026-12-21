# Profile maintenance

[Profile](../README.md)

## Content and evidence

Keep the README concise. Update detailed skill, project, research, credential and CV catalogues when supporting evidence changes. Verify employment dates before including them. Update links only after checking the live public target. No private project files, identifiers, unpublished material or unapproved documents should be published.

## Assets and automation

- Hero assets are local, static, light/dark SVGs under assets/branding.
- The contribution visualisation uses github/snake.svg and github/snake-dark.svg. The native GitHub graph is the accessible fallback.
- The snake workflow runs daily and manually on main, pins action commit SHAs, validates generated files and commits only changed visualisations. GitHub's built-in token has job-scoped contents write permission; no personal token is required. Workflow success depends on GitHub Actions availability and repository branch rules.
- Profile validation runs on push and pull requests with read-only contents permission. Dependabot proposes monthly action updates; review each before merging.
- No externally hosted badges, typing images, third-party analytics, fake counters, paid services or required runtime packages.
- Native GitHub language statistics describe repository language composition, not proficiency.
- Exact legacy root duplicates are backed up outside the repository before local removal.

## Local checks

From the repository root, run scripts/validate-profile.ps1 with Windows PowerShell 5.1 or PowerShell 7. Use -Release to surface publication blockers and -CheckPublicLinks for optional online checks. Network failures are reported separately from structural validation. Use scripts/get-public-repositories.ps1 to list real public repositories without a personal token.

## Release checklist

Review the complete working tree and the installer backup. The Gen AI 101 certificate preview is explicitly approved for public access and protected by a SHA256 allowlist. Any replacement image or additional credential requires a new privacy review. The consolidated certification PDF is excluded from the current release; historic Git content may remain accessible. Review CVs privately. Confirm public contact links, education, employment, project descriptions and research approval. Preview GitHub desktop/mobile in light and dark themes. Confirm GitHub Actions runs after explicit publication approval; check the native contribution graph and configure pins manually.

The scripts never stage, commit or push local work. The scheduled workflow will create a contribution-asset commit only when executed on GitHub after publication. Review changes before release. Preserve the external installer backup for rollback. Do not rewrite history automatically.
