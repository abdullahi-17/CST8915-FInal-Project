# Local verification

Run these commands from the repository named in each step. The checks do not deploy anything. Use a local shell without cloud credentials or production environment settings.

## Platform

1. Run `make evidence` with Python 3. It checks local documentation links, matches five pinned image tags to their recorded run references and compares the two saved sales rows with order 39425.
2. For Terraform checks, use Terraform 1.9 or later. If the provider is missing, run `terraform -chdir=infrastructure init -backend=false -lockfile=readonly` to install the locked provider. This may require a network connection.
3. Install Helm and Ruby for [the chart checks](helm.md). Run `make helm-check` to lint and compare both profiles without connecting to a cluster.
4. Run `make check`. It checks the saved deployment roles and platform workflow, evidence, recursive formatting and configuration, then runs [five mock plan tests](../../infrastructure/tests/platform.tftest.hcl) with the example inputs. The tests cover the release topology, AKS disabled, missing VM size, fractional node count and invalid suffix. They never apply changes or query Azure.

Run [the separate security scans](security.md) from a clean checkout. The [platform workflow](../../.github/workflows/platform.yml) runs the same checks on pull requests to main, pushes to main and manual runs. It uses Terraform 1.17.3 without Azure credentials. See [state and recovery](terraform-state.md) for handling private files.

Run `make monitoring-check` with promtool installed for [dashboard and alert tests](../../monitoring/README.md). Run `make trace-check` with both service checkouts to check the simulated message handoff.

## Services

Each service is a separate repository. Use its README for local ports and prerequisites. In each Node.js or Vue checkout run `npm ci` before the first check. Use the local examples only with disposable development services.

| Directory | What `make check` runs |
| --- | --- |
| bestbuy-store-front | Vue lint and production build |
| bestbuy-store-admin | Vue lint and production build |
| bestbuy-order-service | Node syntax checks and Fastify tests with simulated broker success and failure |
| bestbuy-product-service | Rust tests and build with the committed lockfile |
| bestbuy-makeline-service | Go tests and build with module changes disabled |

Where a Compose file exists, run `make compose-check` with Docker Compose installed. This validates the configuration without starting services. Some Compose files still reference older lab images.

For a manual local walkthrough, start one RabbitMQ broker and MongoDB using the Makeline instructions. In separate terminals, configure the local variables and run `make run` in each backend, then each frontend. Share the same local broker and queue between Order Service and Makeline. Open the storefront on port 8080 and Store Admin on 8081. Place a test order, compare the quantities and subtotal, then fulfill it and check the saved status. Local MongoDB does not exercise Azure analytics.

## Performance and recovery

Run `python3 performance/run.py --show` to inspect the saved baseline. With Order Service and Makeline available, `make performance-check` runs the [loopback checkout and replay drill](../../performance/README.md). It creates its own HTTP catalogue and AMQP receiver.

## Before sharing changes

Review `git status --short` and `git diff --check` in each checkout. Keep real environment files, Terraform state and plans private. Include both [workflow files](service-ci.md) and their Makefile and test dependencies together. Until those changes reach each default branch, its old push-to-deploy workflow may still be active.

## Reliability checks

The Order Service suite simulates broker confirmation and failure, invalid prices, invalid quantities and reuse of the checkout key. Makeline tests simulate failed writes, failed acknowledgements, replay of a completed order, conflicting content and invalid messages. Product Service tests reload a saved snapshot and check that failed writes leave the catalogue unchanged.

For integration testing, use disposable local data and a separate CATALOGUE_PATH. Keep Azure settings unset.

- [ ] Verify that a product edit survives a process restart with the same snapshot path.
- [ ] Submit the same checkout twice with the same 30-digit Idempotency-Key. Confirm one saved order in MongoDB before opening the dashboard.
- [ ] Interrupt MongoDB during delivery. Restore it and verify the original order appears once.
- [ ] Verify the RabbitMQ orders.dead destination accepts an invalid message before the source message clears.
- [ ] Submit two simultaneous completion requests for one pending order. Expect one acceptance and one conflict.
- [ ] Verify the Nginx storefront reads the catalogue and denies management writes.

These checks need running local services. Simulated callback tests do not establish broker behaviour or database concurrency.
