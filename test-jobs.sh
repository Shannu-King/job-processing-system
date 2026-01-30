#!/bin/bash

# Test script for Job Processing System

echo "=========================================="
echo "Job Processing System - Test Script"
echo "=========================================="
echo ""

API_URL="http://localhost:3000"

# Function to wait for API to be ready
wait_for_api() {
  echo "Waiting for API to be ready..."
  for i in {1..30}; do
    if curl -s "$API_URL/health" > /dev/null 2>&1; then
      echo "API is ready!"
      return 0
    fi
    echo "Attempt $i/30... waiting for API"
    sleep 1
  done
  echo "API failed to start"
  return 1
}

# Test 1: Health Check
echo "Test 1: Health Check"
echo "-------------------"
response=$(curl -s "$API_URL/health")
echo "Response: $response"
echo ""

# Test 2: Create CSV_EXPORT Job
echo "Test 2: Create CSV_EXPORT Job"
echo "-----------------------------"
csv_response=$(curl -s -X POST "$API_URL/jobs" \
  -H "Content-Type: application/json" \
  -d '{
    "type": "CSV_EXPORT",
    "priority": "default",
    "payload": {
      "data": [
        {"id": 1, "name": "Alice", "email": "alice@example.com"},
        {"id": 2, "name": "Bob", "email": "bob@example.com"},
        {"id": 3, "name": "Charlie", "email": "charlie@example.com"}
      ]
    }
  }')

echo "Response: $csv_response"
csv_job_id=$(echo $csv_response | grep -o '"jobId":"[^"]*' | cut -d'"' -f4)
echo "Job ID: $csv_job_id"
echo ""

# Test 3: Create EMAIL_SEND Job
echo "Test 3: Create EMAIL_SEND Job"
echo "-----------------------------"
email_response=$(curl -s -X POST "$API_URL/jobs" \
  -H "Content-Type: application/json" \
  -d '{
    "type": "EMAIL_SEND",
    "priority": "default",
    "payload": {
      "to": "test@example.com",
      "subject": "Test Email",
      "body": "This is a test email from the job processing system."
    }
  }')

echo "Response: $email_response"
email_job_id=$(echo $email_response | grep -o '"jobId":"[^"]*' | cut -d'"' -f4)
echo "Job ID: $email_job_id"
echo ""

# Test 4: Check Job Status
echo "Test 4: Check Job Status (CSV)"
echo "------------------------------"
sleep 2
csv_status=$(curl -s "$API_URL/jobs/$csv_job_id")
echo "Response: $csv_status"
echo ""

echo "Test 5: Check Job Status (Email)"
echo "-------------------------------"
email_status=$(curl -s "$API_URL/jobs/$email_job_id")
echo "Response: $email_status"
echo ""

# Test 6: Test Priority Queue
echo "Test 6: Create High Priority Job"
echo "--------------------------------"
priority_response=$(curl -s -X POST "$API_URL/jobs" \
  -H "Content-Type: application/json" \
  -d '{
    "type": "CSV_EXPORT",
    "priority": "high",
    "payload": {
      "data": [
        {"id": 99, "name": "VIP User", "email": "vip@example.com"}
      ]
    }
  }')

echo "Response: $priority_response"
priority_job_id=$(echo $priority_response | grep -o '"jobId":"[^"]*' | cut -d'"' -f4)
echo "Job ID: $priority_job_id"
echo ""

# Test 7: Check non-existent job
echo "Test 7: Check Non-Existent Job (404)"
echo "-----------------------------------"
notfound_response=$(curl -s "$API_URL/jobs/00000000-0000-0000-0000-000000000000")
echo "Response: $notfound_response"
echo ""

echo "=========================================="
echo "Tests Complete!"
echo "=========================================="
echo ""
echo "Check:"
echo "1. ./output/ directory for generated CSV files"
echo "2. http://localhost:8025 for emails in MailHog"
echo "3. Docker logs: docker-compose logs worker"
echo ""
