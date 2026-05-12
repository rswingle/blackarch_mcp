# BlackArch MCP Server Docker image
FROM blackarchlinux/blackarch:latest

ARG BLACKARCH_EXTRA_PACKAGES=""
ARG BLACKARCH_TOOL_GROUP="blackarch"
ARG CUSTOM_CA_PEM=""

ENV DEBIAN_FRONTEND=noninteractive \
    PATH="/opt/venv/bin:$PATH" \
    PYTHONUNBUFFERED=1

# Optionally inject a custom corporate/proxy CA before package installs.
# Example:
#   docker build \
#     --build-arg CUSTOM_CA_PEM="$(cat company-root-ca.crt)" \
#     -t blackarch-mcp-server:latest .
RUN if [ -n "$CUSTOM_CA_PEM" ]; then \
      mkdir -p /usr/local/share/ca-certificates && \
      printf '%s\n' "$CUSTOM_CA_PEM" > /usr/local/share/ca-certificates/custom-proxy-ca.crt && \
      update-ca-certificates; \
    fi

# Install Python runtime and dependencies needed for MCP.
# Default behavior attempts full BlackArch coverage. Some upstream packages
# may be temporarily uninstallable due to dependency conflicts; we install
# as many as possible and write a failure report.
RUN pacman -Syu --noconfirm --needed \
    python \
    python-pip \
    python-virtualenv \
    libffi \
    openssl \
    ca-certificates \
    pacman-contrib \
    jq && \
    if [ -n "$BLACKARCH_EXTRA_PACKAGES" ]; then \
      pacman -S --noconfirm --needed $BLACKARCH_EXTRA_PACKAGES; \
    fi && \
    if [ -n "$BLACKARCH_TOOL_GROUP" ]; then \
      mkdir -p /var/log/blackarch-mcp && \
      pkglist="$(pacman -Sg "$BLACKARCH_TOOL_GROUP" | awk '{print $2}' | sort -u)" && \
      : > /var/log/blackarch-mcp/install-failed.txt && \
      for pkg in $pkglist; do \
        pacman -S --noconfirm --needed "$pkg" >/tmp/pacman-install.log 2>&1 || { \
          echo "$pkg" >> /var/log/blackarch-mcp/install-failed.txt; \
        }; \
      done && \
      total_pkgs=$(printf '%s\n' "$pkglist" | sed '/^$/d' | wc -l) && \
      failed_pkgs=$(wc -l < /var/log/blackarch-mcp/install-failed.txt || true) && \
      installed_pkgs=$((total_pkgs - failed_pkgs)) && \
      printf '{"group":"%s","total":%s,"installed":%s,"failed":%s}\n' \
        "$BLACKARCH_TOOL_GROUP" "$total_pkgs" "$installed_pkgs" "$failed_pkgs" \
        > /var/log/blackarch-mcp/install-summary.json; \
    fi && \
    pacman -Scc --noconfirm
# Create virtual environment and install MCP SDK.
RUN python -m venv /opt/venv && \
    /opt/venv/bin/pip install --upgrade pip && \
    /opt/venv/bin/pip install "mcp[cli]" uvicorn

# Copy server files.
WORKDIR /app
COPY server.py .
COPY main.py .

# Make scripts executable.
RUN chmod +x server.py main.py

# Default command - run with stdio transport for MCP.
CMD ["python3", "-u", "/app/server.py"]
