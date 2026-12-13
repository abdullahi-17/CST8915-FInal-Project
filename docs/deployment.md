# Deploying RetailOps

Run commands from the submission repository root. Use an Azure subscription with sufficient quota and access to create resources, role assignments and managed identities. Install Azure CLI, Terraform 1.9 or later, kubectl, Python 3 and GitHub CLI. Use test data only. Provisioning Azure resources can incur charges.

## 1. Infrastructure

For a fresh environment, choose a unique suffix in infrastructure/main.tf in place of ao17. Match the Service Bus, Cosmos DB and Event Hubs hosts in the ConfigMap to the Terraform outputs. A different subscription may need a different VM size or region. Keep the existing state and variables when working with the original deployment. The default for enable_aks is false.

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

Use the two client IDs in Deployment Files/service-account.yaml. Keep service account names and the retailops namespace aligned with the Terraform federated subjects. Keep state, plan files, tokens and kubeconfig out of Git.

## 2. Kubernetes

Create the namespace before applying namespaced resources. Use a Docker Hub account with read access to the images. The helper prompts for a read-only token and creates the registry Secret in the selected AKS cluster. Skip it if dockerhub-secret already exists.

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

The storefront uses the external IP of store-front on port 80. For Store Admin run the following command and open http://localhost:9081 while it stays running.

```bash
kubectl port-forward -n retailops svc/store-admin 9081:80
```

## 3. CI/CD

The five source repositories contain .github/workflows/deploy.yaml. Each uses DOCKER_USERNAME, DOCKER_PASSWORD (a read/write publishing token) and KUBE_CONFIG (base64 of the individual deployment account's kubeconfig). Configure the first two as Actions secrets for each repo. For this installation run python3 scripts/refresh-deploy-credentials.py from the repository root after authenticating GitHub CLI. The script uses the current cluster's API address and CA only, requests separate temporary tokens, and sends credentials to the matching repositories. It replaces KUBE_CONFIG. Renew before a demo if the tokens have expired.

Merge changes to the service's main branch or trigger the workflow manually from main. The job builds for linux/amd64, pushes a commit tag, patches the matching Deployment and waits for rollout. A successful rollout proves readiness. Sales delivery requires a separate check. When changing accounts, update the Docker namespace and GitHub owner in the helpers and manifests too.

## 4. Analytics and cleanup

Terraform creates the Stream Analytics job, input and output. In Azure Portal, open asa-retailops, confirm orders-input and sales-output, and start the job with the current time before creating new demo orders. Follow [the reconciliation guide](analytics.md). Stop the streaming job after collecting the evidence. Other Azure resources can still incur charges. Keep the deployment available until the demo and any required review are finished. Review the Terraform destroy plan before removing the dedicated environment. Back up needed records first.
