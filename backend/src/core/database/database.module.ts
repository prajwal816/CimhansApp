import {
  type DynamicModule,
  Global,
  Inject,
  Injectable,
  Module,
  type OnApplicationShutdown,
} from '@nestjs/common';
import { APP_CONFIG } from '../config/config.module';
import { type AppConfig } from '../config/env';
import { DATABASE, type Database, openDatabase } from './database';
import { UnitOfWork } from './unit-of-work';

export { DATABASE };

@Injectable()
class DatabaseLifecycle implements OnApplicationShutdown {
  constructor(@Inject(DATABASE) private readonly db: Database) {}

  async onApplicationShutdown(): Promise<void> {
    await this.db.close();
  }
}

@Global()
@Module({})
export class DatabaseModule {
  static forRoot(): DynamicModule {
    return {
      module: DatabaseModule,
      providers: [
        {
          provide: DATABASE,
          inject: [APP_CONFIG],
          useFactory: (config: AppConfig) =>
            openDatabase(config.DATABASE_URL, { poolMax: config.DATABASE_POOL_MAX }),
        },
        DatabaseLifecycle,
        UnitOfWork,
      ],
      exports: [DATABASE, UnitOfWork],
    };
  }
}
