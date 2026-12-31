# RetailOps security checks

The [dependency scan comparison](../evidence/security.md) records the remaining frontend release blockers.

The platform and service checks run on a checkout without Azure credentials. Keep `ENABLE_AKS_DEPLOY` unset. The recorded December release predates these controls.

| Check | What stops verification |
| --- | --- |
| Source secrets | Trivy matches a secret in the checkout. The log shows the file, line and rule ID. |
| Service dependencies | A high or critical finding in the supported lockfiles, including npm development packages |
| Dockerfile | A high or critical configuration finding |
| Platform configuration | A high or critical finding in Terraform or either rendered Helm profile |
| Local Docker image | A secret in the image files or configuration, or a high or critical package finding |
| Workflow and RBAC | The platform workflow or saved Kubernetes permissions fail the repository checks |

The scans also fail on tool errors. The jobs use a checksum-verified Trivy 0.77.0 download on Linux AMD64. Repository actions reference full commit IDs. Dependabot checks action updates weekly. Review scanner releases separately and update the version and SHA-256 together in each scan script.

## Reproduce the checks

Use a clean checkout with Helm, Ruby and Trivy 0.77.0 on PATH. Keep private state, real variables and credentials outside the scan directory. Trivy may download the public vulnerability database. The source scan checks files in the current checkout. It does not examine earlier commits.

From the platform root run the following commands.

```sh
make policy-check
bash .github/scripts/scan.sh platform
```

If all five service checkouts are available, add their paths to the workflow check. With the original directory layout use `ruby tests/workflow_check.rb ../CST8915-Final/bestbuy-*`. This checks the verification and release steps in each repository, including the order of image scanning, registry login and push.

From each service root run the following commands. The image check requires Docker. Use a clean checkout so the commit label describes the build.

```sh
bash .github/scripts/scan.sh source
IMAGE="retailops-ci:$(git rev-parse HEAD)"
docker build --platform linux/amd64 --build-arg APP_VERSION="$(git rev-parse HEAD)" -t "$IMAGE" .
bash .github/scripts/scan.sh image "$IMAGE"
```

CI checks the image built on the runner. A manual release builds again and scans that local tag before Docker Hub login. The release job never publishes after a failed scan. No scan job needs Kubernetes credentials. Review the [release controls](service-ci.md) before changing the workflows.

## Review findings

1. For a real credential, stop sharing the output and follow the [private reporting procedure](../../SECURITY.md). Rotate or revoke it and remove the source of exposure.
2. For a package finding, record the advisory, affected package, installed version and dependency path. Update the lockfile, run the service tests and rescan. Check build tools as well as application packages.
3. For a container finding, check both the Dockerfile and final image. A clean Dockerfile scan cannot establish what packages a base image contains.
4. For a permissions change, inspect the subject, namespace, resource name and verbs. The saved Roles allow patching a named Deployment, which covers more than changing the image. The static checks cannot determine effective access from other bindings in a cluster.

## Scope of the deployment evidence

The original YAML in `Deployment Files/` remains a historical record. A separate scan flagged the original pods' writable root filesystems and missing security contexts. The Helm chart adds read-only filesystems and explicit pod and container security contexts. CI checks the two rendered profiles. The archived manifests should stay out of new rollouts.

After a future authorized CI run, save the commit, scanner version, database date and result summary. Keep reports free of secret values and customer data. Record any container startup, live authorization and image scan results separately from local source checks.
