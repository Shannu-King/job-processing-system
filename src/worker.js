require('dotenv').config();
const { Pool } = require('pg');
const { Worker } = require('bullmq');
const fs = require('fs');
const path = require('path');
const { stringify } = require('csv-stringify/sync');
const nodemailer = require('nodemailer');

// Database connection pool
const pool = new Pool({
  connectionString: process.env.DATABASE_URL,
});

// Setup SMTP transporter for email
const transporter = nodemailer.createTransport({
  host: process.env.MAIL_HOST,
  port: parseInt(process.env.MAIL_PORT, 10),
  secure: false,
});

// Output directory for generated files
const outputDir = path.join(__dirname, '../output');

// Ensure output directory exists
if (!fs.existsSync(outputDir)) {
  fs.mkdirSync(outputDir, { recursive: true });
}

// Job handlers
const jobHandlers = {
  CSV_EXPORT: async (jobData) => {
    console.log('Processing CSV_EXPORT job:', jobData.jobId);
    
    const { jobId, data } = jobData;
    
    if (!data || !Array.isArray(data)) {
      throw new Error('CSV_EXPORT requires a data array in payload');
    }

    // Generate CSV from data
    const csv = stringify(data, { header: true });
    
    // Write CSV file
    const filename = `${jobId}.csv`;
    const filePath = path.join(outputDir, filename);
    
    fs.writeFileSync(filePath, csv);
    
    console.log(`CSV file created: ${filePath}`);
    
    return {
      filePath: `/usr/src/app/output/${filename}`,
      recordCount: data.length,
    };
  },

  EMAIL_SEND: async (jobData) => {
    console.log('Processing EMAIL_SEND job:', jobData.jobId);
    
    const { jobId, to, subject, body } = jobData;
    
    if (!to || !subject || !body) {
      throw new Error('EMAIL_SEND requires to, subject, and body in payload');
    }

    // Send email via SMTP
    const info = await transporter.sendMail({
      from: process.env.MAIL_FROM,
      to: to,
      subject: subject,
      text: body,
    });

    console.log(`Email sent: ${info.messageId}`);
    
    return {
      messageId: info.messageId,
      to: to,
      subject: subject,
    };
  },
};

// Helper function to process jobs
async function processJob(job) {
  try {
    const jobId = job.data.jobId;
    const jobType = job.name;

    // Update job status to processing
    await pool.query(
      `UPDATE jobs SET status = $1, attempts = attempts + 1 WHERE id = $2`,
      ['processing', jobId]
    );

    console.log(`Job ${jobId} status updated to processing`);

    // Get the handler for this job type
    const handler = jobHandlers[jobType];
    
    if (!handler) {
      throw new Error(`Unknown job type: ${jobType}`);
    }

    // Execute the job
    const result = await handler(job.data);

    // Update job to completed
    await pool.query(
      `UPDATE jobs SET status = $1, result = $2 WHERE id = $3`,
      ['completed', JSON.stringify(result), jobId]
    );

    console.log(`Job ${jobId} completed successfully`);
    return result;
  } catch (error) {
    console.error(`Error processing job ${job.data.jobId}:`, error);
    
    const jobId = job.data.jobId;
    const attempts = (job.attemptsMade || 0) + 1;

    if (attempts >= 3) {
      // Mark as failed after 3 attempts
      await pool.query(
        `UPDATE jobs SET status = $1, error = $2 WHERE id = $3`,
        ['failed', error.message, jobId]
      );
      console.log(`Job ${jobId} marked as failed after ${attempts} attempts`);
    } else {
      // Update attempts count - will be retried by BullMQ
      await pool.query(
        `UPDATE jobs SET attempts = $1 WHERE id = $2`,
        [attempts, jobId]
      );
      console.log(`Job ${jobId} will be retried. Attempts: ${attempts}/3`);
    }

    throw error;
  }
}

// Create workers for both queues
const workerOptions = {
  connection: {
    url: process.env.REDIS_URL,
  },
};

// Worker for high priority queue
const highPriorityWorker = new Worker('high_priority', processJob, workerOptions);

// Worker for default queue
const defaultWorker = new Worker('default', processJob, workerOptions);

// Error handlers
highPriorityWorker.on('error', (err) => {
  console.error('High priority worker error:', err);
});

defaultWorker.on('error', (err) => {
  console.error('Default worker error:', err);
});

highPriorityWorker.on('failed', (job, err) => {
  console.error(`Job ${job.id} failed:`, err.message);
});

defaultWorker.on('failed', (job, err) => {
  console.error(`Job ${job.id} failed:`, err.message);
});

// Start workers
console.log('Job Worker started');
console.log('Listening on high_priority and default queues');

// Graceful shutdown
process.on('SIGTERM', async () => {
  console.log('SIGTERM received, shutting down gracefully');
  await highPriorityWorker.close();
  await defaultWorker.close();
  await pool.end();
  process.exit(0);
});

process.on('SIGINT', async () => {
  console.log('SIGINT received, shutting down gracefully');
  await highPriorityWorker.close();
  await defaultWorker.close();
  await pool.end();
  process.exit(0);
});
