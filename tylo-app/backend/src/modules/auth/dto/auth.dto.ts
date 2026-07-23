import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { OtpChannel } from '@prisma/client';
import {
  IsEnum,
  IsNotEmpty,
  IsOptional,
  IsString,
  Length,
  Matches,
  MaxLength,
} from 'class-validator';

export class RequestOtpDto {
  @ApiProperty({ enum: OtpChannel })
  @IsEnum(OtpChannel)
  channel!: OtpChannel;

  @ApiProperty({ example: '+13055551234' })
  @IsString()
  @IsNotEmpty()
  @MaxLength(255)
  destination!: string;
}

export class VerifyOtpDto {
  @ApiProperty({ enum: OtpChannel })
  @IsEnum(OtpChannel)
  channel!: OtpChannel;

  @ApiProperty()
  @IsString()
  @IsNotEmpty()
  @MaxLength(255)
  destination!: string;

  @ApiProperty({ example: '123456' })
  @IsString()
  @Matches(/^\d{4,8}$/, { message: 'code must be 4–8 digits' })
  code!: string;

  @ApiPropertyOptional({ description: 'referral code the driver was invited with' })
  @IsOptional()
  @IsString()
  @Length(6, 12)
  referralCode?: string;
}

export class RefreshDto {
  @ApiProperty()
  @IsString()
  @IsNotEmpty()
  refreshToken!: string;
}
