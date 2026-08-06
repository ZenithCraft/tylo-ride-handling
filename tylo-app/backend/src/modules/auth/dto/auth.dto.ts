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

/**
 * Passwords are length-checked in the service rather than here, so the rule and
 * the reason for it live in one place — see `PasswordService`.
 */
export class RegisterDto {
  @ApiProperty({ example: 'jhon.doe@gmail.com' })
  @IsString()
  @IsNotEmpty()
  @MaxLength(255)
  email!: string;

  @ApiProperty({ minLength: 10 })
  @IsString()
  @Length(10, 200)
  password!: string;

  @ApiProperty({ example: 'John Doe' })
  @IsString()
  @Length(2, 120)
  fullName!: string;

  @ApiPropertyOptional({ example: '+13055550123' })
  @IsOptional()
  @IsString()
  @MaxLength(32)
  phone?: string;

  @ApiPropertyOptional({ description: 'referral code the driver was invited with' })
  @IsOptional()
  @IsString()
  @Length(6, 12)
  referralCode?: string;
}

export class LoginDto {
  @ApiProperty()
  @IsString()
  @IsNotEmpty()
  @MaxLength(255)
  email!: string;

  @ApiProperty()
  @IsString()
  @IsNotEmpty()
  @MaxLength(200)
  password!: string;
}

export class EmailOnlyDto {
  @ApiProperty()
  @IsString()
  @IsNotEmpty()
  @MaxLength(255)
  email!: string;
}

export class TokenDto {
  @ApiProperty()
  @IsString()
  @IsNotEmpty()
  @MaxLength(200)
  token!: string;
}

export class ResetPasswordDto extends TokenDto {
  @ApiProperty({ minLength: 10 })
  @IsString()
  @Length(10, 200)
  password!: string;
}

/**
 * An identity token from Apple or Google, verified server-side against the
 * provider's JWKS. The client never sends us a decoded claim to trust.
 */
export class SocialSignInDto {
  @ApiProperty({ description: 'OIDC id_token from the provider SDK' })
  @IsString()
  @IsNotEmpty()
  @MaxLength(4096)
  idToken!: string;

  @ApiPropertyOptional({
    description:
      'Apple returns the name only on first authorisation, so the client forwards it once.',
  })
  @IsOptional()
  @IsString()
  @Length(2, 120)
  fullName?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @Length(6, 12)
  referralCode?: string;
}
