import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import {
  DeleteObjectsCommand,
  GetObjectCommand,
  ListObjectsV2Command,
  PutObjectCommand,
  S3Client,
} from '@aws-sdk/client-s3';
import { getSignedUrl } from '@aws-sdk/s3-request-presigner';
import { promises as fs } from 'node:fs';
import * as path from 'node:path';

import type { AppConfig } from '../../config/configuration';

/**
 * Object storage.
 *
 * Identity documents never transit the API — the client PUTs straight to S3
 * with a short-lived presigned URL. That keeps PII out of application logs and
 * off the container's disk, and keeps memory flat under concurrent uploads.
 */
@Injectable()
export class StorageService {
  private readonly logger = new Logger(StorageService.name);
  private readonly client: S3Client;
  private readonly bucket: string;
  private readonly isLocal: boolean;

  constructor(private readonly config: ConfigService<AppConfig, true>) {
    const endpoint = config.get('S3_ENDPOINT', { infer: true });

    this.isLocal = config.get('STORAGE_PROVIDER', { infer: true }) === 'local';
    this.bucket = config.get('S3_BUCKET', { infer: true });
    this.client = new S3Client({
      region: config.get('S3_REGION', { infer: true }),
      ...(endpoint ? { endpoint } : {}),
      forcePathStyle: config.get('S3_FORCE_PATH_STYLE', { infer: true }),
    });

    if (this.isLocal) {
      this.logger.warn('STORAGE_PROVIDER=local — uploads are written to disk, not S3');
    }
  }

  /** Root of the on-disk store when running without S3. */
  private get localRoot(): string {
    return path.resolve(this.config.get('LOCAL_STORAGE_DIR', { infer: true }));
  }

  private localPathFor(key: string): string {
    // Keys are built server-side from a UUID, but a traversal guard is cheap
    // insurance against anything that ever reaches this from user input.
    const safe = key.replace(/\.\./g, '').replace(/^[/\\]+/, '');
    return path.join(this.localRoot, safe);
  }

  async writeLocal(key: string, body: Buffer): Promise<void> {
    const target = this.localPathFor(key);
    await fs.mkdir(path.dirname(target), { recursive: true });
    await fs.writeFile(target, body);
  }

  async readLocal(key: string): Promise<Buffer> {
    return fs.readFile(this.localPathFor(key));
  }

  /** `preregistrations/<accountId>/<type>/<uuid>.<ext>` */
  buildKey(accountId: string, type: string, id: string, mimeType: string): string {
    const ext =
      { 'image/jpeg': 'jpg', 'image/png': 'png', 'application/pdf': 'pdf' }[mimeType] ??
      'bin';
    return `preregistrations/${accountId}/${type}/${id}.${ext}`;
  }

  async presignPut(
    key: string,
    contentType: string,
    contentLength: number,
  ): Promise<{ url: string; expiresAt: Date }> {
    const ttl = this.config.get('PRESIGN_TTL_SECONDS', { infer: true });

    // Local mode points the client back at this API. Same three-step flow as
    // S3 from the app's perspective, so the client code is identical.
    if (this.isLocal) {
      const base = this.config.get('PUBLIC_BASE_URL', { infer: true });
      return {
        url: `${base}/api/v1/dev-storage/${encodeURIComponent(key)}`,
        expiresAt: new Date(Date.now() + ttl * 1000),
      };
    }

    const url = await getSignedUrl(
      this.client,
      new PutObjectCommand({
        Bucket: this.bucket,
        Key: key,
        ContentType: contentType,
        // Pinning length into the signature stops a client presigning a 2MB
        // upload and then streaming 2GB into the bucket.
        ContentLength: contentLength,
        ServerSideEncryption: 'AES256',
      }),
      { expiresIn: ttl, signableHeaders: new Set(['content-type', 'content-length']) },
    );

    return { url, expiresAt: new Date(Date.now() + ttl * 1000) };
  }

  presignGet(key: string, ttlSeconds = 300): Promise<string> {
    if (this.isLocal) {
      const base = this.config.get('PUBLIC_BASE_URL', { infer: true });
      return Promise.resolve(`${base}/api/v1/dev-storage/${encodeURIComponent(key)}`);
    }

    return getSignedUrl(
      this.client,
      new GetObjectCommand({ Bucket: this.bucket, Key: key }),
      { expiresIn: ttlSeconds },
    );
  }

  /** Used by the purge job — documents must not outlive the account. */
  async deletePrefix(prefix: string): Promise<number> {
    if (this.isLocal) {
      await fs.rm(this.localPathFor(prefix), { recursive: true, force: true });
      return 0;
    }

    let deleted = 0;
    let token: string | undefined;

    do {
      const listed = await this.client.send(
        new ListObjectsV2Command({
          Bucket: this.bucket,
          Prefix: prefix,
          ContinuationToken: token,
        }),
      );

      const objects = (listed.Contents ?? []).map((o) => ({ Key: o.Key as string }));
      if (objects.length) {
        await this.client.send(
          new DeleteObjectsCommand({
            Bucket: this.bucket,
            Delete: { Objects: objects },
          }),
        );
        deleted += objects.length;
      }

      token = listed.IsTruncated ? listed.NextContinuationToken : undefined;
    } while (token);

    return deleted;
  }
}
