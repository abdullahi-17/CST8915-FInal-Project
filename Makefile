.PHONY: check evidence terraform-check helm-check policy-check

check: evidence terraform-check helm-check policy-check

evidence:
	python3 -m unittest discover -s tests -v

terraform-check:
	terraform -chdir=infrastructure fmt -check -recursive
	terraform -chdir=infrastructure validate
	terraform -chdir=infrastructure test -filter=tests/platform.tftest.hcl -var-file=terraform.tfvars.example

helm-check:
	helm lint helm/retailops --strict
	helm lint helm/retailops --strict -n retailops -f helm/azure-release.yaml
	ruby tests/helm_check.rb

policy-check:
	ruby tests/rbac_check.rb
	ruby tests/workflow_check.rb

.PHONY: monitoring-check trace-check
monitoring-check:
	cd monitoring && promtool check config prometheus.yml
	cd monitoring && promtool test rules alerts.test.yml
	python3 monitoring/check-dashboard.py

trace-check:
	python3 monitoring/trace-check.py

ADMIN_REPORTS ?= ../CST8915-Final/bestbuy-store-admin/public/reports
.PHONY: reports-check
reports-check:
	python3 analytics/reports.py --check "$(ADMIN_REPORTS)"

.PHONY: performance-check
performance-check:
	python3 performance/run.py
