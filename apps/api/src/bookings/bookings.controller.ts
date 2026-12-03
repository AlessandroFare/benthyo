import {
  Body,
  Controller,
  Delete,
  Get,
  Headers,
  Param,
  Patch,
  Post,
  Query,
  UnauthorizedException,
} from '@nestjs/common';
import { timingSafeEqual } from 'node:crypto';
import { ConfigService } from '@nestjs/config';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { CurrentUser, AccessToken } from '../common/decorators/current-user.decorator';
import { Public } from '../common/decorators/public.decorator';
import { AuthUser } from '../common/types/auth-user.interface';
import { OperatorsService } from '../operators/operators.service';
import { BookingsService } from './bookings.service';
import {
  CreateBookingSlotDto,
  UpdateBookingSlotDto,
  CreateBookingDto,
  CreateWaitlistDto,
  DuplicateSlotDto,
  SlotQueryDto,
} from './dto/bookings.dto';

@ApiTags('bookings')
@ApiBearerAuth()
@Controller()
export class BookingsController {
  constructor(
    private readonly bookings: BookingsService,
    private readonly operators: OperatorsService,
    private readonly config: ConfigService,
  ) {}

  @Public()
  @Get('public/slots')
  @ApiOperation({ summary: 'Browse available booking slots (public)' })
  browseSlots(@Query() query: SlotQueryDto) {
    return this.bookings.browseSlots(null, query);
  }

  /**
   * Called by the housekeeping job before it expires stale holds. A centre's
   * Checkout sessions have no verifiable webhook, so paid-but-abandoned
   * bookings are confirmed here instead of being cancelled as unpaid. Guarded
   * by the service-role key, which the job already holds.
   */
  @Public()
  @Post('billing/reconcile-pending')
  @ApiOperation({ summary: 'Confirm paid, cancel expired pending Checkout holds' })
  reconcilePending(@Headers('x-benthyo-service-key') key: string) {
    const expected = this.config.get<string>('SUPABASE_SERVICE_ROLE_KEY');
    if (!expected || typeof key !== 'string') {
      throw new UnauthorizedException('Invalid service key');
    }
    const a = Buffer.from(key);
    const b = Buffer.from(expected);
    if (a.length !== b.length || !timingSafeEqual(a, b)) {
      throw new UnauthorizedException('Invalid service key');
    }
    return this.bookings.reconcilePendingCheckouts();
  }

  @Get('operators/me/slots')
  @ApiOperation({ summary: 'List slots for my operator' })
  async listSlots(
    @CurrentUser() user: AuthUser,
    @AccessToken() token: string,
    @Query() query: SlotQueryDto,
  ) {
    const op = await this.operators.getMyOperator(token, user.id);
    return this.bookings.listSlots(token, op.id, query);
  }

  @Post('operators/me/slots')
  @ApiOperation({ summary: 'Create a bookable slot' })
  async createSlot(
    @CurrentUser() user: AuthUser,
    @AccessToken() token: string,
    @Body() dto: CreateBookingSlotDto,
  ) {
    const op = await this.operators.getMyOperator(token, user.id);
    return this.bookings.createSlot(token, user.id, op.id, dto);
  }

  @Post('operators/me/slots/:slotId/duplicate')
  @ApiOperation({ summary: 'Copy a departure into a new date' })
  duplicateSlot(
    @Param('slotId') slotId: string,
    @AccessToken() token: string,
    @Body() body: DuplicateSlotDto,
  ) {
    return this.bookings.duplicateSlot(token, slotId, body?.trip_date);
  }

  @Get('operators/me/slots/:slotId/waitlist')
  @ApiOperation({ summary: 'Divers waiting for a seat on a departure' })
  async listWaitlist(
    @CurrentUser() user: AuthUser,
    @AccessToken() token: string,
    @Param('slotId') slotId: string,
  ) {
    const op = await this.operators.getMyOperator(token, user.id);
    return this.bookings.listWaitlist(token, op.id, slotId);
  }

  @Get('operators/me/slots/:slotId/readiness')
  @ApiOperation({ summary: 'Certification and recent-dive check for a departure' })
  async getSlotReadiness(
    @CurrentUser() user: AuthUser,
    @AccessToken() token: string,
    @Param('slotId') slotId: string,
  ) {
    const op = await this.operators.getMyOperator(token, user.id);
    return this.bookings.getSlotReadiness(token, op.id, slotId);
  }

  @Patch('operators/me/slots/:slotId')
  @ApiOperation({ summary: 'Update a slot' })
  async updateSlot(
    @CurrentUser() user: AuthUser,
    @AccessToken() token: string,
    @Param('slotId') slotId: string,
    @Body() dto: UpdateBookingSlotDto,
  ) {
    const op = await this.operators.getMyOperator(token, user.id);
    return this.bookings.updateSlot(token, op.id, slotId, dto);
  }

  @Delete('operators/me/slots/:slotId')
  @ApiOperation({ summary: 'Delete a slot' })
  async deleteSlot(
    @CurrentUser() user: AuthUser,
    @AccessToken() token: string,
    @Param('slotId') slotId: string,
  ) {
    const op = await this.operators.getMyOperator(token, user.id);
    return this.bookings.deleteSlot(token, op.id, slotId);
  }

  @Post('bookings')
  @ApiOperation({ summary: 'Create a booking (triggers Stripe PaymentIntent)' })
  createBooking(
    @CurrentUser() user: AuthUser,
    @AccessToken() token: string,
    @Body() dto: CreateBookingDto,
  ) {
    return this.bookings.createBooking(token, user.id, dto);
  }

  @Get('bookings')
  @ApiOperation({ summary: 'List my bookings' })
  listMyBookings(
    @CurrentUser() user: AuthUser,
    @AccessToken() token: string,
  ) {
    return this.bookings.listMyBookings(token, user.id);
  }

  @Get('bookings/waitlist')
  @ApiOperation({ summary: 'Departures I am waiting on' })
  listMyWaitlist(
    @CurrentUser() user: AuthUser,
    @AccessToken() token: string,
  ) {
    return this.bookings.listMyWaitlist(token, user.id);
  }

  @Post('bookings/waitlist')
  @ApiOperation({ summary: 'Join the waitlist of a full departure' })
  joinWaitlist(
    @CurrentUser() user: AuthUser,
    @AccessToken() token: string,
    @Body() dto: CreateWaitlistDto,
  ) {
    return this.bookings.joinWaitlist(token, user.id, dto.slot_id);
  }

  @Delete('bookings/waitlist/:slotId')
  @ApiOperation({ summary: 'Leave a waitlist' })
  leaveWaitlist(
    @CurrentUser() user: AuthUser,
    @AccessToken() token: string,
    @Param('slotId') slotId: string,
  ) {
    return this.bookings.leaveWaitlist(token, user.id, slotId);
  }

  @Get('bookings/:id')
  @ApiOperation({ summary: 'Get booking details' })
  getBooking(
    @CurrentUser() user: AuthUser,
    @AccessToken() token: string,
    @Param('id') id: string,
  ) {
    return this.bookings.getBooking(token, user.id, id);
  }

  @Post('bookings/:id/cancel')
  @ApiOperation({ summary: 'Cancel a booking' })
  cancelBooking(
    @CurrentUser() user: AuthUser,
    @AccessToken() token: string,
    @Param('id') id: string,
  ) {
    return this.bookings.cancelBooking(token, user.id, id);
  }

  @Post('bookings/:id/verify-payment')
  @ApiOperation({ summary: 'Confirm a booking after returning from the centre Stripe checkout' })
  verifyPayment(
    @CurrentUser() user: AuthUser,
    @AccessToken() token: string,
    @Param('id') id: string,
  ) {
    return this.bookings.verifyPayment(token, user.id, id);
  }

  @Post('operators/me/bookings/:bookingId/no-show')
  @ApiOperation({ summary: 'Mark a diver as a no-show' })
  async markNoShow(
    @CurrentUser() user: AuthUser,
    @AccessToken() token: string,
    @Param('bookingId') bookingId: string,
  ) {
    const op = await this.operators.getMyOperator(token, user.id);
    return this.bookings.markNoShow(token, op.id, bookingId);
  }

  @Delete('operators/me/bookings/:bookingId/no-show')
  @ApiOperation({ summary: 'Undo a no-show' })
  async clearNoShow(
    @CurrentUser() user: AuthUser,
    @AccessToken() token: string,
    @Param('bookingId') bookingId: string,
  ) {
    const op = await this.operators.getMyOperator(token, user.id);
    return this.bookings.clearNoShow(token, op.id, bookingId);
  }

  @Post('operators/me/slots/:slotId/remind')
  @ApiOperation({ summary: 'Send the departure reminder to everyone booked' })
  async remindSlot(
    @CurrentUser() user: AuthUser,
    @AccessToken() token: string,
    @Param('slotId') slotId: string,
  ) {
    const op = await this.operators.getMyOperator(token, user.id);
    return this.bookings.remindSlot(token, op.id, slotId);
  }

  @Post('operators/me/slots/:slotId/weather-warning')
  @ApiOperation({ summary: 'Warn everyone booked about the sea conditions' })
  async warnWeather(
    @CurrentUser() user: AuthUser,
    @AccessToken() token: string,
    @Param('slotId') slotId: string,
    @Body() body: { message?: string },
  ) {
    const op = await this.operators.getMyOperator(token, user.id);
    return this.bookings.warnWeather(token, op.id, slotId, body?.message);
  }
}
