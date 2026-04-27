# Memara Dify plugin — dev and packaging (Dify CLI + Python 3.12)
ARG DIFY_PLUGIN_DAEMON_VERSION=0.6.0

FROM python:3.12-slim-bookworm

RUN apt-get update -qq \
	&& apt-get install -qq -y --no-install-recommends ca-certificates curl git \
	&& rm -rf /var/lib/apt/lists/*

ARG DIFY_PLUGIN_DAEMON_VERSION
ARG TARGETARCH
RUN set -eux; \
	case "${TARGETARCH:-amd64}" in \
		arm64) DIFY_CLI_ARCH=linux-arm64 ;; \
		amd64) DIFY_CLI_ARCH=linux-amd64 ;; \
		*) DIFY_CLI_ARCH=linux-amd64 ;; \
	esac; \
	curl -fsSL -o /usr/local/bin/dify \
	"https://github.com/langgenius/dify-plugin-daemon/releases/download/${DIFY_PLUGIN_DAEMON_VERSION}/dify-plugin-${DIFY_CLI_ARCH}"; \
	chmod +x /usr/local/bin/dify

WORKDIR /app

COPY requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt

COPY . .
RUN git config --global user.name "Memara" \
	&& git config --global user.email "github@memara.io" \
	&& git config --global init.defaultBranch main

CMD ["sleep", "infinity"]
