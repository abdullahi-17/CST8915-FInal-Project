# RetailOps release audit

**December 31, 2026 · Ready for an offline portfolio demonstration. Hold public release.** The [Azure records](evidence/README.md) describe the retired environment. The [walkthrough](portfolio/README.md) uses those records and local exercises. No new Azure environment is required.

## Release blockers

| Priority | Finding | Evidence needed to close it |
| --- | --- | --- |
| 1 | Two [high-severity advisories](evidence/security.md) appear in both Vue build chains. | Update or replace the affected dependency, run both builds and show passing source and image scans. Do not bypass the failing checks. |
| 2 | Staff functions lack application-level authorization. The historical storefront used HTTP. Product and Makeline allow permissive CORS. | Require staff authentication and server-side permissions for order access, fulfillment, product edits and AI routes. Restrict origins, use TLS and demonstrate denied requests and allowed staff actions. Keep customer data out of public report files. |
| 3 | The new workflows remain local. The historical runs used different release triggers. | Review all six repositories before publication. Verify disabled deployment settings, read-only PR and merge runs, container scans and a manual release that skips when disabled. Never reuse old kubeconfigs or saved Azure plans. See [release controls](runbooks/service-ci.md). |
| 4 | Live delivery and storage guarantees remain unverified. | Use a disposable broker and database to test lost acknowledgements, quarantine, conflicting IDs, concurrent completion and one persisted sale per line. Confirm older messages missing stable IDs have a migration path. |

## Remaining operational validation

- [ ] Verify all five non-root images start, the Nginx storefront blocks catalogue writes and the catalogue survives replacement on its mounted volume. Follow the [Helm drill](runbooks/helm.md) to capture upgrade and rollback revisions on a disposable local cluster.
- [ ] Test effective cluster permissions and constrain changes to pod identities and images. Static RBAC checks cover the YAML. The saved Azure screenshot covers one identity.
- [ ] Restore a synthetic state backup in isolation and rehearse data recovery separately. Keep actual state private. See [state recovery](runbooks/terraform-state.md).
- [ ] Run the [monitoring profile](../monitoring/README.md) against a local broker. Confirm propagation through real message properties, Grafana rendering and notification delivery. The current rules have no notification receiver.
- [ ] Repeat the [performance drill](../performance/README.md) with durable dependencies and longer workloads before proposing capacity or recovery targets. Include a restart under load and measure the time to drain the backlog.
- [ ] If live reporting becomes a requirement, add a protected endpoint, historical category capture and a completeness check. The [offline snapshots](analytics.md#store-admin-reports) already cover the portfolio demonstration.

## Design limits

One worker node creates a shared failure point. The catalogue snapshot supports one writer. Reassess both before scaling. The manual service workflows rebuild the release image and patch a Deployment. Digest promotion and GitOps reconciliation are future options. Neither was part of the demonstrated release.
