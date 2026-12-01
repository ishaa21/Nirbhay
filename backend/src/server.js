require('dotenv').config();
const express = require('express');
const cors = require('cors');
const db = require('./config/db');
const authRoutes = require('./routes/authRoutes');
const userRoutes = require('./routes/userRoutes');
const contactRoutes = require('./routes/contactRoutes');
const sosRoutes = require('./routes/sosRoutes');
const timerRoutes = require('./routes/timerRoutes');
const journeyRoutes = require('./routes/journeyRoutes');
const nearbyRoutes = require('./routes/nearbyRoutes');
const communityRoutes = require('./routes/communityRoutes');
const { processExpiredTimers } = require('./controllers/timerController');

const path = require('path');
const app = express();
const PORT = process.env.PORT || 5000;

// Security headers & CORS
app.disable('x-powered-by');
app.use((req, res, next) => {
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('X-Frame-Options', 'DENY');
  res.setHeader('Referrer-Policy', 'no-referrer');
  next();
});

const allowedOrigins = (process.env.CORS_ORIGIN || '')
  .split(',')
  .map((s) => s.trim())
  .filter(Boolean);
app.use(
  cors({
    origin: (origin, callback) => {
      if (!origin || allowedOrigins.length === 0 || allowedOrigins.includes(origin)) {
        return callback(null, true);
      }
      return callback(new Error('Not allowed by CORS'));
    },
  })
);
app.use(express.json({ limit: '1mb' }));
app.use(express.urlencoded({ extended: true, limit: '1mb' }));

// Serve mobile-friendly live emergency tracking web application
app.get(['/track/:token', '/track/:token/'], (req, res) => {
  res.setHeader('X-Robots-Tag', 'noindex, nofollow');
  res.setHeader('Cache-Control', 'no-store');
  res.sendFile(path.join(__dirname, 'views', 'tracking.html'));
});

// API Routes
app.use('/api/auth', authRoutes);
app.use('/api/users', userRoutes);
app.use('/api/contacts', contactRoutes);
app.use('/api/sos', sosRoutes);
app.use('/api/timer', timerRoutes);
app.use('/api/journey', journeyRoutes);
app.use('/api/nearby', nearbyRoutes);
app.use('/api/nearby-services', nearbyRoutes);
app.use('/api/community', communityRoutes);


// Health Check Endpoint
app.get('/health', (req, res) => {
  res.status(200).json({
    status: 'UP',
    message: 'Nirbhay Women Safety Application Backend API is running smoothly.',
    timestamp: new Date().toISOString(),
  });
});

// Database Health Check Endpoint
app.get('/health/db', async (req, res) => {
  try {
    const result = await db.query('SELECT NOW()');
    res.status(200).json({
      status: 'UP',
      database: 'Connected',
      dbTimestamp: result.rows[0].now,
      message: 'PostgreSQL database connection pool is active.',
    });
  } catch (error) {
    console.error('Database connection test failed:', error.message);
    res.status(500).json({
      status: 'DOWN',
      database: 'Disconnected',
      error: error.message,
      hint: 'Ensure PostgreSQL is running and the "safety_app" database exists.',
    });
  }
});

// Start Server
app.listen(PORT, '0.0.0.0', () => {
  console.log(`Server is running on port ${PORT}`),
    console.log(`Local:    http://localhost:${PORT}/health`),
    console.log(`Network:  http://10.107.175.106:${PORT}/health`),
    console.log(`DB check: http://localhost:${PORT}/health/db`);

  // ── Safety Timer expiry cron ─────────────────────────────────
  // Runs immediately on startup to recover after server restart/downtime,
  // and periodically every 60 seconds. Uses an atomic DB claim (alert_fired flag)
  // to prevent duplicate alerts even if cron overlaps or server restarts.
  processExpiredTimers().catch((err) => {
    console.error('[TIMER CRON] Startup expiry check error:', err.message);
  });

  const TIMER_CRON_INTERVAL_MS = 60 * 1000;
  setInterval(async () => {
    try {
      await processExpiredTimers();
    } catch (err) {
      console.error('[TIMER CRON] Unhandled error:', err.message);
    }
  }, TIMER_CRON_INTERVAL_MS);
  console.log(`[TIMER CRON] Safety timer expiry check scheduled every ${TIMER_CRON_INTERVAL_MS / 1000}s.`);

  // ── Data retention cleanup (purge >30-day location breadcrumbs for ended sessions) ──
  const purgeOldLocationHistory = async () => {
    try {
      await db.query(
        `DELETE FROM journey_locations jl
         USING journeys j
         WHERE jl.journey_id = j.id
           AND j.status != 'ACTIVE'
           AND jl.recorded_at < NOW() - INTERVAL '30 days'`
      );
      await db.query(
        `DELETE FROM sos_location_updates slu
         USING sos_incidents si
         WHERE slu.sos_id = si.id
           AND si.status != 'ACTIVE'
           AND slu.recorded_at < NOW() - INTERVAL '30 days'`
      );
    } catch (err) {
      console.error('[RETENTION] Cleanup error:', err.message);
    }
  };
  purgeOldLocationHistory();
  setInterval(purgeOldLocationHistory, 24 * 60 * 60 * 1000);
});

module.exports = app;
