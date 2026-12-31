# Dependency scan comparison

The December 30, 2026 scans compared dependency files from the five recorded service commits with the updated working copies. Both scans used Trivy 0.77.0 and the same database, updated December 30 at 13:14 UTC. The counts include npm development dependencies. Each package advisory counts once per reported occurrence, so the same issue can appear in multiple repositories.

| Service | Original commit | High before | Critical before | High after | Critical after |
| --- | --- | ---: | ---: | ---: | ---: |
| Makeline | cc2f465 | 5 | 0 | 0 | 0 |
| Order | 3f70f1e | 57 | 4 | 0 | 0 |
| Product | cf08064 | 7 | 2 | 0 | 0 |
| Store Admin | d2d105b | 94 | 7 | 2 | 0 |
| Store Front | c3138c8 | 94 | 7 | 2 | 0 |
| **Total** | | **257** | **20** | **4** | **0** |

The remaining findings are CVE-2026-162103 and CVE-2026-162110 in `html-minifier-terser` 6.1.0, installed through `html-webpack-plugin` in each Vue project. The same scanner also flagged 8.0.0 in a separate test lockfile. Both frontend source checks exit with status 1. Keep publication blocked until the build dependency can be patched or replaced and both checks pass.

## Reproduce the comparison

From each service repository, scan copies of the two sets of lockfiles in separate clean directories. Use `git show COMMIT:path` to retrieve the earlier file without switching branches. Include package-lock.json for Node projects, go.mod and go.sum for Makeline, and the root and two guest Cargo.lock files for Product. Preserve the guest directory paths.

```sh
trivy fs --scanners vuln --severity HIGH,CRITICAL --include-dev-deps --offline-scan ./before
trivy fs --scanners vuln --severity HIGH,CRITICAL --include-dev-deps --offline-scan --skip-db-update ./after
```

Record the database timestamp with `trivy --version`. Later databases can produce different totals. These counts exclude image layers, Git history and lower severities.

## Other checks

- The source secret scans completed across six repositories. A synthetic token in a temporary test file returned a failing status and only the path, line and rule ID.
- The five Dockerfiles, Terraform and both rendered Helm profiles passed their high and critical configuration checks. The [security runbook](../runbooks/security.md) explains the older manifest findings.
- actionlint 1.7.12 accepted all 11 workflow files locally. The workflow tests checked the manual release gates and the order of scanning, login and publishing.
- Image scans, container startup, GitHub-hosted execution and live authorization checks remain unverified.
