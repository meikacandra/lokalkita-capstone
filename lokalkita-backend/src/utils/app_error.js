/**
 * Structured application error mapped cleanly to the standard API error envelope.
 */
export class AppError extends Error {
  constructor(statusCode, code, message, details = [], extra = null) {
    super(message);
    this.name = 'AppError';
    this.statusCode = statusCode;
    this.code = code;
    this.details = Array.isArray(details) ? details : [];
    this.extra = extra && typeof extra === 'object' ? extra : null;
  }
}
