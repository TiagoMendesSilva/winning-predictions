SHELL := /bin/bash

.PHONY: help tf-init tf-fmt tf-plan tf-apply tf-output backend-deploy backend-rollback mobile-build mobile-distribute mobile-build-ios mobile-submit-testflight mobile-distribute-ios

help:
	@echo "Targets:"
	@echo "  tf-init                  terraform init"
	@echo "  tf-fmt                   terraform fmt -recursive"
	@echo "  tf-plan                  terraform plan"
	@echo "  tf-apply                 terraform apply"
	@echo "  tf-output                terraform output"
	@echo "  backend-deploy           deploy backend JAR to EC2"
	@echo "  backend-rollback         rollback backend to previous JAR"
	@echo "  mobile-build             build Android APK with EAS"
	@echo "  mobile-distribute        distribute Android APK via Firebase App Distribution"
	@echo "  mobile-build-ios         build iOS IPA with EAS"
	@echo "  mobile-submit-testflight submit latest iOS build to TestFlight"
	@echo "  mobile-distribute-ios    distribute iOS IPA via Firebase App Distribution (Ad Hoc)"

tf-init:
	cd terraform && terraform init

tf-fmt:
	terraform fmt -recursive terraform

tf-plan:
	cd terraform && terraform plan

tf-apply:
	cd terraform && terraform apply

tf-output:
	cd terraform && terraform output

backend-deploy:
	./backend/deploy.sh

backend-rollback:
	./backend/rollback.sh

mobile-build:
	./mobile/build-android.sh

mobile-distribute:
	./mobile/distribute-firebase.sh

mobile-build-ios:
	./mobile/build-ios.sh

mobile-submit-testflight:
	./mobile/submit-testflight.sh

mobile-distribute-ios:
	./mobile/distribute-firebase-ios.sh
