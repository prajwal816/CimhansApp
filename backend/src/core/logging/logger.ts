import { ConsoleLogger, type LogLevel } from '@nestjs/common';
import { type AppConfig } from '../config/env';

const LEVELS: Readonly<Record<AppConfig['LOG_LEVEL'], LogLevel[]>> = {
  debug: ['fatal', 'error', 'warn', 'log', 'debug', 'verbose'],
  info: ['fatal', 'error', 'warn', 'log'],
  warn: ['fatal', 'error', 'warn'],
  error: ['fatal', 'error'],
};

/** JSON lines everywhere except local development (readable output). */
export function createLogger(config: AppConfig): ConsoleLogger {
  const json = (config.LOG_FORMAT ?? (config.APP_ENV === 'local' ? 'pretty' : 'json')) === 'json';
  return new ConsoleLogger({ json, colors: !json, logLevels: LEVELS[config.LOG_LEVEL] });
}
