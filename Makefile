IMAGE := mobiledevops/tauri-sdk-image
CHROME ?= /Applications/Google Chrome.app/Contents/MacOS/Google Chrome
DIGESTS ?= digests

# Version of the Tauri CLI, from the Dockerfile
tauri_version := $(shell awk -F'"' '/TAURI_CLI_VERSION=/ { print $$2; exit }' Dockerfile)
tauri_major := $(firstword $(subst ., ,$(tauri_version)))

# The Git tag of a release has to be the version of the Tauri CLI
release-check:
	@test "$(IMAGE_TAG)" = "$(tauri_version)" || \
		{ echo "The Git tag $(IMAGE_TAG) has to be the Tauri CLI version $(tauri_version)"; exit 1; }

# The release workflow builds each architecture on its own runner, without emulation, and
# pushes it by digest. release-manifest tags the combined image.
release-digest: release-check
	docker buildx build --metadata-file metadata.json \
		--output type=image,name=$(IMAGE),push-by-digest=true,name-canonical=true,push=true .
	mkdir -p $(DIGESTS)
	jq -r '."containerimage.digest"' metadata.json > "$(DIGESTS)/$$(uname -m)"

release-manifest: release-check
	docker buildx imagetools create -t $(IMAGE):latest -t $(IMAGE):$(tauri_major) -t $(IMAGE):$(tauri_version) \
		$$(sed 's|^|$(IMAGE)@|' $(DIGESTS)/*)

build:
	docker build --load -t $(IMAGE) .

lint:
	shellcheck bin/tauri-build test/run.sh

test: build
	docker run --rm -v "$(CURDIR)/test:/src:ro" $(IMAGE) bash /src/run.sh

run:
	docker run -it --rm $(IMAGE) /bin/bash

social-preview:
	"$(CHROME)" --headless=new --hide-scrollbars --window-size=1280,640 --virtual-time-budget=5000 \
		--screenshot="$(CURDIR)/docs/images/social-preview.png" "file://$(CURDIR)/docs/images/social-preview.html"

.PHONY: release-check release-digest release-manifest build lint test run social-preview
