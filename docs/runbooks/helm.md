# RetailOps Helm releases

The [chart](../../helm/retailops/Chart.yaml) packages five Deployments and five Services. The December AKS deployment used the original YAML in `Deployment Files/`. The chart adds startup probes, security settings and rollout policies after that release. Its default image tags point to the recorded builds. Those builds predate the new checkout and catalogue code.

## Verify without a cluster

From the project root, use Helm and Ruby with its standard YAML library. Local checks used Helm 4.3.3 and Ruby 2.6.10.

```sh
make helm-check
helm template retailops helm/retailops -n demo
helm template retailops helm/retailops -n retailops -f helm/azure-release.yaml
```

The local render has 11 resources. All five Services use ClusterIP. The Azure render adds two ServiceAccounts and changes Store Front to LoadBalancer. Its identifiers belong to the retired deployment. Use this profile for offline comparison only. Applying it could request a public load balancer.

[The checks](../../tests/helm_check.rb) compare ports, image tags, resource settings and identities against the saved manifests. They check that changing the storefront image leaves the four other Deployments unchanged. Rendering cannot confirm API admission, container startup or rollback.

## Runtime decisions

- Each container runs as UID 10001 with a read-only root filesystem, dropped capabilities and the runtime default seccomp profile. Temporary directories provide writable space for npm and Nginx. The Azure profile requests workload identity only for Order and Makeline. Default Kubernetes API token mounting is off.
- Startup allows about 60 seconds for the HTTP health endpoint. Readiness controls traffic and liveness checks the process. A healthy HTTP response alone cannot confirm message delivery.
- Four workloads use rolling updates with one extra pod and zero scheduled unavailability. The node needs spare capacity. A configuration checksum restarts the two queue clients when settings change.
- Product Service uses one replica and Recreate because its JSON catalogue has one writer. Expect a gap in catalogue availability during replacement. The chart references an existing claim and leaves its lifecycle to the operator. The historical image does not use the new snapshot feature.
- The fixed DNS names support one release per namespace. Keep the archived manifests and service deployment workflows out of the Helm test namespace. Changes made with kubectl outside Helm can be overwritten on the next upgrade.

## Local upgrade and rollback drill

This drill is pending. Use only a disposable local kind cluster named `retailops` with context `kind-retailops`. The commands explicitly select it. Keep the Azure profile out of this drill.

Before installing, prepare the following in a dedicated `demo` namespace.

- [ ] Make a RabbitMQ service named `rabbitmq` with AMQP 1.0 on port 5672 and queues `orders` and `orders.dead`. Create Secret `retailops-rabbitmq` with `ORDER_QUEUE_USERNAME` and `ORDER_QUEUE_PASSWORD`.
- [ ] Provide a disposable MongoDB service named `mongodb` on port 27017. The local configuration assumes an isolated database without authentication.
- [ ] Bind an existing writable PVC named `retailops-catalogue` for UID or group 10001. Verify a backup before testing replacement.
- [ ] Load compatible local builds of all five services into kind. In a private temporary directory set `BASE` to a values file overriding each `apps.<name>.image` with its 40-character commit tag and `pullSecret` to an empty string. Set `NEXT` to a second file overriding only the Store Front image with another loaded build.

```sh
helm install retailops helm/retailops --kube-context kind-retailops -n demo -f "${BASE:?}" --wait --timeout 5m
helm history retailops --kube-context kind-retailops -n demo
kubectl --context kind-retailops -n demo get pods,svc,pvc
```

Record the healthy revision in `GOOD`. Check both interfaces in separate terminals.

```sh
kubectl --context kind-retailops -n demo port-forward svc/store-front 8080:80
kubectl --context kind-retailops -n demo port-forward svc/store-admin 8081:80
```

Place and fulfill a disposable order. Confirm a saved catalogue change survives a Product Service restart. Do not continue if any workload fails to become ready. Inspect pod events and logs for missing secrets, volume permissions, image pull errors or probe failures.

```sh
helm upgrade retailops helm/retailops --kube-context kind-retailops -n demo -f "${BASE:?}" -f "${NEXT:?}" --wait --timeout 5m
kubectl --context kind-retailops -n demo rollout status deployment/store-front --timeout=180s
helm rollback retailops "${GOOD:?}" --kube-context kind-retailops -n demo --wait --timeout 5m
helm history retailops --kube-context kind-retailops -n demo
kubectl --context kind-retailops -n demo get deployments -o 'custom-columns=NAME:.metadata.name,READY:.status.readyReplicas,IMAGE:.spec.template.spec.containers[0].image'
```

Save the revision history, ready counts and image tags before cleanup. Confirm the original Store Front image is serving traffic again and the test order remains fulfilled. Reconnect port forwards after pod replacement. Rollback restores release configuration. Queue contents, database records and catalogue snapshots have their own recovery procedures.
