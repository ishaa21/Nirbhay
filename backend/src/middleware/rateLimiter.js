/**
 * Reusable in-memory sliding-window rate limiter middleware.
 */
function createRateLimiter({ windowMs = 60 * 1000, maxRequests = 60, message = 'Too many requests. Please try again later.' } = {}) {
  const buckets = new Map();

  return (req, res, next) => {
    const ip = req.ip || req.socket?.remoteAddress || 'unknown';
    const now = Date.now();
    const entry = buckets.get(ip);

    if (!entry || now - entry.windowStart > windowMs) {
      buckets.set(ip, { windowStart: now, count: 1 });
      return next();
    }

    entry.count += 1;
    if (entry.count > maxRequests) {
      res.setHeader('Retry-After', String(Math.ceil(windowMs / 1000)));
      return res.status(429).json({ message });
    }

    return next();
  };
}

module.exports = { createRateLimiter };
