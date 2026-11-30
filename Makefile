.PHONY: help install-kubeseal fetch-seal-cert seal-cloudflare seal-vaultwarden seal-seafile seal-pydio seal-moksori seal-sish-hostkey

KUBECTL ?= kubectl
KUBESEAL ?= kubeseal
KUBESEAL_OS ?= linux
KUBESEAL_ARCH ?= amd64
KUBESEAL_BIN ?= ./bin/kubeseal
KUBESEAL_VERSION ?=
KUBESEAL_TAG ?=
SEAL_CERT ?= ./secrets/sealed-secrets-public.pem

help:
	@echo "Targets:"
	@echo "  install-kubeseal  Download kubeseal CLI into ./bin"
	@echo "  fetch-seal-cert   Fetch Sealed Secrets public cert into SEAL_CERT"
	@echo "  seal-cloudflare   Generate SealedSecret for Cloudflare API token"
	@echo "  seal-vaultwarden  Generate SealedSecret for Vaultwarden admin token"
	@echo "  seal-seafile      Generate SealedSecret for Seafile DB/admin creds"
	@echo "  seal-pydio        Generate SealedSecret for Pydio Cells DB creds"
	@echo "  seal-moksori      Generate SealedSecret for moksori Discord token"
	@echo "  seal-sish-hostkey Generate SealedSecret for sish SSH host key (SISH_HOSTKEY=path)"

install-kubeseal:
	@mkdir -p ./bin
	@TAG="$(KUBESEAL_TAG)"; \
	if [ -z "$$TAG" ] && [ -n "$(KUBESEAL_VERSION)" ]; then TAG="v$(KUBESEAL_VERSION)"; fi; \
	if [ -z "$$TAG" ]; then \
		TAG=$$(curl -fsSL https://api.github.com/repos/bitnami-labs/sealed-secrets/releases/latest | awk -F '"' '/"tag_name":/ {print $$4}'); \
	fi; \
	if [ -z "$$TAG" ]; then echo "Failed to determine kubeseal release tag" >&2; exit 1; fi; \
	VERSION=$${TAG#v}; \
	URL="https://github.com/bitnami-labs/sealed-secrets/releases/download/$${TAG}/kubeseal-$${VERSION}-$(KUBESEAL_OS)-$(KUBESEAL_ARCH).tar.gz"; \
	TMP="/tmp/kubeseal-$${VERSION}.tar.gz"; \
	curl -fsSL "$$URL" -o "$$TMP"; \
	tar -xz -C ./bin -f "$$TMP" kubeseal; \
	chmod +x "$(KUBESEAL_BIN)"; \
	echo "kubeseal installed at $(KUBESEAL_BIN)"

fetch-seal-cert:
	$(KUBESEAL) --fetch-cert \
		--controller-namespace sealed-secrets \
		--controller-name sealed-secrets-controller \
		> "$(SEAL_CERT)"

seal-cloudflare:
	@test -n "$(CLOUDFLARE_API_TOKEN)" || (echo "CLOUDFLARE_API_TOKEN is required" >&2; exit 1)
	$(KUBECTL) -n cert-manager create secret generic cloudflare-api-token-secret \
		--from-literal=api-token="$(CLOUDFLARE_API_TOKEN)" \
		--dry-run=client -o yaml | \
	$(KUBESEAL) --cert "$(SEAL_CERT)" --format yaml > \
		clusters/k3s/infra/cert-manager/sealedsecret-cloudflare.yml

seal-vaultwarden:
	@test -n '$(value VAULTWARDEN_ADMIN_TOKEN)' || (echo "VAULTWARDEN_ADMIN_TOKEN is required" >&2; exit 1)
	$(KUBECTL) -n vaultwarden create secret generic vaultwarden-secret \
		--from-literal=ADMIN_TOKEN='$(value VAULTWARDEN_ADMIN_TOKEN)' \
		--dry-run=client -o yaml | \
	$(KUBESEAL) --cert "$(SEAL_CERT)" --format yaml > \
		clusters/k3s/apps/vaultwarden/sealedsecret.yml

seal-seafile:
	@test -n "$(SEAFILE_DB_ROOT_PASSWD)" || (echo "SEAFILE_DB_ROOT_PASSWD is required" >&2; exit 1)
	@test -n "$(SEAFILE_ADMIN_EMAIL)" || (echo "SEAFILE_ADMIN_EMAIL is required" >&2; exit 1)
	@test -n "$(SEAFILE_ADMIN_PASSWORD)" || (echo "SEAFILE_ADMIN_PASSWORD is required" >&2; exit 1)
	$(KUBECTL) -n seafile create secret generic seafile-secret \
		--from-literal=DB_ROOT_PASSWD="$(SEAFILE_DB_ROOT_PASSWD)" \
		--from-literal=ADMIN_EMAIL="$(SEAFILE_ADMIN_EMAIL)" \
		--from-literal=ADMIN_PASSWORD="$(SEAFILE_ADMIN_PASSWORD)" \
		--dry-run=client -o yaml | \
	$(KUBESEAL) --cert "$(SEAL_CERT)" --format yaml > \
		clusters/k3s/apps/seafile/sealedsecret.yml

seal-pydio:
	@test -n "$(CELLS_DB_PASSWORD)" || (echo "CELLS_DB_PASSWORD is required" >&2; exit 1)
	@test -n "$(MYSQL_ROOT_PASSWORD)" || (echo "MYSQL_ROOT_PASSWORD is required" >&2; exit 1)
	$(KUBECTL) -n pydio create secret generic pydio-secret \
		--from-literal=CELLS_DB_PASSWORD="$(CELLS_DB_PASSWORD)" \
		--from-literal=MYSQL_ROOT_PASSWORD="$(MYSQL_ROOT_PASSWORD)" \
		--dry-run=client -o yaml | \
	$(KUBESEAL) --cert "$(SEAL_CERT)" --format yaml > \
		clusters/k3s/apps/pydio/sealedsecret.yml

seal-moksori:
	@test -n "$(DISCORD_TOKEN)" || (echo "DISCORD_TOKEN is required" >&2; exit 1)
	$(KUBECTL) -n moksori create secret generic moksori-secret \
		--from-literal=DISCORD_TOKEN="$(DISCORD_TOKEN)" \
		--dry-run=client -o yaml | \
	$(KUBESEAL) --cert "$(SEAL_CERT)" --format yaml > \
		clusters/k3s/apps/moksori/sealedsecret.yml

seal-sish-hostkey:
	@test -n "$(SISH_HOSTKEY)" || (echo "SISH_HOSTKEY (path to ssh_host_ed25519_key) is required" >&2; exit 1)
	$(KUBECTL) -n sish create secret generic sish-hostkey \
		--from-file=ssh_host_ed25519_key="$(SISH_HOSTKEY)" \
		--dry-run=client -o yaml | \
	$(KUBESEAL) --cert "$(SEAL_CERT)" --format yaml > \
		clusters/k3s/apps/sish/sealedsecret.yml
