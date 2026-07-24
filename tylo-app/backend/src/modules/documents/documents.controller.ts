import { Body, Controller, Get, HttpCode, HttpStatus, Param, Post } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiProperty, ApiTags } from '@nestjs/swagger';
import { DocumentType } from '@prisma/client';
import { IsEnum, IsInt, IsString, Min } from 'class-validator';

import { DocumentsService } from './documents.service';
import {
  CurrentUser,
  type AuthenticatedUser,
} from '../auth/decorators/current-user.decorator';

class UploadUrlDto {
  @ApiProperty({ example: 'image/jpeg' })
  @IsString()
  mimeType!: string;

  @ApiProperty({ example: 1048576 })
  @IsInt()
  @Min(1)
  sizeBytes!: number;
}

class DocumentTypeParam {
  @IsEnum(DocumentType)
  type!: DocumentType;
}

@ApiTags('documents')
@ApiBearerAuth()
@Controller({ path: 'documents', version: '1' })
export class DocumentsController {
  constructor(private readonly documents: DocumentsService) {}

  @Get()
  list(@CurrentUser() user: AuthenticatedUser) {
    return this.documents.list(user.accountId);
  }

  @Post(':type/upload-url')
  @ApiOperation({ summary: 'Presigned PUT — bytes go straight to S3' })
  createUploadUrl(
    @CurrentUser() user: AuthenticatedUser,
    @Param() params: DocumentTypeParam,
    @Body() dto: UploadUrlDto,
  ) {
    return this.documents.createUploadUrl(
      user.accountId,
      params.type,
      dto.mimeType,
      dto.sizeBytes,
    );
  }

  @Post(':type/complete')
  @HttpCode(HttpStatus.NO_CONTENT)
  @ApiOperation({ summary: 'Confirm the upload finished' })
  async complete(
    @CurrentUser() user: AuthenticatedUser,
    @Param() params: DocumentTypeParam,
  ): Promise<void> {
    await this.documents.confirmUpload(user.accountId, params.type);
  }
}
