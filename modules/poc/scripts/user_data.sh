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

echo "=== Installing nginx ==="
amazon-linux-extras install nginx1 -y
systemctl enable nginx

echo "=== Downloading application from S3 ==="
mkdir -p $APP_DIR
aws s3 cp s3://$${S3_BUCKET}/$${APP_ZIP_FILE} /tmp/$${APP_ZIP_FILE}

echo "=== Extracting application ==="
cd $APP_DIR
unzip -q /tmp/$${APP_ZIP_FILE} -d $APP_DIR
rm /tmp/$${APP_ZIP_FILE}

echo "=== Installing Python dependencies ==="
pip3 install -r requirements.txt

echo "=== Configuring nginx as reverse proxy ==="
cat > /etc/nginx/conf.d/app-poc.conf <<EOF
upstream app_poc {
    server localhost:$${APP_PORT};
}

server {
    listen 80;
    server_name _;

    location / {
        proxy_pass http://app_poc;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_connect_timeout 60s;
        proxy_send_timeout 60s;
        proxy_read_timeout 60s;
    }
}
EOF

rm -f /etc/nginx/conf.d/default.conf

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

echo "=== Starting nginx ==="
systemctl start nginx

echo "=== Validating services ==="
sleep 5

if systemctl is-active --quiet nginx; then
  echo "SUCCESS: Nginx is running"
else
  echo "ERROR: Nginx failed to start"
  exit 1
fi

if systemctl is-active --quiet app-poc; then
  echo "SUCCESS: App POC service is running"
else
  echo "WARNING: App POC service might not be running"
  systemctl status app-poc || true
fi

echo "=== Summary ==="
echo "Nginx status: $(systemctl is-active nginx)"
echo "App POC status: $(systemctl is-active app-poc)"
echo "Application directory: $APP_DIR"
echo "Application port: $${APP_PORT}"
echo "=== User Data Script Completed at $(date) ==="
