# Deploying RetailOps

> Historical deployment procedure. The original resources were retired. For this project, use [local checks](runbooks/local-checks.md). Do not reuse saved Terraform plans or deployment credentials.

The original setup started in the platform repository. Install Azure CLI, Terraform 1.9 or later, kubectl, Python 3 and GitHub CLI. Check that your Azure subscription has enough quota and that you can create resources, role assignments and managed identities.

Use only test data. Azure may charge you for the resources you create.

## 1. Infrastructure

For a new deployment, replace ao17 in the resource_suffix setting in infrastructure/terraform.tfvars with a unique suffix for the three services. Check whether your subscription supports the selected VM size and region. If you are updating the original deployment, keep its existing Terraform state and variables.

The default for enable_aks is false. The example file sets it to true. The copy command skips an existing terraform.tfvars, so check that file before you plan the deployment.

```bash
az login
export ARM_SUBSCRIPTION_ID="$(az account show --query id -o tsv)"
cd infrastructure
test -f terraform.tfvars || cp terraform.tfvars.example terraform.tfvars
terraform init
terraform validate
terraform plan -out=deploy.tfplan
# Continue only after checking the planned resources.
terraform apply deploy.tfplan
terraform output workload_identity_client_ids
cd ..
az aks get-credentials -g rg-retailops -n aks-retailops
kubectl config current-context
```

Confirm that kubectl is using aks-retailops. Copy the two client IDs into Deployment Files/service-account.yaml. The service account names and the retailops namespace must match the federated subjects in Terraform. Update the Service Bus, Cosmos DB and Event Hubs hosts in the ConfigMap to match the Terraform outputs. Keep state, plan files, tokens and kubeconfig out of Git.

## 2. Kubernetes

Create the namespace first. If dockerhub-secret is missing, the helper prompts for a read-only Docker Hub token and creates the registry Secret in the selected cluster. Use an account that can pull all five images.

```bash
cd "Deployment Files"
kubectl apply -f namespace.yaml
kubectl apply -f configmap.yaml -f service-account.yaml
kubectl apply -f github-actions-rbac.yaml
kubectl -n retailops get secret dockerhub-secret || python3 ../scripts/create-registry-secret.py
kubectl apply -f product-service.yaml -f order-service.yaml -f makeline-service.yaml
kubectl apply -f store-front.yaml -f store-admin.yaml
kubectl get deployments,services -n retailops
```

Open the external IP of store-front on port 80. To access Store Admin, leave this command running in a terminal and open http://localhost:9081 in your browser.

```bash
kubectl port-forward -n retailops svc/store-admin 9081:80
```

## 3. CI/CD

Each service repository has a workflow at .github/workflows/deploy.yaml. In each repository, set the Actions secrets DOCKER_USERNAME and DOCKER_PASSWORD. Use a read/write Docker Hub token for DOCKER_PASSWORD so the workflow can publish images.

For this deployment, authenticate GitHub CLI and run python3 scripts/refresh-deploy-credentials.py from the repository root. The script reads only the API address and certificate authority from the current cluster configuration. It requests a temporary token for each deployment account and replaces KUBE_CONFIG in the matching repository with that account's base64-encoded kubeconfig. Check for expired tokens before the demo and renew them if needed.

The original workflow deployed on a merge to main or a manual run from main. It built an image for linux/amd64, pushed the commit tag, updated the matching Deployment and waited for rollout. The [replacement workflows](runbooks/service-ci.md) keep deployment manual. A successful rollout confirms pod readiness. Sales delivery needs its own check.

## 4. Analytics and cleanup

Terraform creates the Stream Analytics job and its input and output. In the Azure portal, open asa-retailops and check that orders-input and sales-output are present. Select the current time as the start time. Wait for the job to run before you place any demo orders, then follow [the reconciliation guide](analytics.md).

Keep the deployment available through the demo and any required review. Capture the results before stopping the streaming job. Other Azure resources can still incur charges. Before removing the dedicated environment, back up any records you need and review the Terraform destroy plan.
