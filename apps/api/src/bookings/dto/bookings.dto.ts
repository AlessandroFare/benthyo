import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  IsArray,
  IsBoolean,
  IsDateString,
  IsEmail,
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  Matches,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import { Transform, Type } from 'class-transformer';

const TIME_OF_DAY = /^([01]\d|2[0-3]):[0-5]\d(:[0-5]\d)?$/;

export class CreateBookingSlotDto {
  @ApiPropertyOptional({ description: 'Required unless site_label is given' })
  @IsOptional()
  @IsUUID()
  dive_site_id?: string;

  @ApiPropertyOptional({ description: 'Free-text site name when the site is not in the catalog' })
  @IsOptional()
  @IsString()
  @MaxLength(120)
  site_label?: string;

  @ApiProperty({ example: '2026-07-15' })
  @IsDateString()
  trip_date!: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsDateString()
  depart_at?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsUUID()
  boat_id?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsUUID()
  guide_id?: string;

  @ApiPropertyOptional({ example: 'Benthyo diving centre, Via Roma 1' })
  @IsOptional()
  @IsString()
  @MaxLength(200)
  meeting_point?: string;

  @ApiPropertyOptional({ example: '08:00' })
  @IsOptional()
  @Matches(TIME_OF_DAY)
  meeting_time?: string;

  @ApiPropertyOptional({ example: '13:30' })
  @IsOptional()
  @Matches(TIME_OF_DAY)
  return_time?: string;

  @ApiPropertyOptional({ type: [String] })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(20)
  @IsString({ each: true })
  @MaxLength(120, { each: true })
  checklist?: string[];

  @ApiProperty({ example: 5000 })
  @IsInt()
  @Min(0)
  price_cents!: number;

  @ApiPropertyOptional({ default: 'eur' })
  @IsOptional()
  @IsString()
  @Transform(({ value }) => (typeof value === 'string' ? value.toLowerCase() : value))
  @Matches(/^[a-z]{3}$/, { message: 'currency must be a 3-letter ISO code' })
  currency?: string;

  @ApiProperty({ example: 8 })
  @IsInt()
  @Min(1)
  @Max(100)
  max_capacity!: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(500)
  description?: string;
}

export class UpdateBookingSlotDto {
  @ApiPropertyOptional()
  @IsOptional()
  @IsUUID()
  dive_site_id?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(120)
  site_label?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsDateString()
  trip_date?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsDateString()
  depart_at?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsUUID()
  boat_id?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsUUID()
  guide_id?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(200)
  meeting_point?: string;

  @ApiPropertyOptional({ example: '08:00' })
  @IsOptional()
  @Matches(TIME_OF_DAY)
  meeting_time?: string;

  @ApiPropertyOptional({ example: '13:30' })
  @IsOptional()
  @Matches(TIME_OF_DAY)
  return_time?: string;

  @ApiPropertyOptional({ type: [String] })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(20)
  @IsString({ each: true })
  @MaxLength(120, { each: true })
  checklist?: string[];

  @ApiPropertyOptional()
  @IsOptional()
  @IsInt()
  @Min(0)
  price_cents?: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(100)
  max_capacity?: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  is_active?: boolean;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(500)
  description?: string;
}

export class CreateBookingDto {
  @ApiProperty()
  @IsUUID()
  slot_id!: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(120)
  diver_name?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsEmail()
  diver_email?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  diver_phone?: string;

  @ApiPropertyOptional({ description: 'Seats to book on the departure (1-12)' })
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(12)
  seats?: number;

  @ApiPropertyOptional({ description: 'A package or voucher credit to pay the seats with' })
  @IsOptional()
  @IsUUID()
  credit_id?: string;

  @ApiPropertyOptional({
    description: "diver (fun dive), discover (baptism) or companion (does not dive)",
    enum: ['diver', 'discover', 'companion'],
  })
  @IsOptional()
  @IsIn(['diver', 'discover', 'companion'])
  participant_kind?: 'diver' | 'discover' | 'companion';
}

export class CreateWaitlistDto {
  @ApiProperty()
  @IsUUID()
  slot_id!: string;
}

export class DuplicateSlotDto {
  @ApiPropertyOptional({ description: 'Defaults to the original date + 7 days' })
  @IsOptional()
  @IsDateString()
  trip_date?: string;
}

export class SlotQueryDto {
  @ApiPropertyOptional({ example: '2026-07-01' })
  @IsOptional()
  @IsDateString()
  from_date?: string;

  @ApiPropertyOptional({ example: '2026-07-31' })
  @IsOptional()
  @IsDateString()
  to_date?: string;

  @ApiPropertyOptional({ description: "One centre's departures only" })
  @IsOptional()
  @IsUUID()
  operator_id?: string;

  @ApiPropertyOptional({ example: 45.0 })
  @IsOptional()
  @Type(() => Number)
  lat?: number;

  @ApiPropertyOptional({ example: 12.0 })
  @IsOptional()
  @Type(() => Number)
  lng?: number;

  @ApiPropertyOptional({ example: 100 })
  @IsOptional()
  @Type(() => Number)
  radius_km?: number;

  // PostgREST caps a response at 1000 rows with no error. This makes the cap
  // explicit and lower, so a list cannot silently truncate or ship everything.
  @ApiPropertyOptional({ default: 200, minimum: 1, maximum: 500 })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(500)
  limit = 200;
}
