import { Body, Controller, HttpCode, HttpStatus, Post, Req } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Throttle } from '@nestjs/throttler';
import type { Request } from 'express';

import { AuthService } from './auth.service';
import { PasswordService } from './password.service';
import { SocialService } from './social.service';
import {
  EmailOnlyDto,
  LoginDto,
  RefreshDto,
  RegisterDto,
  RequestOtpDto,
  ResetPasswordDto,
  SocialSignInDto,
  TokenDto,
  VerifyOtpDto,
} from './dto/auth.dto';
import { Public } from './decorators/public.decorator';
import { CurrentUser, type AuthenticatedUser } from './decorators/current-user.decorator';

@ApiTags('auth')
@Controller({ path: 'auth', version: '1' })
export class AuthController {
  constructor(
    private readonly auth: AuthService,
    private readonly password: PasswordService,
    private readonly social: SocialService,
  ) {}

  @Public()
  @Post('otp/request')
  @HttpCode(HttpStatus.OK)
  // Tightest limit in the app: OTP costs money per send and is the main abuse
  // surface. Per-destination capping happens in OtpService as well.
  @Throttle({ default: { limit: 5, ttl: 3_600_000 } })
  @ApiOperation({ summary: 'Send a one-time code by SMS or email' })
  requestOtp(@Body() dto: RequestOtpDto, @Req() req: Request) {
    return this.auth.requestOtp(dto.channel, dto.destination, req.ip);
  }

  @Public()
  @Post('otp/verify')
  @HttpCode(HttpStatus.OK)
  @Throttle({ default: { limit: 10, ttl: 3_600_000 } })
  @ApiOperation({ summary: 'Exchange a code for a session' })
  verifyOtp(@Body() dto: VerifyOtpDto, @Req() req: Request) {
    return this.auth.verifyOtp(dto.channel, dto.destination, dto.code, dto.referralCode, {
      userAgent: req.headers['user-agent'],
      ip: req.ip,
    });
  }

  // ─── password ─────────────────────────────────────────────────────────────

  @Public()
  @Post('register')
  @HttpCode(HttpStatus.CREATED)
  // Registration writes a row and sends mail, so it is capped harder than login.
  @Throttle({ default: { limit: 5, ttl: 3_600_000 } })
  @ApiOperation({ summary: 'Create an account with an email and password' })
  register(@Body() dto: RegisterDto, @Req() req: Request) {
    return this.password.register(dto, {
      userAgent: req.headers['user-agent'],
      ip: req.ip,
    });
  }

  @Public()
  @Post('login')
  @HttpCode(HttpStatus.OK)
  // Online guessing is the threat here. Argon2 makes each attempt expensive for
  // us as well as the attacker, so the cap protects the CPU too.
  @Throttle({ default: { limit: 10, ttl: 900_000 } })
  @ApiOperation({ summary: 'Exchange an email and password for a session' })
  login(@Body() dto: LoginDto, @Req() req: Request) {
    return this.password.login(dto.email, dto.password, {
      userAgent: req.headers['user-agent'],
      ip: req.ip,
    });
  }

  @Public()
  @Post('email/verify')
  @HttpCode(HttpStatus.OK)
  @Throttle({ default: { limit: 20, ttl: 3_600_000 } })
  @ApiOperation({ summary: 'Consume an email-verification link' })
  verifyEmail(@Body() dto: TokenDto) {
    return this.password.confirmEmail(dto.token);
  }

  @ApiBearerAuth()
  @Post('email/resend')
  @HttpCode(HttpStatus.ACCEPTED)
  @Throttle({ default: { limit: 5, ttl: 3_600_000 } })
  @ApiOperation({ summary: 'Send the verification link again' })
  async resendVerification(@CurrentUser() user: AuthenticatedUser): Promise<void> {
    await this.password.resendEmailVerification(user.accountId);
  }

  @Public()
  @Post('password/forgot')
  @HttpCode(HttpStatus.ACCEPTED)
  @Throttle({ default: { limit: 5, ttl: 3_600_000 } })
  @ApiOperation({
    summary:
      'Send a reset link. Always accepted — answering differently for an unknown address would confirm who has an account.',
  })
  async forgotPassword(@Body() dto: EmailOnlyDto): Promise<void> {
    await this.password.requestPasswordReset(dto.email);
  }

  @Public()
  @Post('password/reset')
  @HttpCode(HttpStatus.NO_CONTENT)
  @Throttle({ default: { limit: 10, ttl: 3_600_000 } })
  @ApiOperation({ summary: 'Set a new password from a reset link' })
  async resetPassword(@Body() dto: ResetPasswordDto): Promise<void> {
    await this.password.resetPassword(dto.token, dto.password);
  }

  // ─── social ───────────────────────────────────────────────────────────────

  @Public()
  @Post('apple')
  @HttpCode(HttpStatus.OK)
  @Throttle({ default: { limit: 20, ttl: 3_600_000 } })
  @ApiOperation({ summary: 'Sign in with Apple' })
  apple(@Body() dto: SocialSignInDto, @Req() req: Request) {
    return this.social.signIn('apple', dto, {
      userAgent: req.headers['user-agent'],
      ip: req.ip,
    });
  }

  @Public()
  @Post('google')
  @HttpCode(HttpStatus.OK)
  @Throttle({ default: { limit: 20, ttl: 3_600_000 } })
  @ApiOperation({ summary: 'Sign in with Google' })
  google(@Body() dto: SocialSignInDto, @Req() req: Request) {
    return this.social.signIn('google', dto, {
      userAgent: req.headers['user-agent'],
      ip: req.ip,
    });
  }

  // ─── session ──────────────────────────────────────────────────────────────

  @Public()
  @Post('refresh')
  @HttpCode(HttpStatus.OK)
  refresh(@Body() dto: RefreshDto, @Req() req: Request) {
    return this.auth.refresh(dto.refreshToken, {
      userAgent: req.headers['user-agent'],
      ip: req.ip,
    });
  }

  @Public()
  @Post('logout')
  @HttpCode(HttpStatus.NO_CONTENT)
  async logout(@Body() dto: RefreshDto): Promise<void> {
    await this.auth.logout(dto.refreshToken);
  }
}
