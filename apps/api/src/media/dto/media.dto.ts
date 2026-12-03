import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import { IsIn, IsInt, IsOptional, IsString, Max, Min } from 'class-validator';

export class PresignedUploadDto {
  @ApiProperty({ example: 'sightings' })
  @IsString()
  @IsIn(['sightings', 'avatars', 'dive-sites', 'species', 'dive-logs'])
  folder!: string;

  @ApiProperty({ example: 'photo.jpg' })
  @IsString()
  file_name!: string;

  @ApiProperty({ example: 'image/jpeg' })
  @IsString()
  content_type!: string;

  @ApiPropertyOptional({ default: 300, maximum: 600 })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(60)
  @Max(600)
  expires_in?: number;
}
