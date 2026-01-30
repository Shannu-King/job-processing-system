require('dotenv').config();
const express = require('express');
const { Pool } = require('pg');
const Redis = require('redis');
const { Queue } = require('bullmq');
const { v4: uuidv4 } = require('uuid');

const app = express();
const port = process.env.API_PORT || 3000;

// Middleware
app.use(express.json());

// Database connection pool
const pool = new Pool({
  connectionString: process.env.DATABASE_URL,
});

// Redis client
const redisClient = Redis.createClient({
  url: process.env.REDIS_URL,
});

redisClient.on('error', (err) => console.log('Redis Client Error', err));

// Job queues
const defaultQueue = new Queue('default', {
  connection: {
    url: process.env.REDIS_URL,
  },
});

const highPriorityQueue = new Queue('high_priority', {
  connection: {
    url: process.env.REDIS_URL,
  },
});

// Health check endpoint
app.get('/health', async (req, res) => {
  try {
    // Check database
    await pool.query('SELECT NOW()');
    res.status(200).json({ status: 'ok' });
  } catch (error) {
    console.error('Health check failed:', error);
    res.status(503).json({ status: 'error', message: error.message });
  }
});

// POST /jobs - Create and enqueue a new job
app.post('/jobs', async (req, res) => {
  try {
    const { type, priority = 'default', payload } = req.body;

    // Validate input
    if (!type || !payload) {
      return res.status(400).json({
        error: 'Missing required fields: type and payload',
      });
    }

    // Generate job ID
    const jobId = uuidv4();

    // Insert job into database
    const result = await pool.query(
      `INSERT INTO jobs (id, type, status, priority, payload, attempts)
       VALUES ($1, $2, $3, $4, $5, $6)
       RETURNING id`,
      [jobId, type, 'pending', priority, JSON.stringify(payload), 0]
    );

    // Add to appropriate queue
    const queue = priority === 'high' ? highPriorityQueue : defaultQueue;
    await queue.add(type, { jobId, ...payload }, {
      jobId: jobId,
      attempts: 3,
      backoff: {
        type: 'exponential',
        delay: 2000,
      },
    });

    res.status(201).json({ jobId: result.rows[0].id });
  } catch (error) {
    console.error('Error creating job:', error);
    res.status(500).json({ error: error.message });
  }
});

// GET /jobs/:id - Get job status and details
app.get('/jobs/:id', async (req, res) => {
  try {
    const { id } = req.params;

    const result = await pool.query(
      `SELECT id, type, status, priority, attempts, result, error, created_at, updated_at
       FROM jobs WHERE id = $1`,
      [id]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({ error: 'Job not found' });
    }

    const job = result.rows[0];
    res.json({
      id: job.id,
      type: job.type,
      status: job.status,
      priority: job.priority,
      attempts: job.attempts,
      result: job.result,
      error: job.error,
      createdAt: job.created_at.toISOString(),
      updatedAt: job.updated_at.toISOString(),
    });
  } catch (error) {
    console.error('Error fetching job:', error);
    res.status(500).json({ error: error.message });
  }
});

// Start server
const server = app.listen(port, async () => {
  console.log(`Job API Server running on port ${port}`);

  // Wait for Redis connection
  try {
    await redisClient.connect();
    console.log('Connected to Redis');
  } catch (error) {
    console.error('Redis connection error:', error);
  }
});

// Graceful shutdown
process.on('SIGTERM', async () => {
  console.log('SIGTERM received, shutting down gracefully');
  server.close(async () => {
    await pool.end();
    await redisClient.quit();
    process.exit(0);
  });
});

module.exports = { pool, defaultQueue, highPriorityQueue };
