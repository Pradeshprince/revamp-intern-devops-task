#!/bin/bash

set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

# Update package information
apt-get update

# Install required system utilities
apt-get install -y \
  ca-certificates \
  curl \
  unzip \
  git \
  gnupg

# Configure the official Docker repository
install -m 0755 -d /etc/apt/keyrings

curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
  -o /etc/apt/keyrings/docker.asc

chmod a+r /etc/apt/keyrings/docker.asc

. /etc/os-release

cat > /etc/apt/sources.list.d/docker.sources <<DOCKER
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: ${VERSION_CODENAME}
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
DOCKER

apt-get update

# Install Docker Engine and Compose
apt-get install -y \
  docker-ce \
  docker-ce-cli \
  containerd.io \
  docker-buildx-plugin \
  docker-compose-plugin

# Enable Docker
systemctl enable --now docker

# Allow Ubuntu user to run Docker
usermod -aG docker ubuntu

# Install AWS CLI v2 for ARM64
TEMP_DIR=$(mktemp -d)

curl -fsSL \
  https://awscli.amazonaws.com/awscli-exe-linux-aarch64.zip \
  -o "$TEMP_DIR/awscliv2.zip"

unzip -q "$TEMP_DIR/awscliv2.zip" -d "$TEMP_DIR"

"$TEMP_DIR/aws/install"

rm -rf "$TEMP_DIR"

# Create application deployment directory
install -d -o ubuntu -g ubuntu -m 0750 /home/ubuntu/app

# Verify installed software
docker --version
docker compose version
aws --version

echo "EC2 environment setup completed successfully"
