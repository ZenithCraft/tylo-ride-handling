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
}
