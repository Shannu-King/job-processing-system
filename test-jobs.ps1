# Test script for Job Processing System (Windows PowerShell)

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Job Processing System - Test Script" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

$API_URL = "http://localhost:3000"

# Function to wait for API to be ready
function Wait-ForAPI {
    Write-Host "Waiting for API to be ready..." -ForegroundColor Yellow
    for ($i = 1; $i -le 30; $i++) {
        try {
            $response = Invoke-WebRequest -Uri "$API_URL/health" -UseBasicParsing -ErrorAction Stop
            Write-Host "API is ready!" -ForegroundColor Green
            return $true
        } catch {
            Write-Host "Attempt $i/30... waiting for API" -ForegroundColor Gray
            Start-Sleep -Seconds 1
        }
    }
    Write-Host "API failed to start" -ForegroundColor Red
    return $false
}

# Wait for API
if (-not (Wait-ForAPI)) {
    exit 1
}

Write-Host ""

# Test 1: Health Check
Write-Host "Test 1: Health Check" -ForegroundColor Yellow
Write-Host "-------------------"
try {
    $response = Invoke-WebRequest -Uri "$API_URL/health" -UseBasicParsing
    Write-Host "Response: $($response.Content)" -ForegroundColor Green
} catch {
    Write-Host "Error: $_" -ForegroundColor Red
}
Write-Host ""

# Test 2: Create CSV_EXPORT Job
Write-Host "Test 2: Create CSV_EXPORT Job" -ForegroundColor Yellow
Write-Host "-----------------------------"
$csvPayload = @{
    type = "CSV_EXPORT"
    priority = "default"
    payload = @{
        data = @(
            @{id = 1; name = "Alice"; email = "alice@example.com"},
            @{id = 2; name = "Bob"; email = "bob@example.com"},
            @{id = 3; name = "Charlie"; email = "charlie@example.com"}
        )
    }
} | ConvertTo-Json -Depth 10

try {
    $csvResponse = Invoke-WebRequest -Uri "$API_URL/jobs" -Method POST `
        -ContentType "application/json" `
        -Body $csvPayload `
        -UseBasicParsing
    $csvContent = $csvResponse.Content | ConvertFrom-Json
    Write-Host "Response: $($csvResponse.Content)" -ForegroundColor Green
    $csvJobId = $csvContent.jobId
    Write-Host "Job ID: $csvJobId" -ForegroundColor Green
} catch {
    Write-Host "Error: $_" -ForegroundColor Red
}
Write-Host ""

# Test 3: Create EMAIL_SEND Job
Write-Host "Test 3: Create EMAIL_SEND Job" -ForegroundColor Yellow
Write-Host "-----------------------------"
$emailPayload = @{
    type = "EMAIL_SEND"
    priority = "default"
    payload = @{
        to = "test@example.com"
        subject = "Test Email"
        body = "This is a test email from the job processing system."
    }
} | ConvertTo-Json -Depth 10

try {
    $emailResponse = Invoke-WebRequest -Uri "$API_URL/jobs" -Method POST `
        -ContentType "application/json" `
        -Body $emailPayload `
        -UseBasicParsing
    $emailContent = $emailResponse.Content | ConvertFrom-Json
    Write-Host "Response: $($emailResponse.Content)" -ForegroundColor Green
    $emailJobId = $emailContent.jobId
    Write-Host "Job ID: $emailJobId" -ForegroundColor Green
} catch {
    Write-Host "Error: $_" -ForegroundColor Red
}
Write-Host ""

# Test 4: Check Job Status (CSV)
Write-Host "Test 4: Check Job Status (CSV)" -ForegroundColor Yellow
Write-Host "------------------------------"
Start-Sleep -Seconds 2
try {
    $csvStatusResponse = Invoke-WebRequest -Uri "$API_URL/jobs/$csvJobId" -UseBasicParsing
    Write-Host "Response: $($csvStatusResponse.Content)" -ForegroundColor Green
} catch {
    Write-Host "Error: $_" -ForegroundColor Red
}
Write-Host ""

# Test 5: Check Job Status (Email)
Write-Host "Test 5: Check Job Status (Email)" -ForegroundColor Yellow
Write-Host "-------------------------------"
try {
    $emailStatusResponse = Invoke-WebRequest -Uri "$API_URL/jobs/$emailJobId" -UseBasicParsing
    Write-Host "Response: $($emailStatusResponse.Content)" -ForegroundColor Green
} catch {
    Write-Host "Error: $_" -ForegroundColor Red
}
Write-Host ""

# Test 6: Create High Priority Job
Write-Host "Test 6: Create High Priority Job" -ForegroundColor Yellow
Write-Host "--------------------------------"
$priorityPayload = @{
    type = "CSV_EXPORT"
    priority = "high"
    payload = @{
        data = @(
            @{id = 99; name = "VIP User"; email = "vip@example.com"}
        )
    }
} | ConvertTo-Json -Depth 10

try {
    $priorityResponse = Invoke-WebRequest -Uri "$API_URL/jobs" -Method POST `
        -ContentType "application/json" `
        -Body $priorityPayload `
        -UseBasicParsing
    $priorityContent = $priorityResponse.Content | ConvertFrom-Json
    Write-Host "Response: $($priorityResponse.Content)" -ForegroundColor Green
    $priorityJobId = $priorityContent.jobId
    Write-Host "Job ID: $priorityJobId" -ForegroundColor Green
} catch {
    Write-Host "Error: $_" -ForegroundColor Red
}
Write-Host ""

# Test 7: Check non-existent job
Write-Host "Test 7: Check Non-Existent Job (404)" -ForegroundColor Yellow
Write-Host "-----------------------------------"
try {
    $notfoundResponse = Invoke-WebRequest -Uri "$API_URL/jobs/00000000-0000-0000-0000-000000000000" -UseBasicParsing -ErrorAction Stop
    Write-Host "Response: $($notfoundResponse.Content)" -ForegroundColor Yellow
} catch {
    if ($_.Exception.Response.StatusCode -eq 404) {
        Write-Host "Got expected 404 response" -ForegroundColor Green
    } else {
        Write-Host "Error: $_" -ForegroundColor Red
    }
}
Write-Host ""

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Tests Complete!" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Check:" -ForegroundColor Yellow
Write-Host "1. ./output/ directory for generated CSV files" -ForegroundColor White
Write-Host "2. http://localhost:8025 for emails in MailHog" -ForegroundColor White
Write-Host "3. Docker logs: docker-compose logs worker" -ForegroundColor White
Write-Host ""
