#!/usr/bin/env bash
set -euo pipefail

# CI runners use a verified Linux binary. Local checks use Trivy on PATH.
if [[ ${GITHUB_ACTIONS:-} == true ]]; then
  tools=$(mktemp -d "$RUNNER_TEMP/retailops.XXXXXX")
  curl --fail --silent --show-error --location --retry 3 \
    https://github.com/aquasecurity/trivy/releases/download/v0.77.0/trivy_0.77.0_Linux-64bit.tar.gz \
    -o "$tools/trivy.tar.gz"
  echo "c9504e6ff8184b91e8e7266c84ad8538f76347f1e5488e07cb083855883cd9a6  $tools/trivy.tar.gz" | sha256sum --check
  tar -xzf "$tools/trivy.tar.gz" -C "$tools" trivy
  export PATH="$tools:$PATH"
fi

export TRIVY_DISABLE_TELEMETRY=true TRIVY_SKIP_VERSION_CHECK=true
# Keep matched values and source snippets out of logs.
secret_report='{{range .}}{{ $path := .Target }}{{range .Secrets}}{{printf "%s:%d %s\n" $path .StartLine .RuleID}}{{end}}{{end}}'
checks=(--exit-code 1 --severity HIGH,CRITICAL --skip-check-update)
case "${1:-}" in
  platform)
    trivy fs --scanners secret --exit-code 1 --format template --template "$secret_report" \
      --skip-dirs .terraform .
    trivy config "${checks[@]}" --misconfig-scanners terraform --skip-dirs .terraform infrastructure
    rendered=$(mktemp -d)
    helm template retailops helm/retailops --namespace demo > "$rendered/local.yaml"
    helm template retailops helm/retailops --namespace retailops -f helm/azure-release.yaml > "$rendered/azure.yaml"
    trivy config "${checks[@]}" --misconfig-scanners kubernetes "$rendered"
    ;;
  *) echo "Usage: bash .github/scripts/scan.sh platform" >&2; exit 2 ;;
esac
