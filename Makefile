SHELL := /bin/bash
.ONESHELL:
.DEFAULT_GOAL := help

TF_DIR := infra/terraform
ENV ?= dev
KIND_CLUSTER ?= aks-gitops-local
IMAGE_TAG ?= test
ORDERS_IMAGE ?= orders-microservice:$(IMAGE_TAG)
LEGACY_IMAGE ?= legacy-monolith:$(IMAGE_TAG)

.PHONY: help tf-init tf-validate tf-fmt tf-test tf-lint tf-sec test-services build-images \
        gitops-validate ansible-lint packer-validate kind-up kind-down \
        verify-strangler verify-canary supply-chain verify-all

help: ## Show available targets
	@grep -E '^[a-zA-Z0-9_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-20s\033[0m %s\n", $$1, $$2}'

tf-init: ## Initialize Terraform environments without remote backend
	terraform -chdir=$(TF_DIR)/environments/dev init -backend=false
	terraform -chdir=$(TF_DIR)/environments/prod init -backend=false

tf-validate: tf-init ## Validate Terraform dev and prod environments
	terraform -chdir=$(TF_DIR)/environments/dev validate
	terraform -chdir=$(TF_DIR)/environments/prod validate

tf-fmt: ## Check Terraform formatting recursively
	terraform fmt -check -recursive $(TF_DIR)

tf-test: ## Run mocked Terraform tests
	terraform -chdir=$(TF_DIR) init -backend=false
	terraform -chdir=$(TF_DIR) test

tf-lint: ## Run tflint recursively across Terraform configs
	tflint --recursive --chdir=$(TF_DIR)

tf-sec: ## Run Checkov static security analysis on Terraform
	checkov -d $(TF_DIR) --quiet

test-services: ## Run Go and Python service unit tests
	(cd services/orders-microservice && go test -race ./...)
	pytest services/legacy-monolith/tests

build-images: ## Build multi-stage workload container images
	docker build -t $(ORDERS_IMAGE) services/orders-microservice
	docker build -t $(LEGACY_IMAGE) services/legacy-monolith

gitops-validate: ## Build Kustomize GitOps manifests and run Kyverno policy tests
	kubectl kustomize gitops/platform > /dev/null
	kubectl kustomize gitops/apps/orders > /dev/null
	kyverno test gitops/platform

ansible-lint: ## Lint Ansible playbooks and roles
	ansible-lint ansible/

packer-validate: ## Validate Packer golden image template
	packer validate packer/ubuntu-cis-runner.pkr.hcl

kind-up: ## Create local KinD cluster and bootstrap platform components
	./tests/integration/kind_bootstrap.sh $(KIND_CLUSTER)

kind-down: ## Delete local KinD cluster
	kind delete cluster --name $(KIND_CLUSTER)

verify-strangler: ## Verify Strangler-Fig weighted routing on KinD
	./tests/integration/test_strangler_routing.sh

verify-canary: ## Verify Argo Rollouts automated canary rollback on KinD
	./tests/integration/test_canary_rollback.sh

supply-chain: build-images ## Generate SBOM, scan with Trivy, sign and verify with Cosign
	syft $(ORDERS_IMAGE) -o spdx-json=/tmp/orders.sbom.json
	trivy image --exit-code 1 --severity HIGH,CRITICAL $(ORDERS_IMAGE)
	trivy image --exit-code 1 --severity HIGH,CRITICAL $(LEGACY_IMAGE)
	./tests/integration/verify_cosign_local.sh $(ORDERS_IMAGE)

verify-all: tf-fmt tf-validate tf-test tf-lint tf-sec test-services gitops-validate ansible-lint packer-validate ## Run all static and unit verification checks
