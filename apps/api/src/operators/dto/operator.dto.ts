import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Transform, Type } from 'class-transformer';
import {
  IsBoolean,
  IsEmail,
  IsEnum,
  IsInt,
  IsNumber,
  IsObject,
  IsOptional,
  IsString,
  IsUUID,
  Matches,
  Max,
  Min,
} from 'class-validator';
import { OperatorRole, OperatorType } from '../../database/database.types';
import { PaginationDto } from '../../common/dto/pagination.dto';

/** Trim a website and give a bare domain an https:// scheme. Anything that is
 *  not http(s) (e.g. javascript:, data:) is left as-is so @Matches rejects it. */
function normalizeWebsite(value: unknown): unknown {
  if (typeof value !== 'string') return value;
  const v = value.trim();
  if (!v) return null;
  return /^https?:\/\//i.test(v) ? v : `https://${v}`;
}

export class ListOperatorsDto extends PaginationDto {
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  country_code?: string;

  @ApiPropertyOptional({ enum: ['dive_center', 'liveaboard', 'resort'] })
  @IsOptional()
  @IsEnum(['dive_center', 'liveaboard', 'resort'])
  operator_type?: OperatorType;
}

export class CreateOperatorDto {
  @ApiProperty()
  @IsString()
  name!: string;

  @ApiProperty()
  @IsString()
  @Matches(/^[a-z0-9-]+$/)
  slug!: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  description?: string;

  @ApiPropertyOptional({ description: 'https:// URL (a bare domain gets https://)' })
  @IsOptional()
  @Transform(({ value }) => normalizeWebsite(value))
  @IsString()
  @Matches(/^https?:\/\/[^\s]+$/i, { message: 'website must be an http(s) URL' })
  website?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsEmail()
  email?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  phone?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  address?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  lat?: number;

  @ApiPropertyOptional()
  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  lng?: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  country_code?: string;

  @ApiProperty({ enum: ['dive_center', 'liveaboard', 'resort'] })
  @IsEnum(['dive_center', 'liveaboard', 'resort'])
  operator_type!: OperatorType;
}

export class UpdateOperatorDto {
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  name?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  description?: string;

  @ApiPropertyOptional({ description: 'https:// URL (a bare domain gets https://)' })
  @IsOptional()
  @Transform(({ value }) => normalizeWebsite(value))
  @IsString()
  @Matches(/^https?:\/\/[^\s]+$/i, { message: 'website must be an http(s) URL' })
  website?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsEmail()
  email?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  phone?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  address?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsObject()
  metadata?: Record<string, unknown>;
}

export class InviteOperatorUserDto {
  @ApiProperty()
  @IsUUID()
  user_id!: string;

  @ApiProperty({ enum: ['owner', 'admin', 'staff'] })
  @IsEnum(['owner', 'admin', 'staff'])
  role!: OperatorRole;
}

export class LinkDiveSiteDto {
  @ApiProperty()
  @IsUUID()
  dive_site_id!: string;

  @ApiPropertyOptional({ default: false })
  @IsOptional()
  @IsBoolean()
  is_primary = false;
}

export class ListOperatorCustomersDto extends PaginationDto {
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  q?: string;
}

export class ListOperatorSpeciesDto extends PaginationDto {
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  q?: string;
}

export class OperatorAnalyticsQueryDto {
  @ApiPropertyOptional({ default: 30 })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(365)
  window_days = 30;
}

export class OperatorRosterQueryDto {
  @ApiPropertyOptional({
    description: 'Roster date (YYYY-MM-DD). Defaults to today.',
    example: '2026-06-18',
  })
  @IsOptional()
  @Matches(/^\d{4}-\d{2}-\d{2}$/, { message: 'date must be in YYYY-MM-DD format' })
  date?: string;
}

/** A dive the centre enters for a customer, straight into their logbook. */
export class LogCustomerDiveDto {
  @ApiProperty({ example: '2026-11-28' })
  @Matches(/^\d{4}-\d{2}-\d{2}$/, { message: 'dive_date must be in YYYY-MM-DD format' })
  dive_date!: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsUUID()
  dive_site_id?: string;

  @ApiProperty({ example: 24.5 })
  @Type(() => Number)
  @IsNumber()
  @Min(0)
  @Max(400)
  max_depth_m!: number;

  @ApiProperty({ example: 45 })
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(1440)
  duration_min!: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  notes?: string;
}
