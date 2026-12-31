# RetailOps Terraform state and recovery

The December release used local state in `infrastructure/`. Azure resources were retired after verification. The local checks use the locked provider schema and a mock AzureRM provider. They do not need the release state, credentials or a remote backend.

## How the configuration fits together

The root creates the resource group and connects five modules. Service Bus carries orders, Cosmos DB stores orders and sales, Event Hubs carries fulfillment events, and Stream Analytics runs [the sales query](../../analytics/query.sql). The optional AKS module supplies the issuer for two workload identities.

The [example inputs](../../infrastructure/terraform.tfvars.example) preserve the original names, Sweden Central region and single-node pool. The project name and suffix form the three service names. Changing either can replace resources. The environment tag alone does not isolate environments. Disabling AKS also removes its identities and grants, while the four data modules remain configured.

Run [the local checks](local-checks.md) before reviewing changes. The tests evaluate mock plans. They cannot establish Azure capacity, global name availability or effective permissions.

## Protect the release archive

- Treat state, backups and saved plans as secrets. The analytics connections use a Cosmos DB account key and an Event Hubs listener key. A sensitive output can still appear in state.
- Keep archives encrypted with restricted access. Share only reviewed evidence files. Avoid copying the whole working directory into a ZIP, including ignored files.
- Keep the provider lockfile in version control. Exclude real variable files, backend settings and saved plans. Run `git ls-files -- '*.tfstate*' '*.tfplan*' '*.tfvars' '*.tfvars.json' '*.tfbackend'` from the project root. Expect no output.
- If an archive leaks, restrict access, identify affected credentials and revoke or rotate any that remain valid. Record the incident without copying secrets into logs.

## Recover a damaged local archive

1. Pause all state writers. Preserve the damaged file separately and work on private copies in an encrypted directory outside the repository.
2. Compare the backup checksum with a trusted digest recorded at backup time if available. Check its lineage against a known snapshot of the same environment. Compare serial numbers only within that lineage. Stop if the environment or origin is uncertain.
3. In the isolated directory, run `terraform state list -state=retailops.tfstate.backup` against the candidate copy. Compare resource addresses with the release revision and expected AKS setting. An empty snapshot after teardown can be legitimate.
4. Keep the verified copy as a dated archive with its checksum, source revision and review notes. Preserve the original. Do not restore retired state into an active working directory or replay a saved plan.

Recovering state recovers Terraform's record of resources. It cannot recover deleted Azure resources or order data. This procedure has not been exercised against the private archive.

## Future shared environments

Before enabling shared writes, use a separate Azure Blob state key per environment with locking, version history, soft delete and access scoped to the deployment identity. Document the recovery owner and test restoring a version in isolation before migration. No remote backend is configured here.
