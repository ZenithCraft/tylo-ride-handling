import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { DocumentType, PreregStatus } from '@prisma/client';
import {
  IsArray,
  IsEnum,
  IsIn,
  IsInt,
  IsISO8601,
  IsOptional,
  IsString,
  IsUUID,
  Length,
  MaxLength,
  Min,
} from 'class-validator';

export class AdminLoginDto {
  @ApiProperty()
  @IsString()
  @MaxLength(255)
  email!: string;

  @ApiProperty()
  @IsString()
  @Length(8, 200)
  password!: string;
}

export class ListPreregistrationsDto {
  @ApiPropertyOptional({ enum: PreregStatus })
  @IsOptional()
  @IsEnum(PreregStatus)
  status?: PreregStatus;

  @ApiPropertyOptional()
  @IsOptional()
  @IsUUID()
  cityId?: string;

  @ApiPropertyOptional({ description: 'name, email, phone or #waitlist number' })
  @IsOptional()
  @IsString()
  @MaxLength(120)
  search?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsISO8601()
  submittedFrom?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsISO8601()
  submittedTo?: string;

  @ApiPropertyOptional({ default: 1 })
  @IsOptional()
  @IsInt()
  @Min(1)
  page?: number;

  @ApiPropertyOptional({ default: 25, maximum: 100 })
  @IsOptional()
  @IsInt()
  @Min(1)
  limit?: number;

  @ApiPropertyOptional({ enum: ['createdAt', 'submittedAt', 'waitlistNumber'] })
  @IsOptional()
  @IsIn(['createdAt', 'submittedAt', 'waitlistNumber'])
  sortBy?: 'createdAt' | 'submittedAt' | 'waitlistNumber';

  @ApiPropertyOptional({ enum: ['asc', 'desc'] })
  @IsOptional()
  @IsIn(['asc', 'desc'])
  sortDir?: 'asc' | 'desc';
}

export class ReviewDocumentDto {
  @ApiProperty({ enum: DocumentType })
  @IsEnum(DocumentType)
  type!: DocumentType;

  @ApiProperty({ enum: ['approve', 'reject'] })
  @IsIn(['approve', 'reject'])
  decision!: 'approve' | 'reject';

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(500)
  reason?: string;
}

export class ReviewApplicationDto {
  @ApiProperty({ enum: ['approve', 'reject'] })
  @IsIn(['approve', 'reject'])
  decision!: 'approve' | 'reject';

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(500)
  reason?: string;
}

export class CreateBroadcastDto {
  @ApiProperty()
  @IsString()
  @Length(1, 80)
  title!: string;

  @ApiProperty()
  @IsString()
  @Length(1, 240)
  body!: string;

  @ApiPropertyOptional({ type: [String] })
  @IsOptional()
  @IsArray()
  @IsUUID('4', { each: true })
  cityIds?: string[];

  @ApiPropertyOptional({ enum: PreregStatus, isArray: true })
  @IsOptional()
  @IsArray()
  @IsEnum(PreregStatus, { each: true })
  statuses?: PreregStatus[];
}
