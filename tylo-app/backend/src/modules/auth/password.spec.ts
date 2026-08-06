import { BadRequestException } from '@nestjs/common';

import { PasswordService } from './password.service';

/**
 * The parts of password handling that are worth pinning: the rules that decide
 * whether a password is acceptable, and the constant-time digest compare.
 *
 * Registration, login and the mailed-token flows need a database and are
 * covered by the integration suite; what is unit-tested here is the logic that
 * has no dependencies and the most room to go quietly wrong.
 */
describe('PasswordService.assertPasswordAcceptable', () => {
  // The method is private by design — nothing outside the service should be
  // able to decide what counts as an acceptable password — so it is reached
  // the way a test legitimately can rather than by widening the API.
  const check = (password: string, related: string[] = []) =>
    (
      PasswordService.prototype as unknown as {
        assertPasswordAcceptable(p: string, r: string[]): void;
      }
    ).assertPasswordAcceptable(password, related);

  it('accepts a long passphrase with no character classes at all', () => {
    // NIST SP 800-63B: length carries the entropy. Composition rules push
    // people toward Pa$$w0rd1 and buy almost nothing.
    expect(() => check('correct horse battery staple')).not.toThrow();
  });

  it('rejects anything under ten characters', () => {
    expect(() => check('short1234')).toThrow(BadRequestException);
  });

  it('rejects a password long enough to be a denial-of-service', () => {
    // Argon2 will hash a megabyte quite happily, at our expense.
    expect(() => check('a'.repeat(201))).toThrow(BadRequestException);
  });

  it('rejects the local part of the email address', () => {
    expect(() => check('jhondoe12345', ['jhondoe@gmail.com'])).toThrow(
      BadRequestException,
    );
  });

  it('rejects the name already on the form, whatever the case', () => {
    expect(() => check('xxJohnDoexx99', ['John Doe'])).toThrow(BadRequestException);
  });

  it('does not reject on a short coincidental overlap', () => {
    // A three-letter local part must not veto every password containing it.
    expect(() => check('a-perfectly-fine-passphrase', ['abc@gmail.com'])).not.toThrow();
  });
});

describe('PasswordService.digestsMatch', () => {
  it('matches identical digests', () => {
    expect(PasswordService.digestsMatch('deadbeef', 'deadbeef')).toBe(true);
  });

  it('rejects different digests of equal length', () => {
    expect(PasswordService.digestsMatch('deadbeef', 'deadbeee')).toBe(false);
  });

  // timingSafeEqual throws on a length mismatch rather than returning false,
  // which would surface as a 500 on a malformed token.
  it('returns false rather than throwing on a length mismatch', () => {
    expect(() => PasswordService.digestsMatch('short', 'muchlongervalue')).not.toThrow();
    expect(PasswordService.digestsMatch('short', 'muchlongervalue')).toBe(false);
  });
});
