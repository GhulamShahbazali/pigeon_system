import { Module } from '@nestjs/common';
import { LoggerModule } from 'nestjs-pino';
import { randomUUID } from 'crypto';
import type { IncomingMessage, ServerResponse } from 'http';

/** `GET /v1/posts → 403 · forbidden: Not allowed · user 1b2c…` */
export function requestLine(req: IncomingMessage, res: ServerResponse): string {
  const { originalUrl, failure, user } = req as any;
  return [
    `${req.method} ${originalUrl ?? req.url} → ${res.statusCode}`,
    failure,
    user?.id && `user ${user.id}`,
  ]
    .filter(Boolean)
    .join(' · ');
}

/**
 * Structured JSON logging (pino) with a correlation id per request.
 * Reuses an incoming `X-Request-Id` (set by the edge/LB) or generates one, echoes
 * it back on the response, and stamps it on `req.id` + `req.requestId` so the
 * exception filter puts the SAME id in the error envelope. Auth/cookie headers
 * are redacted. JSON everywhere (ship to Datadog/CloudWatch/Loki as-is).
 */
@Module({
  imports: [
    LoggerModule.forRoot({
      pinoHttp: {
        level: process.env.LOG_LEVEL ?? 'info',
        genReqId: (req: IncomingMessage, res: ServerResponse) => {
          const incoming = req.headers['x-request-id'];
          const id = (Array.isArray(incoming) ? incoming[0] : incoming) || randomUUID();
          res.setHeader('X-Request-Id', id);
          (req as any).requestId = id;
          return id;
        },
        customProps: (req: any) => ({ requestId: req.id }),
        redact: {
          paths: ['req.headers.authorization', 'req.headers.cookie', 'req.headers["x-api-key"]'],
          remove: true,
        },
        // Health probes are noise — don't log them at info.
        autoLogging: {
          ignore: (req: IncomingMessage) => (req.url ?? '').startsWith('/v1/health'),
        },
        customLogLevel: (_req, res, err) => {
          if (err || res.statusCode >= 500) return 'error';
          if (res.statusCode >= 400) return 'warn';
          return 'info';
        },
        // One readable line per request; the reason comes from the exception filter.
        customSuccessMessage: requestLine,
        customErrorMessage: (req, res, err) => requestLine(req, res) || err.message,
        // The full header dump buried everything else.
        serializers: {
          req: (req: { id: string; method: string; url: string }) => ({
            id: req.id,
            method: req.method,
            url: req.url,
          }),
          res: (res: { statusCode: number }) => ({ statusCode: res.statusCode }),
        },
      },
    }),
  ],
})
export class LoggingModule {}
