# Floci Deployment Script Explanation

This document breaks down the logic of `deploy-to-floci.sh`, which automates the deployment of the Assessment IDE into the emulated cloud environment.

## 1. Configuration & Setup
The script starts by setting environment variables for the AWS CLI and defining the target infrastructure names (ECR repo, ECS cluster, etc.).
- `AWS_PAGER=""`: Disables interactive JSON paging so the script doesn't hang.
- `ENDPOINT="http://localhost:4566"`: Directs all AWS commands to the Floci emulator.

## 2. ECR (Elastic Container Registry) Management
- **Repo Creation**: Checks if the `assessment-code-server` repository exists in Floci. If not, it creates it.
- **Docker Login**: Authenticates the local Docker client with the Floci registry (`localhost:5100`) using mock credentials.

## 3. The Build Process
- **`docker build --no-cache`**: Builds the custom VS Code image from the `./custom-VS-Code` directory.
    - The `--no-cache` flag is critical; it forces Docker to re-download extensions and re-apply settings, ensuring that theme changes are never skipped due to caching.

## 4. Image Push
- **Tagging**: Tags the local image with the full ECR URI (`000000000000.dkr...`).
- **Pushing**: Uploads the image to Floci's registry. Because this happens on `localhost`, it is nearly instantaneous.

## 5. ECS (Elastic Container Service) Orchestration
- **Cluster Creation**: Ensures a cluster named `assessment-cluster` exists.
- **Task Registration**: Defines **how** the container should run.
    - **Network Mode: host**: This is essential. It tells the container to bind its ports to the "host" network of the Floci engine.
    - **Environment**: Injects the AWS credentials and endpoints so the IDE can communicate back to Floci (e.g., for S3 access).
- **Clean Service Recreate**: 
    - The script **deletes** the existing service and **recreates** it. 
    - In an emulator environment, this is the most reliable way to guarantee that the old container is killed and the fresh image is pulled.

## 6. Resource Cleanup
- **Container Pruning**: Automatically finds and deletes any "Exited" or "Stopped" containers that were previously created by Floci ECS.
- **Image Pruning**: Deletes the old local image to ensure the next build starts from a blank slate.

## 7. The Network Gateway (The Bridge)
Since Floci runs in its own network, the ECS tasks it starts are not directly visible to your Mac's browser.
1. **Container Discovery**: The script uses `docker ps` to find the unique name of the newly started ECS container (e.g., `floci-ecs-abc-123`).
2. **Socat Bridge**: It starts a small helper container (`floci-gateway-1`) that:
    - Listens on **your Mac's** port `8080`.
    - Forwards every packet to the **internal** ECS container's port `8080`.
    - This is why you can access the "Cloud IDE" via `http://localhost:8080`.

## Summary of Execution
Every time you run the script, it effectively "wipes and replaces" the entire deployment, ensuring that what you see in the browser is exactly what is in your `custom-VS-Code` source code.
