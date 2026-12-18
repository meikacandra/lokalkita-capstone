/**
 * Standard JSON response helpers aligned with 03_LokalKita_API_Contract.md.
 */

export function sendSuccess(res, data, statusCode = 200) {
  return res.status(statusCode).json({
    success: true,
    data,
  });
}

export function sendPaginated(res, data, meta, statusCode = 200) {
  return res.status(statusCode).json({
    success: true,
    data,
    meta,
  });
}

export function sendError(
  res,
  { statusCode = 500, code = 'INTERNAL_ERROR', message, details = [], extra = null }
) {
  const errorPayload = {
    code,
    message,
    details: Array.isArray(details) ? details : [],
  };
  if (extra && typeof extra === 'object') {
    Object.assign(errorPayload, extra);
  }
  return res.status(statusCode).json({
    success: false,
    error: errorPayload,
  });
}
