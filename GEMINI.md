# Floci & Custom VS Code Workspace

This workspace contains two main components: a Floci-powered S3 emulator and a highly customized code-server environment for technical assessments.

## Architecture Overview

### 1. Floci (Cloud Emulator)
- **Service:** Defined in `docker-compose.yaml`.
- **Image:** `floci/floci:latest`
- **Port:** `4566` (S3 API).
- **Storage:** Hybrid mode, persistent data stored in `./data`.

### 2. Custom VS Code (Assessment Platform)
- **Deployment:** Managed via Floci ECR and ECS.
- **Image:** Stored in `localhost:4566/assessment-code-server`.
- **Runtime:** Runs as an ECS Service within the `assessment-cluster`.
- **Ports:** `8080` (IDE), `3000` (Preview).
- **Connection:** Tasks are configured to point to the `floci` endpoint for S3 operations.

## Workspace Conventions

- **Persistence:** All S3 state should be managed via the `data/` directory.
- **Deployment:** Use the provided `deploy-to-floci.sh` script to build and deploy the IDE to the emulated cloud environment.
- **Subdirectory Instructions:** This project uses scoped instructions. Refer to the `GEMINI.md` in specific subdirectories for specialized workflows.

## Development Workflow

- **Start Floci Engine:** `docker compose up -d` (starts the core emulator).
- **Deploy IDE to Cloud:** `./deploy-to-floci.sh` (builds, pushes to ECR, and starts ECS service).
- **Access IDE:** `http://localhost:8080`
- **Detailed Assessment Docs:** See [./custom-VS-Code/GEMINI.md](./custom-VS-Code/GEMINI.md).
