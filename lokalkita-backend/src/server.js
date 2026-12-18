import { sanitizeErrorMessage } from '../database/config/db_env.js';
import { createApp } from './app.js';
import {
  checkDatabaseReadiness,
  closeDatabasePool,
  createDatabasePool,
} from './config/database.js';
import { loadRuntimeEnv } from './config/env.js';

const SHUTDOWN_TIMEOUT_MS = 10000;

async function startServer() {
  let config;
  try {
    config = loadRuntimeEnv({ requireDatabase: true, requireJwt: true });
  } catch (err) {
    console.error(`[STARTUP_CONFIG_ERROR] ${sanitizeErrorMessage(err)}`);
    process.exit(1);
  }

  const pool = createDatabasePool(config.database, { max: config.dbPoolMax });
  const app = createApp({
    corsOrigins: config.corsOrigins,
    rateLimitConfig: config.rateLimit,
    authRateLimitConfig: config.authRateLimit,
    trustProxy: config.trustProxy,
    skipHealthRateLimit: config.skipHealthRateLimit,
    checkReadiness: () => checkDatabaseReadiness(pool),
    pool,
    jwtConfig: config.jwt,
    bcryptRounds: config.bcryptRounds,
  });

  const server = app.listen(config.port, config.host, () => {
    const displayHost = config.host === '0.0.0.0' ? 'localhost' : config.host;
    console.log(
      `[LokalKita API] Running in ${config.nodeEnv} mode at http://${displayHost}:${config.port}/api/v1`
    );
    console.log(
      `[LokalKita API] Runtime DB role configured (${config.database.envVarName}, TLS strict=${Boolean(config.database.ssl)}, poolMax=${config.dbPoolMax})`
    );
    console.log(
      `[LokalKita API] Security enabled (JWT HS256, expiresIn=${config.jwt.expiresIn}, trustProxy=${config.trustProxy}, CORS allowlist=${config.corsOrigins.length})`
    );
  });

  server.on('error', async (err) => {
    console.error(`[SERVER_LISTEN_ERROR] ${sanitizeErrorMessage(err)}`);
    await closeDatabasePool(pool).catch(() => {});
    process.exit(1);
  });

  let isShuttingDown = false;
  const shutdown = (signal) => {
    if (isShuttingDown) {
      return;
    }
    isShuttingDown = true;
    console.log(`\n[LokalKita API] Received ${signal}. Closing HTTP server and DB pool...`);

    const forceExitTimer = setTimeout(() => {
      console.error('[LokalKita API] Graceful shutdown timed out. Forcing exit.');
      process.exit(1);
    }, SHUTDOWN_TIMEOUT_MS);
    if (typeof forceExitTimer.unref === 'function') {
      forceExitTimer.unref();
    }

    server.close(async (closeErr) => {
      try {
        await closeDatabasePool(pool);
        clearTimeout(forceExitTimer);
        if (closeErr) {
          console.error(`[SHUTDOWN_ERROR] ${sanitizeErrorMessage(closeErr)}`);
          process.exit(1);
        }
        console.log('[LokalKita API] Shutdown complete.');
        process.exit(0);
      } catch (poolErr) {
        clearTimeout(forceExitTimer);
        console.error(`[POOL_CLOSE_ERROR] ${sanitizeErrorMessage(poolErr)}`);
        process.exit(1);
      }
    });
  };

  process.once('SIGINT', () => shutdown('SIGINT'));
  process.once('SIGTERM', () => shutdown('SIGTERM'));
}

startServer();
