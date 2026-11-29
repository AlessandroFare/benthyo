import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
  Post,
  Query,
} from '@nestjs/common';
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
  ) {}

  @Public()
  @Get('public/slots')
  @ApiOperation({ summary: 'Browse available booking slots (public)' })
  browseSlots(@Query() query: SlotQueryDto) {
    return this.bookings.browseSlots(null, query);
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
}
