import { ApiProperty, ApiPropertyOptional, PartialType } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import {
  IsArray,
  IsDateString,
  IsEnum,
  IsInt,
  IsNumber,
  IsOptional,
  IsString,
  IsUUID,
  Max,
  Min,
  ValidateNested,
} from 'class-validator';
import { PaginationDto } from '../../common/dto/pagination.dto';

export class CreateDiveLogDto {
  @ApiPropertyOptional({
    description: 'Client-generated UUID used as the row id for offline idempotency',
  })
  @IsOptional()
  @IsUUID()
  client_request_id?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsUUID()
  dive_site_id?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsUUID()
  operator_id?: string;

  @ApiProperty()
  @IsDateString()
  dive_date!: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsInt()
  dive_number?: number;

  @ApiPropertyOptional({ enum: ['scuba', 'snorkel', 'freedive'], default: 'scuba' })
  @IsOptional()
  @IsEnum(['scuba', 'snorkel', 'freedive'])
  dive_type?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsDateString()
  entry_time?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsDateString()
  exit_time?: string;

  @ApiPropertyOptional({ description: 'GPS position at entry (migration 109)' })
  @IsOptional()
  @IsNumber()
  entry_lat?: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsNumber()
  entry_lng?: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsNumber()
  exit_lat?: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsNumber()
  exit_lng?: number;

  @ApiProperty({ description: 'Maximum depth in metres (NOT NULL in the schema)' })
  @IsNumber()
  @Min(0)
  max_depth_m!: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsNumber()
  avg_depth_m?: number;

  @ApiProperty({ description: 'Duration in minutes (NOT NULL, > 0 in the schema)' })
  @IsInt()
  @Min(1)
  duration_min!: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsNumber()
  water_temp_surface_c?: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsNumber()
  water_temp_bottom_c?: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsNumber()
  visibility_m?: number;

  @ApiPropertyOptional({ enum: ['none', 'light', 'moderate', 'strong'] })
  @IsOptional()
  @IsEnum(['none', 'light', 'moderate', 'strong'])
  current_strength?: string;

  @ApiPropertyOptional({ enum: ['light', 'moderate', 'strong'] })
  @IsOptional()
  @IsEnum(['light', 'moderate', 'strong'])
  surge_strength?: string;

  @ApiPropertyOptional({ enum: ['shore', 'boat', 'liveaboard', 'other'] })
  @IsOptional()
  @IsEnum(['shore', 'boat', 'liveaboard', 'other'])
  water_entry?: string;

  @ApiPropertyOptional({ enum: ['salt', 'fresh'] })
  @IsOptional()
  @IsEnum(['salt', 'fresh'])
  water_type?: string;

  @ApiPropertyOptional({
    enum: ['ocean', 'sea', 'lake', 'quarry', 'river', 'spring', 'other'],
  })
  @IsOptional()
  @IsEnum(['ocean', 'sea', 'lake', 'quarry', 'river', 'spring', 'other'])
  body_of_water?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsNumber()
  air_temp_c?: number;

  @ApiPropertyOptional({
    enum: ['clear', 'partly_cloudy', 'overcast', 'rain', 'fog'],
  })
  @IsOptional()
  @IsEnum(['clear', 'partly_cloudy', 'overcast', 'rain', 'fog'])
  sky?: string;

  @ApiPropertyOptional({ enum: ['none', 'light', 'moderate', 'strong'] })
  @IsOptional()
  @IsEnum(['none', 'light', 'moderate', 'strong'])
  wind_strength?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsNumber()
  swell_m?: number;

  @ApiPropertyOptional({
    enum: [
      'none',
      'shorty',
      'wetsuit_3mm',
      'wetsuit_5mm',
      'wetsuit_7mm',
      'semidry',
      'drysuit',
    ],
  })
  @IsOptional()
  @IsEnum([
    'none',
    'shorty',
    'wetsuit_3mm',
    'wetsuit_5mm',
    'wetsuit_7mm',
    'semidry',
    'drysuit',
  ])
  suit_type?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsNumber()
  weight_kg?: number;

  @ApiPropertyOptional({ enum: ['light', 'good', 'heavy'] })
  @IsOptional()
  @IsEnum(['light', 'good', 'heavy'])
  weight_feel?: string;

  @ApiPropertyOptional({ enum: ['steel', 'aluminum', 'other'] })
  @IsOptional()
  @IsEnum(['steel', 'aluminum', 'other'])
  cylinder_material?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsNumber()
  o2_pct?: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsNumber()
  n2_pct?: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsNumber()
  he_pct?: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsNumber()
  tank_start_bar?: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsNumber()
  tank_end_bar?: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsNumber()
  tank_size_l?: number;

  @ApiPropertyOptional({ description: 'Gear items used (migration 077: uuid[])' })
  @IsOptional()
  @IsArray()
  @IsUUID('all', { each: true })
  gear_item_ids?: string[];

  @ApiPropertyOptional({
    enum: [
      'air',
      'nitrox32',
      'nitrox36',
      'nitrox40',
      'enriched',
      'trimix',
      'rebreather',
    ],
  })
  @IsOptional()
  @IsEnum([
    'air',
    'nitrox32',
    'nitrox36',
    'nitrox40',
    'enriched',
    'trimix',
    'rebreather',
  ])
  gas_mix?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  buddy_name?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  notes?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(5)
  rating?: number;

  @ApiPropertyOptional({ enum: ['recreational', 'training'] })
  @IsOptional()
  @IsEnum(['recreational', 'training'])
  log_kind?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsUUID()
  training_course_id?: string;

  @ApiPropertyOptional({
    description: 'R2 public URLs for photos or video in this dive',
  })
  @IsOptional()
  @IsArray()
  @IsString({ each: true })
  media_urls?: string[];

  @ApiPropertyOptional({
    description:
      'Stable hash of the source row for an imported dive; the unique index ' +
      '(user_id, import_fingerprint) in migration 109 makes a re-import idempotent',
  })
  @IsOptional()
  @IsString()
  import_fingerprint?: string;

  @ApiPropertyOptional({ description: "Where the dive came from, e.g. 'uddf', 'fit', 'ble'" })
  @IsOptional()
  @IsString()
  import_source?: string;

  @ApiPropertyOptional({
    description: 'Depth/time samples [{t_sec, depth_m}] from dive computer',
  })
  @IsOptional()
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => ProfileSampleDto)
  profile_samples?: ProfileSampleDto[];
}

export class ProfileSampleDto {
  @IsNumber()
  t_sec!: number;

  @IsNumber()
  depth_m!: number;
}

export class UpdateDiveLogDto extends PartialType(CreateDiveLogDto) {}

export class ListDiveLogsDto extends PaginationDto {}

export class SyncDiveLogsDto {
  @ApiProperty({ type: [CreateDiveLogDto] })
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => CreateDiveLogDto)
  logs!: CreateDiveLogDto[];
}
