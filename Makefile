SHELL := /bin/bash
DIST  := dist

GOOS        ?= linux
GOARCH      ?= amd64
CGO_ENABLED ?= 0

LAMBDA_DIRS := start_execution get_task run_task notify_failure api worker_echo

# --- AWS / Localstack Configuration ---
REGION       ?= eu-west-1
ENDPOINT_URL ?= http://127.0.0.1:4566
AWS          ?= aws
AWSLOCAL     := $(shell command -v awslocal 2>/dev/null)
AWSCMD       := $(if $(AWSLOCAL),awslocal,$(AWS) --endpoint-url=$(ENDPOINT_URL))

# --- Terraform Configuration ---
TF_DIR ?= infra/terraform/envs/local

.PHONY: build clean tf-init tf-apply destroy outputs deploy-infra check go-init go-clean go-tidy go-reset

# Go
go-init:
	@set -euo pipefail; \
	cd "$(ROOT)"; \
	if [ -f go.mod ]; then \
	  echo ">> go.mod already exists (skipping go mod init)"; \
	else \
	  echo ">> initializing Go module"; \
	  go mod init cron-orchestrator-poc; \
	fi; \
	echo ">> adding aws-lambda-go dependency"; \
	go get github.com/aws/aws-lambda-go/lambda@latest; \
	echo ">> tidying"; \
	go mod tidy; \
	echo ">> done"; \
	ls -la go.mod go.sum

## clean: Borra el binario local y la caché de compilación de Go
go-clean:
	@echo "==> Limpiando binarios y caché de compilación..."
	go clean
	rm -f $(BINARY_NAME)
	rm -f *.out *.test *.exe
	@echo "Listo."

## tidy: Limpia el archivo go.mod eliminando dependencias no usadas
go-tidy:
	@echo "==> Limpiando dependencias en go.mod..."
	go mod tidy
	@echo "Listo."

## reset: BORRADO TOTAL. Quita módulos descargados, go.sum y recrea el entorno
go-reset: clean
	@echo "==> ¡CUIDADO! Borrando caché de módulos y archivos de dependencias..."
	go clean -modcache
	rm -f go.sum
	# Opcional: rm go.mod && go mod init <nombre>
	go mod tidy
	@echo "Entorno reseteado. Solo queda tu código y un go.mod limpio."

#Terraform 
## tf-init: Initialize Terraform
tf-init:
	@cd $(TF_DIR) && terraform init

tf-apply:
	@cd $(TF_DIR) && terraform fmt -recursive
	@cd $(TF_DIR) && terraform apply -auto-approve

## destroy: Destroy infrastructure
destroy:
	@cd $(TF_DIR) && terraform destroy -auto-approve

## outputs: Show Terraform outputs
outputs:
	@cd $(TF_DIR) && terraform output

deploy-infra: tf-init tf-apply
	@echo "==> Deploying infrastructure..."
	
# Lambda
build:
	@mkdir -p $(DIST)
	@for d in $(LAMBDA_DIRS); do \
	  echo ">> build $$d"; \
	  mkdir -p $(DIST)/$$d; \
	  (cd services/$$d && GOOS=$(GOOS) GOARCH=$(GOARCH) CGO_ENABLED=$(CGO_ENABLED) go build -o ../../$(DIST)/$$d/main ./cmd/lambda); \
	done

## check: List resources in Localstack/AWS to verify state
check:
	@echo "==> Checking resources via $(AWSCMD)"
	@$(AWSCMD) dynamodb list-tables || true
	@$(AWSCMD) stepfunctions list-state-machines || true
	@$(AWSCMD) events list-rules || true
	@$(AWSCMD) events list-targets-by-rule --rule cron-orchestrator-local-demo-every-minute
	@$(AWSCMD) lambda list-functions
	@$(AWSCMD) sns list-topics
clean:
	rm -rf $(DIST)