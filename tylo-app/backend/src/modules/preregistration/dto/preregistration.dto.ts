import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  Length,
  Matches,
  Max,
  Min,
} from 'class-validator';

export class PersonalInfoDto {
  @ApiProperty()
  @IsString()
  @Length(1, 80)
  firstName!: string;

  @ApiProperty()
  @IsString()
  @Length(1, 80)
  lastName!: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @Length(3, 255)
  email?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @Length(5, 32)
  phone?: string;

  /**
   * Free text. Unstructured on purpose — nothing in Phase 1 acts on it, and
   * splitting it into components before there is a consumer only creates a
   * migration to write later.
   */
  @ApiPropertyOptional({ example: '123 Main St, Apt 4B' })
  @IsOptional()
  @IsString()
  @Length(3, 255)
  address?: string;

  @ApiProperty()
  @IsUUID()
  cityId!: string;
}

export class VehicleInfoDto {
  @ApiProperty()
  @IsString()
  @Length(1, 60)
  make!: string;

  @ApiProperty()
  @IsString()
  @Length(1, 60)
  model!: string;

  @ApiProperty({ example: 2020 })
  @IsInt()
  // A U.S. TNC vehicle much older than this will not qualify anyway.
  @Min(2005)
  @Max(new Date().getFullYear() + 1)
  year!: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @Length(1, 30)
  color?: string;

  @ApiPropertyOptional({ example: '8ABC123' })
  @IsOptional()
  @IsString()
  @Matches(/^[A-Z0-9- ]{2,12}$/i, { message: 'plate is not valid' })
  plate?: string;

  /**
   * Sedan / SUV / minivan. Not an enum: ride categories are a Phase 2 dispatch
   * concern configured per city, so pinning the set here would only have to be
   * undone.
   */
  @ApiPropertyOptional({ example: 'Sedan' })
  @IsOptional()
  @IsString()
  @Length(2, 40)
  category?: string;

  /** Seats available to passengers, excluding the driver. */
  @ApiPropertyOptional({ example: 4 })
  @IsOptional()
  @IsInt()
  @Min(1)
  // Above eight seats a vehicle stops being a TNC car in most U.S. states.
  @Max(8)
  passengerCapacity?: number;
}
