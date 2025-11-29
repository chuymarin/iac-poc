#!/bin/bash
set -e

echo "Starting user_data script..."

yum update -y

echo "Installing Docker..."
yum install -y docker
systemctl enable docker
systemctl start docker
usermod -aG docker ec2-user

echo "Validating Docker installation..."
docker --version || { echo "ERROR: Docker validation failed"; exit 1; }

echo "Installing Docker Compose plugin..."
mkdir -p /usr/local/lib/docker/cli-plugins
curl -SL "https://github.com/docker/compose/releases/latest/download/docker-compose-linux-$(uname -m)" -o /usr/local/lib/docker/cli-plugins/docker-compose
chmod +x /usr/local/lib/docker/cli-plugins/docker-compose

echo "Validating Docker Compose installation..."
docker compose version || { echo "ERROR: Docker Compose validation failed"; exit 1; }

echo "All installations completed successfully!"
echo "Docker status: $(systemctl is-active docker)"
echo "Docker version: $(docker --version)"
echo "Docker Compose version: $(docker compose version)"
