#!/bin/bash

# Configuration
export AWS_PAGER=""
ENDPOINT="http://localhost:4566"
REGION="us-east-1"
REPO_NAME="assessment-code-server"
ECR_URI="000000000000.dkr.ecr.us-east-1.localhost:5100/assessment-code-server"
CLUSTER_NAME="assessment-cluster"
SERVICE_NAME="code-server-service"
TASK_FAMILY="code-server-task"

echo "🚀 Starting deployment to Floci..."

# 0. Wait for Floci to be ready
echo "⏳ Waiting for Floci to initialize..."
sleep 5

# 1. Create ECR Repository
echo "📦 Creating ECR repository..."
aws --endpoint-url=$ENDPOINT ecr create-repository --repository-name $REPO_NAME --region $REGION || echo "Repository already exists."

# 2. Login to ECR (Mock)
echo "🔑 Logging into Floci ECR..."
docker login localhost:5100 -u test -p test

# 3. Build Docker Image
echo "🏗️ Building Docker image (fresh)..."
docker build --no-cache -t $REPO_NAME ./custom-VS-Code

# 4. Tag and Push to Floci ECR
echo "🏷️ Tagging and pushing image..."
docker tag $REPO_NAME $ECR_URI
docker push $ECR_URI

# 5. Create ECS Cluster
echo "🏗️ Creating ECS cluster..."
aws --endpoint-url=$ENDPOINT ecs create-cluster --cluster-name $CLUSTER_NAME --region $REGION

# 6. Register Task Definition
echo "📄 Registering ECS task definition..."
aws --endpoint-url=$ENDPOINT ecs register-task-definition \
    --family $TASK_FAMILY \
    --network-mode host \
    --container-definitions "[
        {
            \"name\": \"code-server\",
            \"image\": \"$ECR_URI\",
            \"cpu\": 256,
            \"memory\": 512,
            \"environment\": [
                { \"name\": \"AWS_ACCESS_KEY_ID\", \"value\": \"test\" },
                { \"name\": \"AWS_SECRET_ACCESS_KEY\", \"value\": \"test\" },
                { \"name\": \"AWS_DEFAULT_REGION\", \"value\": \"$REGION\" },
                { \"name\": \"AWS_ENDPOINT_URL\", \"value\": \"http://localhost:4566\" }
            ]
        }
    ]" --region $REGION

# 7. Create/Update ECS Service
echo "🚀 Deploying ECS service (Clean Recreate)..."
# Deleting service first to ensure a completely fresh start in the emulator
aws --endpoint-url=$ENDPOINT ecs delete-service --cluster $CLUSTER_NAME --service $SERVICE_NAME --force --region $REGION > /dev/null 2>&1 || true

echo "🆕 Creating fresh service..."
aws --endpoint-url=$ENDPOINT ecs create-service \
    --cluster $CLUSTER_NAME \
    --service-name $SERVICE_NAME \
    --task-definition $TASK_FAMILY \
    --desired-count 1 \
    --region $REGION

# 8. Cleanup old containers and images
echo "🧹 Pruning old resources..."
docker ps -a --filter "name=floci-ecs" --filter "status=exited" -q | xargs -r docker rm
# Prune the specific image to ensure the next build is truly fresh
docker rmi $REPO_NAME > /dev/null 2>&1 || true

echo "⏳ Waiting for code-server to start..."
sleep 5

# 8. Update Gateway Proxy
echo "🌉 Updating gateway proxy..."
CS_CONTAINER=$(docker ps --filter "name=floci-ecs" --filter "status=running" --format "{{.Names}}" | head -n 1)

if [ -n "$CS_CONTAINER" ]; then
    echo "Found container: $CS_CONTAINER"
    # We use docker run to override the gateway since it's easier than docker-compose for dynamic targets
    docker stop floci-gateway-1 || true
    docker rm floci-gateway-1 || true
    docker run -d --name floci-gateway-1 \
        --network floci_default \
        -p 8080:8080 -p 3000:3000 \
        alpine/socat \
        tcp-listen:8080,fork,reuseaddr tcp-connect:$CS_CONTAINER:8080
    echo "✅ Gateway updated!"
else
    echo "❌ Could not find code-server container. Check floci logs."
fi

echo "✅ Deployment complete!"
echo "🌐 Access IDE at http://localhost:8080"
