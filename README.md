# Asynchronous Job Processing System with Redis and Worker Queues

## Overview

This is a production-ready backend system for processing long-running tasks asynchronously using a job queue. The system implements a scalable architecture that decouples task invocation from execution, enabling responsive and resilient applications.

## Key Features

- **Asynchronous Job Processing**: Offload long-running tasks to background workers
- **Job Queue Management**: Uses Redis as a message broker with BullMQ for job queues
- **Priority Support**: Jobs can be assigned `high` or `default` priority levels
- **Automatic Retries**: Failed jobs are automatically retried up to 3 times
- **Status Tracking**: Complete lifecycle tracking of jobs (pending → processing → completed/failed)
- **Multiple Job Types**: Supports CSV export and email sending job types
- **Docker Containerization**: Full Docker and Docker Compose setup for reproducibility
- **Database Persistence**: PostgreSQL database for job metadata storage
- **Email Testing**: Integrated MailHog for mock SMTP email testing

## Architecture

### Components

1. **API Server** (`app` service): Express.js REST API for job creation and status queries
2. **Worker Service** (`worker` service): Background process consuming jobs from Redis queues
3. **PostgreSQL Database** (`db` service): Stores job metadata and history
4. **Redis** (`redis` service): Message broker for job queue
5. **MailHog** (`mailhog` service): Mock SMTP server for testing email jobs

### Flow

```
Client → API Server → Redis Queue → Worker → Database
                        ↓
                    Retry Queue (on failure)
```

## Setup Instructions

### Prerequisites

- Docker and Docker Compose installed
- Node.js 18+ (for local development)

### Environment Setup

1. Clone or extract the project directory
2. The `.env` file is pre-configured with default values:

```env
API_PORT=3000
DATABASE_URL=postgresql://user:password@db:5432/jobs_db
REDIS_URL=redis://redis:6379
MAIL_HOST=mailhog
MAIL_PORT=1025
MAIL_FROM=noreply@example.com
```

### Running the Application

```bash
# Start all services
docker-compose up --build

# The system will automatically:
# - Create PostgreSQL database and tables
# - Start Redis instance
# - Start the API server on port 3000
# - Start worker service(s)
# - Make MailHog available on port 8025
```

Wait for all services to report healthy status (usually within 30-60 seconds).

## API Endpoints

### 1. Health Check
```
GET /health

Response:
{
  "status": "ok"
}
```

### 2. Create Job
```
POST /jobs
Content-Type: application/json

{
  "type": "CSV_EXPORT",
  "priority": "default",
  "payload": {
    "data": [
      {"id": 1, "name": "Alice", "email": "alice@example.com"},
      {"id": 2, "name": "Bob", "email": "bob@example.com"}
    ]
  }
}

Response (201 Created):
{
  "jobId": "550e8400-e29b-41d4-a716-446655440000"
}
```

### 3. Get Job Status
```
GET /jobs/{jobId}

Response (200 OK):
{
  "id": "550e8400-e29b-41d4-a716-446655440000",
  "type": "CSV_EXPORT",
  "status": "completed",
  "priority": "default",
  "attempts": 1,
  "result": {
    "filePath": "/usr/src/app/output/550e8400-e29b-41d4-a716-446655440000.csv",
    "recordCount": 2
  },
  "error": null,
  "createdAt": "2026-01-30T10:00:00.000Z",
  "updatedAt": "2026-01-30T10:00:05.000Z"
}

Response (404 Not Found):
{
  "error": "Job not found"
}
```

## Job Types

### CSV_EXPORT

Converts JSON data array into CSV format and saves to the output volume.

**Payload:**
```json
{
  "data": [
    {"id": 1, "name": "Alice", "email": "alice@example.com"},
    {"id": 2, "name": "Bob", "email": "bob@example.com"}
  ]
}
```

**Result:**
```json
{
  "filePath": "/usr/src/app/output/{jobId}.csv",
  "recordCount": 2
}
```

**Generated CSV:**
```
id,name,email
1,Alice,alice@example.com
2,Bob,bob@example.com
```

### EMAIL_SEND

Sends an email using the configured SMTP server (MailHog in development).

**Payload:**
```json
{
  "to": "user@test.com",
  "subject": "Job Notification",
  "body": "Your job has been processed successfully."
}
```

**Result:**
```json
{
  "messageId": "<messageid@example.com>",
  "to": "user@test.com",
  "subject": "Job Notification"
}
```

## Testing

### Test CSV Export Job

```bash
curl -X POST http://localhost:3000/jobs \
  -H "Content-Type: application/json" \
  -d '{
    "type": "CSV_EXPORT",
    "priority": "default",
    "payload": {
      "data": [
        {"id": 1, "name": "Alice", "email": "alice@example.com"},
        {"id": 2, "name": "Bob", "email": "bob@example.com"}
      ]
    }
  }'

# Returns: {"jobId": "xxxxx"}

# Check status
curl http://localhost:3000/jobs/xxxxx
```

### Test Email Job

```bash
curl -X POST http://localhost:3000/jobs \
  -H "Content-Type: application/json" \
  -d '{
    "type": "EMAIL_SEND",
    "priority": "high",
    "payload": {
      "to": "test@example.com",
      "subject": "Test Email",
      "body": "This is a test email."
    }
  }'

# View email in MailHog UI: http://localhost:8025
```

### Test Priority Queue

```bash
# Create 5 default priority jobs
for i in {1..5}; do
  curl -X POST http://localhost:3000/jobs \
    -H "Content-Type: application/json" \
    -d "{\"type\": \"CSV_EXPORT\", \"priority\": \"default\", \"payload\": {\"data\": [{\"id\": $i, \"name\": \"User$i\"}]}}"
done

# Create 1 high priority job
curl -X POST http://localhost:3000/jobs \
  -H "Content-Type: application/json" \
  -d '{"type": "CSV_EXPORT", "priority": "high", "payload": {"data": [{"id": 99, "name": "VIP User"}]}}'

# The high priority job should be processed first
# Check worker logs to confirm
```

### View Generated CSV Files

```bash
# On the host machine
ls ./output/

# View CSV content
cat ./output/{jobId}.csv
```

### View Emails in MailHog

Open browser: http://localhost:8025

## Database Schema

### jobs Table

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| id | UUID | PRIMARY KEY | Unique job identifier |
| type | VARCHAR(255) | NOT NULL | Job type (CSV_EXPORT, EMAIL_SEND) |
| status | VARCHAR(50) | NOT NULL | Job status (pending, processing, completed, failed) |
| priority | VARCHAR(50) | NOT NULL | Priority level (default, high) |
| payload | JSONB | NOT NULL | Job input data |
| result | JSONB | NULL | Job output data |
| error | TEXT | NULL | Error message if failed |
| attempts | INTEGER | NOT NULL | Number of execution attempts |
| created_at | TIMESTAMPTZ | NOT NULL | Creation timestamp |
| updated_at | TIMESTAMPTZ | NOT NULL | Last update timestamp |

## Job Lifecycle

### Successful Job
```
pending → processing → completed
```

### Failed Job (with retries)
```
pending → processing → failed (attempt 1)
   ↓ (retried automatically)
pending → processing → failed (attempt 2)
   ↓ (retried automatically)
pending → processing → failed (attempt 3)
   ↓ (no more retries)
failed (permanently)
```

## Configuration

All configuration is managed through environment variables in the `.env` file:

- **API_PORT**: Port on which the API server listens (default: 3000)
- **DATABASE_URL**: PostgreSQL connection string
- **REDIS_URL**: Redis connection URL
- **MAIL_HOST**: SMTP server hostname (default: mailhog)
- **MAIL_PORT**: SMTP server port (default: 1025)
- **MAIL_FROM**: Sender email address

## Logs and Monitoring

### API Server Logs
```bash
docker-compose logs app
```

### Worker Logs
```bash
docker-compose logs worker
```

### Database Logs
```bash
docker-compose logs db
```

### View All Logs
```bash
docker-compose logs -f
```

## Troubleshooting

### Jobs Stuck in "processing" Status
- Check worker logs: `docker-compose logs worker`
- Ensure worker service is running: `docker-compose ps`
- Check Redis connection: `docker-compose logs redis`

### Database Connection Errors
- Verify DATABASE_URL is correct in .env
- Check PostgreSQL is healthy: `docker-compose ps db`
- View database logs: `docker-compose logs db`

### Emails Not Sending
- Verify MailHog is running: `docker-compose ps mailhog`
- Check mail host settings in .env
- View MailHog UI: http://localhost:8025

### CSV Files Not Generated
- Check ./output directory exists and is writable
- Verify volume mount in docker-compose.yml
- Check worker logs for errors

## Development

### Local Development Setup

```bash
# Install dependencies
npm install

# For local testing without Docker:
# 1. Start PostgreSQL and Redis separately
# 2. Update .env with local connection strings
# 3. Run migrations

# Start API server
npm run dev

# In another terminal, start worker
npm run dev:worker
```

## Performance Considerations

- **Small Payloads**: Pass IDs instead of large data objects in job payload
- **Idempotent Jobs**: Design jobs to be safely retryable
- **Graceful Shutdown**: Workers complete current jobs before exiting
- **Structured Logging**: Includes jobId, jobType, and attemptNumber for debugging

## Deployment

1. Build Docker images: `docker-compose build`
2. Push to container registry
3. Deploy using Docker Compose or Kubernetes
4. Ensure PostgreSQL and Redis are properly configured for production
5. Set up monitoring and alerts for job processing

## File Structure

```
job-processing-system/
├── docker-compose.yml      # Service orchestration
├── Dockerfile              # Application container image
├── package.json            # Node.js dependencies
├── .env                    # Environment configuration
├── .env.example            # Example environment variables
├── README.md               # This file
├── src/
│   ├── server.js           # API server (Express)
│   └── worker.js           # Background worker (BullMQ)
├── seeds/
│   └── 01-init-jobs-table.sql  # Database initialization
└── output/                 # Generated files (CSV exports)
```

## License

MIT

## Contact

For issues or questions, please refer to the project repository.

---

**Built with:** Node.js, Express, PostgreSQL, Redis, BullMQ, Docker
