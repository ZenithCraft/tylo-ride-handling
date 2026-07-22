import 'reflect-metadata';
import { Logger } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';

import { AppModule } from './app.module';
import { configureApp } from './bootstrap';
import { loadConfiguration } from './config/configuration';

async function bootstrap() {
  const config = loadConfiguration();
  const app = await NestFactory.create(AppModule);

  configureApp(app, config);
  app.enableShutdownHooks();

  if (!config.isProduction) {
    const doc = SwaggerModule.createDocument(
      app,
      new DocumentBuilder()
        .setTitle('TYLO API — Phase 1')
        .setDescription('Driver pre-registration')
        .setVersion('1.0')
        .addBearerAuth()
        .build(),
    );
    SwaggerModule.setup(`${config.API_PREFIX}/docs`, app, doc);
  }

  await app.listen(config.PORT);
  new Logger('bootstrap').log(
    `API listening on :${config.PORT}/${config.API_PREFIX}/v1 [${config.NODE_ENV}]`,
  );
}

void bootstrap();
