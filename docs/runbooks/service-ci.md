# Service verification and release controls

Each of the five service repositories contains two workflows. The platform repository holds the historical deployment evidence. The original Azure resources were retired.

| Event | Verification | Docker Hub publishing and AKS rollout |
| --- | --- | --- |
| Pull request targeting main | Yes | No |
| Push to main | Yes | No |
| Manual Verify service run | Yes | No |
| Manual release on a different ref, without confirmation or with deployment disabled | Skipped | Skipped |
| Manual release from main with both controls enabled | Required | Only after verification succeeds |

## What CI checks

The file `.github/workflows/ci.yaml` uses read-only repository permissions. It checks out the commit without persisting Git credentials. Node.js services install dependencies with `npm ci`. Makeline uses the Go version in go.mod. Product Service uses the runner’s Rust toolchain with Cargo.lock.

Each verification job starts with [security checks](security.md) on the source, lockfiles and Dockerfile. It then runs [make check](local-checks.md), validates Compose where a configuration exists and builds and scans a Linux AMD64 image on the runner. CI can download dependencies and base images. It has no registry login, publish step, deployment secrets or cluster commands.

## Release boundary

The file `.github/workflows/deploy.yaml` accepts only a manual dispatch. It requires the main branch, a checked `confirm_deploy` input and a repository variable named `ENABLE_AKS_DEPLOY` set to `true`. Keep this variable unset. Verification runs as a local reusable workflow without inherited secrets. The release job checks the result before using its credentials.

The release job rebuilds the image from the selected commit and scans it before Docker Hub login. Promoting a verified image by digest is future work. The original workflow links in the platform README do not demonstrate the split workflows.

## Review before publishing the changes

- [ ] Review both workflow files in each service along with its Makefile, lockfiles and tests. Include the Order Service test script and package.json together.
- [ ] Confirm deployment is disabled and check for other automation on the remote branch. Avoid pushing an incomplete change to main.
- [ ] On a future authorized pull request, check that Verify service runs and that no publish or rollout job starts.
- [ ] After an authorized merge, record the verification run URL and confirm the deployment workflow did not start. Keep the original AKS evidence separate.

If a check fails, reproduce it locally with the service Makefile. Fix the failing check before merging. Avoid restoring the old push trigger during rollback.
