# Quick Start Guide - Job Processing System

## Prerequisites
- Docker installed
- Docker Compose installed
- 5-10 minutes to complete startup

## Step 1: Start the System

```bash
cd job-processing-system
docker-compose up --build
```

Wait for all services to show "healthy" status. You should see:
- ✓ postgres_1
- ✓ redis_1
- ✓ mailhog_1
- ✓ app_1
- ✓ worker_1

## Step 2: Verify API is Running

```bash
# Linux/Mac
curl http://localhost:3000/health

# Windows PowerShell
Invoke-WebRequest http://localhost:3000/health
```

Should return: `{"status":"ok"}`

## Step 3: Create a Job

### CSV Export Job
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
```

Response:
```json
{"jobId": "550e8400-e29b-41d4-a716-446655440000"}
```

### Email Job
```bash
curl -X POST http://localhost:3000/jobs \
  -H "Content-Type: application/json" \
  -d '{
    "type": "EMAIL_SEND",
    "payload": {
      "to": "test@example.com",
      "subject": "Hello",
      "body": "This is a test email"
    }
  }'
```

## Step 4: Check Job Status

```bash
curl http://localhost:3000/jobs/{jobId}
```

Should show status progression:
- "status": "pending" → "processing" → "completed"

## Step 5: View Results

### CSV Files
```bash
# Files appear in ./output/ directory
ls ./output/
cat ./output/{jobId}.csv
```

### Emails
Open browser: http://localhost:8025

## Quick Test Script

### Linux/Mac
```bash
bash test-jobs.sh
```

### Windows PowerShell
```powershell
.\test-jobs.ps1
```

## Common Commands

### View Logs
```bash
# All services
docker-compose logs -f

# Specific service
docker-compose logs -f worker
docker-compose logs -f app
docker-compose logs -f db
```

### Stop Services
```bash
docker-compose down
```

### Stop and Remove Data
```bash
docker-compose down -v
```

### Rebuild and Restart
```bash
docker-compose up --build --force-recreate
```

### View Database
```bash
docker-compose exec db psql -U user -d jobs_db

# Then in psql:
\dt  # List tables
SELECT * FROM jobs;  # View all jobs
```

## Troubleshooting

### API Not Responding
- Check if Docker containers are running: `docker-compose ps`
- Check API logs: `docker-compose logs app`
- Ensure port 3000 is not in use

### Worker Not Processing Jobs
- Check worker logs: `docker-compose logs worker`
- Verify Redis connection: `docker-compose logs redis`
- Restart worker: `docker-compose restart worker`

### Database Connection Error
- Check DB logs: `docker-compose logs db`
- Verify DATABASE_URL in .env
- Ensure .env variables match docker-compose.yml

### MailHog Not Showing Emails
- Check MailHog UI: http://localhost:8025
- Verify MAIL_HOST and MAIL_PORT in .env
- Check worker logs for email sending errors

### CSV Files Not Generated
- Check ./output directory exists
- Check worker logs for CSV_EXPORT errors
- Verify data array is valid JSON in payload

## Performance Tips

1. For bulk jobs, create multiple worker containers:
   ```bash
   docker-compose up --scale worker=3
   ```

2. Monitor Redis queue:
   ```bash
   docker-compose exec redis redis-cli
   > LLEN default
   > LLEN high_priority
   ```

3. Monitor database:
   ```bash
   docker-compose exec db psql -U user -d jobs_db -c \
     "SELECT status, COUNT(*) FROM jobs GROUP BY status;"
   ```

## Next Steps

- Read [README.md](README.md) for full documentation
- Check [SUBMISSION_CHECKLIST.md](SUBMISSION_CHECKLIST.md) for requirements verification
- Review source code in [src/](src/) directory
- Customize job handlers for your use case

---

**All 12 core requirements implemented. Ready for submission!**
