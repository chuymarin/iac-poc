#!/bin/bash
set -e

LOG_FILE="/var/log/user_data.log"

echo "=== User Data Script Started at $(date) ==="

yum update -y

echo "=== Installing nginx ==="
amazon-linux-extras install nginx1 -y
systemctl enable nginx
systemctl start nginx

# Verify nginx is running on port 80
if systemctl is-active --quiet nginx; then
  echo "SUCCESS: Nginx is running on port 80"
else
  echo "WARNING: Nginx might not be running"
  systemctl status nginx || true
fi

echo "=== Installing Docker ==="
yum install -y docker
systemctl enable docker
systemctl start docker

# Verify docker is running
if systemctl is-active --quiet docker; then
  echo "SUCCESS: Docker is running"
else
  echo "WARNING: Docker might not be running"
  systemctl status docker || true
fi

# Add ec2-user to docker group
usermod -aG docker ec2-user

echo "=== Installing PostgreSQL client ==="
amazon-linux-extras install postgresql14 -y

# Verify postgresql client is installed
if command -v psql >/dev/null 2>&1; then
  echo "SUCCESS: PostgreSQL client is installed"
  psql --version
else
  echo "WARNING: PostgreSQL client might not be installed correctly"
fi

echo "=== Installing AWS CLI ==="
yum install -y aws-cli

echo "=== Obtaining RDS database information ==="
DB_IDENTIFIER="iac-poc-db"
AWS_REGION="us-east-1"

# Get master secret ARN from RDS instance
echo "Getting master secret ARN from RDS instance..."
MASTER_SECRET_ARN=$(aws rds describe-db-instances \
  --db-instance-identifier ${DB_IDENTIFIER} \
  --region ${AWS_REGION} \
  --query 'DBInstances[0].MasterUserSecret.SecretArn' \
  --output text)

if [ -z "${MASTER_SECRET_ARN}" ] || [ "${MASTER_SECRET_ARN}" = "None" ]; then
  echo "ERROR: Could not retrieve master secret ARN"
  exit 1
fi

echo "Master Secret ARN: ${MASTER_SECRET_ARN}"

# Get user and password from Secrets Manager
echo "Retrieving credentials from Secrets Manager..."
SECRET_JSON=$(aws secretsmanager get-secret-value \
  --secret-id ${MASTER_SECRET_ARN} \
  --region ${AWS_REGION} \
  --query 'SecretString' \
  --output text)

if [ -z "${SECRET_JSON}" ]; then
  echo "ERROR: Could not retrieve secret from Secrets Manager"
  exit 1
fi

# Extract username and password from JSON
DB_USERNAME=$(echo ${SECRET_JSON} | grep -o '"username":"[^"]*' | cut -d'"' -f4)
DB_PASSWORD=$(echo ${SECRET_JSON} | grep -o '"password":"[^"]*' | cut -d'"' -f4)

if [ -z "${DB_USERNAME}" ] || [ -z "${DB_PASSWORD}" ]; then
  echo "ERROR: Could not extract username or password from secret"
  exit 1
fi

echo "Database Username: ${DB_USERNAME}"

# Get DB endpoint
echo "Getting database endpoint..."
DB_ENDPOINT=$(aws rds describe-db-instances \
  --db-instance-identifier ${DB_IDENTIFIER} \
  --region ${AWS_REGION} \
  --query 'DBInstances[0].Endpoint.Address' \
  --output text)

if [ -z "${DB_ENDPOINT}" ] || [ "${DB_ENDPOINT}" = "None" ]; then
  echo "ERROR: Could not retrieve database endpoint"
  exit 1
fi

echo "Database Endpoint: ${DB_ENDPOINT}"

# Get DB name
echo "Getting database name..."
DB_NAME=$(aws rds describe-db-instances \
  --db-instance-identifier ${DB_IDENTIFIER} \
  --region ${AWS_REGION} \
  --query 'DBInstances[0].DBName' \
  --output text)

if [ -z "${DB_NAME}" ] || [ "${DB_NAME}" = "None" ]; then
  echo "ERROR: Could not retrieve database name"
  exit 1
fi

echo "Database Name: ${DB_NAME}"

# Get DB port
echo "Getting database port..."
DB_PORT=$(aws rds describe-db-instances \
  --db-instance-identifier ${DB_IDENTIFIER} \
  --region ${AWS_REGION} \
  --query 'DBInstances[0].Endpoint.Port' \
  --output text)

if [ -z "${DB_PORT}" ] || [ "${DB_PORT}" = "None" ]; then
  echo "ERROR: Could not retrieve database port"
  exit 1
fi

echo "Database Port: ${DB_PORT}"

# Connect to database using psql and show some info
echo "=== Connecting to database with psql ==="
export PGPASSWORD=${DB_PASSWORD}

psql -h ${DB_ENDPOINT} -p ${DB_PORT} -U ${DB_USERNAME} -d ${DB_NAME} <<EOF
SELECT version();
SELECT current_database();
SELECT current_user;
\dt
\q
EOF

if [ $? -eq 0 ]; then
  echo "SUCCESS: Successfully connected to database and retrieved information"
else
  echo "WARNING: Database connection or query failed"
fi

unset PGPASSWORD

echo "=== Validating services ==="
sleep 2

echo "=== Summary ==="
echo "Nginx status: $(systemctl is-active nginx)"
echo "Docker status: $(systemctl is-active docker)"
echo "=== User Data Script Completed at $(date) ==="
