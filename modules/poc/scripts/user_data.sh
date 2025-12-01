#!/bin/bash
set -e

LOG_FILE="/var/log/user_data.log"
exec > >(tee -a $LOG_FILE) 2>&1

echo "=== User Data Script Started at $(date) ==="

# Variables from Terraform template
S3_BUCKET="${s3_bucket}"
APP_ZIP_FILE="${app_zip_file}"
APP_DIR="/opt/app-poc"
APP_PORT="${app_port}"
SECRET_NAME="${secret_name}"
AWS_REGION="${aws_region}"

yum update -y

echo "=== Installing Python and dependencies ==="
yum install -y python3 python3-pip

echo "=== Installing AWS CLI ==="
yum install -y aws-cli

echo "=== Installing unzip ==="
yum install -y unzip

echo "=== Installing nginx (basic, no proxy config) ==="
amazon-linux-extras install nginx1 -y
systemctl enable nginx
systemctl start nginx

# Verify nginx is running on port 80
if systemctl is-active --quiet nginx; then
  echo "SUCCESS: Nginx is running on port 80"
else
  echo "WARNING: Nginx might not be running"
fi

echo "=== Downloading application from S3 ==="
mkdir -p $APP_DIR
aws s3 cp s3://$${S3_BUCKET}/$${APP_ZIP_FILE} /tmp/$${APP_ZIP_FILE}

echo "=== Extracting application ==="
cd $APP_DIR
unzip -q /tmp/$${APP_ZIP_FILE}
rm /tmp/$${APP_ZIP_FILE}

# Handle case where zip might extract to a subdirectory
if [ -d "app-poc" ]; then
  echo "Moving files from app-poc subdirectory to $APP_DIR"
  mv app-poc/* .
  mv app-poc/.* . 2>/dev/null || true
  rmdir app-poc
fi

echo "=== Listing extracted files ==="
ls -la $APP_DIR

echo "=== Installing Python dependencies ==="
if [ -f "requirements.txt" ]; then
  pip3 install -r requirements.txt
else
  echo "ERROR: requirements.txt not found. Contents of $APP_DIR:"
  ls -la $APP_DIR
  exit 1
fi

echo "=== Setting environment variables ==="
cat > /etc/systemd/system/app-poc.service <<EOF
[Unit]
Description=App POC Flask Application
After=network.target

[Service]
Type=simple
User=ec2-user
WorkingDirectory=$${APP_DIR}
Environment="SECRET_NAME=$${SECRET_NAME}"
Environment="AWS_REGION=$${AWS_REGION}"
ExecStart=/usr/bin/python3 explore_db.py
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF

echo "=== Starting application service ==="
systemctl daemon-reload
systemctl enable app-poc
systemctl start app-poc

echo "=== Validating services ==="
sleep 5

if systemctl is-active --quiet app-poc; then
  echo "SUCCESS: App POC service is running"
else
  echo "WARNING: App POC service might not be running"
  systemctl status app-poc || true
fi

echo "=== Validating application port ==="
# Wait a bit more for the app to fully start
sleep 3

# Check if the port is listening
if command -v nc >/dev/null 2>&1; then
  if nc -z localhost $${APP_PORT} 2>/dev/null; then
    echo "SUCCESS: Application is listening on port $${APP_PORT}"
  else
    echo "WARNING: Application might not be listening on port $${APP_PORT}"
  fi
elif command -v curl >/dev/null 2>&1; then
  if curl -f http://localhost:$${APP_PORT}/health >/dev/null 2>&1; then
    echo "SUCCESS: Application is responding on port $${APP_PORT}"
  else
    echo "WARNING: Application might not be responding on port $${APP_PORT}"
  fi
else
  echo "INFO: Cannot validate port (nc and curl not available)"
fi

echo "=== Summary ==="
echo "App POC status: $(systemctl is-active app-poc)"
echo "Application directory: $APP_DIR"
echo "Application port: $${APP_PORT}"
echo "=== User Data Script Completed at $(date) ==="
