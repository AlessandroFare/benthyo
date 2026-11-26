import { IsIn, IsOptional, IsString, MaxLength } from 'class-validator';

export class ResolveOperatorClaimDto {
  @IsIn(['approve', 'reject'])
  action!: 'approve' | 'reject';

  @IsOptional()
  @IsString()
  @MaxLength(500)
  note?: string;
}
