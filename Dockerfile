# ==================================================================
# Self-hosting reverse proxy - Multi-stage build with Nix
# ==================================================================
# Build: docker build -t self-hosted-proxy .
# Run:   docker run -p 8080:8080 self-hosted-proxy
# ==================================================================

# Stage 1: Build with Nix
FROM nixos/nix:latest AS builder

RUN mkdir -p /etc/nix && \
    echo "experimental-features = nix-command flakes" >> /etc/nix/nix.conf && \
    echo "filter-syscalls = false" >> /etc/nix/nix.conf

WORKDIR /build

COPY . .

# Nix flakes require a git repository
RUN git init && git add -A

# Build the entrypoint (resolves all Nix dependencies: nginx, envsubst, bash)
RUN nix build .#default

# Collect the minimal runtime closure (only required /nix/store paths)
RUN mkdir -p /closure/nix/store && \
    for path in $(nix path-info --recursive ./result); do \
      cp -a "$path" /closure/nix/store/; \
    done && \
    readlink -f ./result > /closure/entrypoint-path

# Extract mime.types from the nginx package
RUN find /nix/store -name mime.types -path '*/nginx/conf/*' -print -quit | \
    xargs -I{} cp {} /closure/mime.types

# ==================================================================
# Stage 2: Minimal runtime
# ==================================================================
FROM debian:bookworm-slim

# Copy the Nix store closure (all dependencies with pinned versions)
COPY --from=builder /closure/nix/store /nix/store

# Create entrypoint symlink
COPY --from=builder /closure/entrypoint-path /tmp/entrypoint-path
RUN ln -sf "$(cat /tmp/entrypoint-path)" /entrypoint && rm /tmp/entrypoint-path

# Nginx config and static files
RUN mkdir -p /etc/nginx /app/public /tmp
COPY --from=builder /closure/mime.types /etc/nginx/mime.types
COPY nginx/nginx.conf.template /etc/nginx/nginx.conf.template
COPY public/ /app/public/

ENV PORT=8080
ENV LIBRETRANSLATE_HOST=libretranslate
ENV LIBRETRANSLATE_PORT=5000

EXPOSE 8080
WORKDIR /app

CMD ["/entrypoint"]
