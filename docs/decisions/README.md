# Engineering decisions

## Keep checkout independent of employee availability

Order Service returns 201 after broker acceptance. An employee can fulfill the order later. A broker timeout leaves delivery uncertain. The storefront keeps its checkout key while retrying an unchanged cart. Order Service checks prices against Product Service and sends the key as the order ID. It returns the total in cents.

The original Azure release acknowledged messages before saving the order. The updated Go worker stores each order under its ID before acknowledging delivery. A retry with the same customer and items keeps the existing record, including completed status. Conflicting content goes to quarantine. Failed writes leave the message unsettled. The worker retries with a delay capped at 30 seconds. The database adapters use conditional updates to prevent two employees from completing the same order.

The API can still publish duplicate messages. Deduplication happens at storage. An HTTP 201 does not confirm that a consumer has stored the order. Before changing producers, check for older queued orders without an ID. Review and migrate those messages separately.

## Preserve local catalogue edits

The Rust service writes a temporary snapshot, syncs it and renames it before publishing changes in memory. The default file lives under the ignored .retailops directory. A local restart can reuse it. Container replacement requires a mounted persistent volume. Keep a single writer until a transactional shared store is available.

## Record sales at fulfillment

Counting an order at checkout would include unfulfilled work. Makeline sets the completion time and flags the order for event publication. The worker reuses event IDs on retries. The [saved results](../analytics.md) verify the arithmetic. A synthetic replay reconciles to the cent. Live event replay and concurrent database updates still need testing.

## Keep deployments independent

Each service has its own verification workflow. Its manual release calls that same workflow for the selected commit before the publishing job can run. This keeps service changes independent of the platform checkout. The five repositories still share similar workflow code. A future shared workflow should use a reviewed version so that changes cannot silently affect every service.

## Keep cloud permissions separate from deployment permissions

The [Terraform assignments](../../infrastructure/workload-identity.tf) let Order Service send to the queue. Makeline receives orders, writes order documents and sends fulfilled lines to Event Hubs. These are workload identities. The [Kubernetes Roles](../../Deployment%20Files/github-actions-rbac.yaml) separately govern what a release job can change.

The recorded permission check denied a cross-service patch. A patch on the permitted Deployment can still change its pod specification. The next control to test is an admission policy that limits allowed images and service accounts. Analytics connections also use keys, so [state and backups](../runbooks/terraform-state.md) require restricted handling.

## Keep dashboard history separate from the pending queue

Fetching pending orders cannot reconstruct fulfilled sales. Store Admin reads two small [report snapshots](../analytics.md#store-admin-reports) so an offline demonstration is reproducible. The application displays unavailable categories for the Azure record because the event schema omitted them. Automatic updates would require a protected endpoint, event-time category data and a way to detect incomplete sales periods.

## Make recovery observable

A checkout can fail after publishing. Stable order IDs let the storage layer recognize retries. Separate trace IDs distinguish individual attempts. Only bounded outcomes appear in metric labels. The [trace check](../../monitoring/README.md) verifies that the consumer links to the producer. The [recovery drill](../../performance/README.md) checks two identical messages and one in-memory write. Database contention and durable redelivery remain open tests.
