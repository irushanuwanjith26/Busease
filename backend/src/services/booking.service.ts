import { db, Collections } from '../config/firebase.config';
import { Timestamp } from 'firebase-admin/firestore';
import { Constants } from '../config/constants';
import { seatLockService } from './seat-lock.service';
import { ticketService } from './ticket.service';
import { PerformanceMonitor, DatabaseOptimizer } from '../utils/performance.util';

export interface BookingCreateRequest {
    scheduleId: string;
    seatNumbers: number[];
    passengerDetails: any;
    userId: string;
}

export interface BookingFilters {
    userId?: string;
    operatorId?: string;
    scheduleId?: string;
    status?: string;
    startDate?: string;
    endDate?: string;
    limit?: number;
    offset?: number;
}

export interface BookingCancelRequest {
    bookingId: string;
    userId: string;
    reason?: string;
}

export interface EnrichedBooking {
    id: string;
    bookingId: string;
    userId: string;
    scheduleId: string;
    busId: string;
    routeId: string;
    operatorId: string;
    seatNumbers: number[];
    passengerDetails: any;
    totalAmount: number;
    status: string;
    ticketNumber: string;
    bookedAt: string;
    travelDate: string;
    updatedAt: string;
    schedule?: any;
    route?: any;
    bus?: any;
}

/**
 * Booking Service - Handles all booking-related business logic
 */
export class BookingService {
    private monitor = PerformanceMonitor.getInstance();

    /**
     * Create a new booking with transaction safety
     */
    async createBooking(request: BookingCreateRequest): Promise<any> {
        const { scheduleId, seatNumbers, passengerDetails, userId } = request;

        if (!scheduleId || !seatNumbers || !passengerDetails || seatNumbers.length === 0) {
            throw new Error('VALIDATION_ERROR:Missing required fields');
        }

        try {
            return await this.monitor.measureDbOperation('create_booking_transaction',
                db.runTransaction(async (transaction) => {
                    // 1. Validate schedule exists
                    const scheduleRef = db.collection(Collections.SCHEDULES).doc(scheduleId);
                    const scheduleDoc = await transaction.get(scheduleRef);

                    if (!scheduleDoc.exists) {
                        throw new Error('NOT_FOUND:Schedule not found');
                    }
                    const schedule = scheduleDoc.data()!;

                    // 2. Verify all seat locks are valid
                    await this.validateSeatLocks(transaction, scheduleId, seatNumbers, userId);

                    // 3. Create booking data
                    const bookingData = this.buildBookingData({
                        scheduleId,
                        seatNumbers,
                        passengerDetails,
                        userId,
                        schedule
                    });

                    // 4. Save booking
                    const bookingRef = db.collection(Collections.BOOKINGS).doc();
                    bookingData.bookingId = bookingRef.id;
                    transaction.set(bookingRef, bookingData);

                    return bookingData;
                })
            );
        } catch (error: any) {
            console.error('Create booking error:', error.message);
            
            if (error.message.includes('VALIDATION_ERROR') || 
                error.message.includes('NOT_FOUND') || 
                error.message.includes('CONFLICT')) {
                throw error; // Re-throw business logic errors
            }
            
            throw new Error(`INTERNAL_ERROR:Failed to create booking: ${error.message}`);
        }
    }

    /**
     * Get booking by ID with authorization check
     */
    async getBookingById(bookingId: string, userId: string, isOperator: boolean = false): Promise<EnrichedBooking> {
        try {
            const bookingDoc = await this.monitor.measureDbOperation(
                'get_booking',
                db.collection(Collections.BOOKINGS).doc(bookingId).get()
            );

            if (!bookingDoc.exists) {
                throw new Error('NOT_FOUND:Booking not found');
            }

            const bookingData = bookingDoc.data()!;

            // Authorization check
            if (!isOperator && bookingData.userId !== userId) {
                throw new Error('FORBIDDEN:Access denied to this booking');
            }

            return this.enrichBookingData({
                id: bookingDoc.id,
                ...bookingData
            });
        } catch (error: any) {
            if (error.message.includes('NOT_FOUND') || error.message.includes('FORBIDDEN')) {
                throw error;
            }
            throw new Error(`INTERNAL_ERROR:Failed to retrieve booking: ${error.message}`);
        }
    }

    /**
     * Get bookings with filters and pagination
     */
    async getBookings(filters: BookingFilters): Promise<{
        bookings: EnrichedBooking[];
        hasMore: boolean;
        total: number;
    }> {
        try {
            const query = this.buildBookingsQuery(filters);
            
            const [bookingsSnap, totalCount]: [any, number] = await Promise.all([
                this.monitor.measureDbOperation('get_bookings', query.get()),
                this.getBookingsCount(filters)
            ]);

            if (bookingsSnap.empty) {
                return { bookings: [], hasMore: false, total: 0 };
            }

            // Enrich bookings with related data in parallel
            const bookings = await Promise.all(
                bookingsSnap.docs.map(async (doc: any) => {
                    return this.enrichBookingData({
                        id: doc.id,
                        ...doc.data()
                    });
                })
            );

            const limit = filters.limit || 20;
            const hasMore = bookingsSnap.size === limit;

            return { bookings, hasMore, total: totalCount };
        } catch (error: any) {
            console.error('Error fetching bookings:', error);
            throw new Error(`INTERNAL_ERROR:Failed to retrieve bookings: ${error.message}`);
        }
    }

    /**
     * Cancel booking with business rules
     */
    async cancelBooking(request: BookingCancelRequest): Promise<{
        success: boolean;
        refundEligible: boolean;
        refundAmount?: number;
        message: string;
    }> {
        const { bookingId, userId, reason } = request;

        try {
            return await db.runTransaction(async (transaction) => {
                const bookingRef = db.collection(Collections.BOOKINGS).doc(bookingId);
                const bookingDoc = await transaction.get(bookingRef);

                if (!bookingDoc.exists) {
                    throw new Error('NOT_FOUND:Booking not found');
                }

                const booking = bookingDoc.data()!;

                // Authorization check
                if (booking.userId !== userId) {
                    throw new Error('FORBIDDEN:Access denied');
                }

                // Status check
                if (booking.status === Constants.BOOKING_STATUS.CANCELLED) {
                    throw new Error('ALREADY_CANCELLED:Booking already cancelled');
                }

                if (booking.status === Constants.BOOKING_STATUS.REFUNDED) {
                    throw new Error('ALREADY_REFUNDED:Booking already refunded');
                }

                // Calculate refund eligibility
                const refundInfo = this.calculateRefundEligibility(booking);

                // Update booking status
                const updateData: any = {
                    status: refundInfo.refundEligible ? 
                        Constants.BOOKING_STATUS.REFUNDED : 
                        Constants.BOOKING_STATUS.CANCELLED,
                    updatedAt: Timestamp.now(),
                    cancellationReason: reason || 'User requested cancellation'
                };

                if (refundInfo.refundEligible) {
                    updateData.refundAmount = refundInfo.refundAmount;
                    updateData.refundedAt = Timestamp.now();
                }

                transaction.update(bookingRef, updateData);

                // Release seat locks
                await seatLockService.releaseSeats(booking.scheduleId, booking.seatNumbers, userId);

                return {
                    success: true,
                    refundEligible: refundInfo.refundEligible,
                    refundAmount: refundInfo.refundAmount,
                    message: refundInfo.refundEligible ? 
                        'Booking cancelled and refund processed' : 
                        'Booking cancelled (no refund due to policy)'
                };
            });
        } catch (error: any) {
            if (error.message.includes('NOT_FOUND') || 
                error.message.includes('FORBIDDEN') || 
                error.message.includes('ALREADY_')) {
                throw error;
            }
            throw new Error(`INTERNAL_ERROR:Failed to cancel booking: ${error.message}`);
        }
    }

    /**
     * Generate and retrieve ticket
     */
    async generateTicket(bookingId: string, userId: string): Promise<Buffer> {
        try {
            const booking = await this.getBookingById(bookingId, userId);

            if (booking.status !== Constants.BOOKING_STATUS.CONFIRMED) {
                throw new Error('INVALID_STATUS:Ticket only available for confirmed bookings');
            }

            // Get additional data needed for ticket generation
            const [busData, routeData] = await Promise.all([
                this.getBusData(booking.busId),
                this.getRouteData(booking.routeId)
            ]);

            return await ticketService.generateTicketPDF(
                booking, 
                busData || {}, 
                routeData || {}
            );
        } catch (error: any) {
            if (error.message.includes('NOT_FOUND') || 
                error.message.includes('FORBIDDEN') || 
                error.message.includes('INVALID_STATUS')) {
                throw error;
            }
            throw new Error(`INTERNAL_ERROR:Failed to generate ticket: ${error.message}`);
        }
    }

    /**
     * Get bookings for a specific schedule
     */
    async getScheduleBookings(scheduleId: string, operatorId?: string): Promise<EnrichedBooking[]> {
        try {
            let query: any = db.collection(Collections.BOOKINGS)
                .where('scheduleId', '==', scheduleId);

            if (operatorId) {
                query = query.where('operatorId', '==', operatorId);
            }

            const bookingsSnap: any = await this.monitor.measureDbOperation(
                'get_schedule_bookings',
                query.get()
            );

            if (bookingsSnap.empty) {
                return [];
            }

            const bookings = await Promise.all(
                bookingsSnap.docs.map(async (doc: any) => {
                    return this.enrichBookingData({
                        id: doc.id,
                        ...doc.data()
                    });
                })
            );

            return bookings.sort((a: any, b: any) =>
                new Date(b.bookedAt).getTime() - new Date(a.bookedAt).getTime()
            );
        } catch (error: any) {
            console.error('Error fetching schedule bookings:', error);
            throw new Error(`INTERNAL_ERROR:Failed to retrieve schedule bookings: ${error.message}`);
        }
    }

    // Private helper methods

    private async validateSeatLocks(transaction: any, scheduleId: string, seatNumbers: number[], userId: string): Promise<void> {
        const seatsRef = db.collection(Collections.SEATS);
        const now = Timestamp.now();

        for (const seatNumber of seatNumbers) {
            const seatDocRef = seatsRef.doc(`${scheduleId}_${seatNumber}`);
            const seatDoc = await transaction.get(seatDocRef);

            if (!seatDoc.exists) {
                throw new Error(`CONFLICT:Seat ${seatNumber} not found`);
            }

            const seatData = seatDoc.data()!;
            const isExpired = seatData.lockExpiry ? 
                seatData.lockExpiry.toMillis() < now.toMillis() : false;

            if (seatData.status !== Constants.SEAT_STATUS.LOCKED || 
                seatData.lockedBy !== userId || 
                isExpired) {
                throw new Error(`CONFLICT:Seat ${seatNumber} lock is invalid or expired`);
            }
        }
    }

    private buildBookingData(params: {
        scheduleId: string;
        seatNumbers: number[];
        passengerDetails: any;
        userId: string;
        schedule: any;
    }): any {
        const { scheduleId, seatNumbers, passengerDetails, userId, schedule } = params;
        const now = Timestamp.now();
        const totalAmount = schedule.pricePerSeat * seatNumbers.length;
        const ticketNumber = `TICK-${new Date().getFullYear()}-${Date.now().toString().slice(-6)}`;

        return {
            userId,
            scheduleId,
            busId: schedule.busId,
            routeId: schedule.routeId,
            operatorId: schedule.operatorId,
            seatNumbers,
            passengerDetails,
            totalAmount,
            status: Constants.BOOKING_STATUS.PENDING,
            ticketNumber,
            bookedAt: now,
            travelDate: schedule.departureTime,
            updatedAt: now,
        };
    }

    private async enrichBookingData(booking: any): Promise<EnrichedBooking> {
        try {
            // Fetch related data in parallel for better performance
            const [schedule, route, bus] = await Promise.all([
                this.getScheduleData(booking.scheduleId),
                this.getRouteData(booking.routeId),
                this.getBusData(booking.busId)
            ]);

            return {
                ...booking,
                bookedAt: booking.bookedAt?.toDate?.()?.toISOString() || booking.bookedAt,
                travelDate: booking.travelDate?.toDate?.()?.toISOString() || booking.travelDate,
                updatedAt: booking.updatedAt?.toDate?.()?.toISOString() || booking.updatedAt,
                schedule,
                route,
                bus
            };
        } catch (error) {
            console.error('Error enriching booking data:', error);
            // Return booking without enrichment if there's an error
            return {
                ...booking,
                bookedAt: booking.bookedAt?.toDate?.()?.toISOString() || booking.bookedAt,
                travelDate: booking.travelDate?.toDate?.()?.toISOString() || booking.travelDate,
                updatedAt: booking.updatedAt?.toDate?.()?.toISOString() || booking.updatedAt,
            };
        }
    }

    private async getScheduleData(scheduleId: string): Promise<any> {
        try {
            const doc = await db.collection(Collections.SCHEDULES).doc(scheduleId).get();
            return doc.exists ? { id: doc.id, ...doc.data() } : null;
        } catch (error) {
            console.error('Error fetching schedule:', error);
            return null;
        }
    }

    private async getRouteData(routeId: string): Promise<any> {
        try {
            const doc = await db.collection(Collections.ROUTES).doc(routeId).get();
            return doc.exists ? { id: doc.id, ...doc.data() } : null;
        } catch (error) {
            console.error('Error fetching route:', error);
            return null;
        }
    }

    private async getBusData(busId: string): Promise<any> {
        try {
            const doc = await db.collection(Collections.BUSES).doc(busId).get();
            return doc.exists ? { id: doc.id, ...doc.data() } : null;
        } catch (error) {
            console.error('Error fetching bus:', error);
            return null;
        }
    }

    private buildBookingsQuery(filters: BookingFilters): any {
        let query: any = db.collection(Collections.BOOKINGS);

        if (filters.userId) {
            query = query.where('userId', '==', filters.userId);
        }

        if (filters.operatorId) {
            query = query.where('operatorId', '==', filters.operatorId);
        }

        if (filters.scheduleId) {
            query = query.where('scheduleId', '==', filters.scheduleId);
        }

        if (filters.status) {
            query = query.where('status', '==', filters.status);
        }

        if (filters.startDate) {
            const startTimestamp = Timestamp.fromDate(new Date(filters.startDate));
            query = query.where('bookedAt', '>=', startTimestamp);
        }

        if (filters.endDate) {
            const endTimestamp = Timestamp.fromDate(new Date(filters.endDate));
            query = query.where('bookedAt', '<=', endTimestamp);
        }

        query = query.orderBy('bookedAt', 'desc');

        if (filters.limit) {
            query = query.limit(filters.limit);
        }

        if (filters.offset) {
            query = query.offset(filters.offset);
        }

        return query;
    }

    private async getBookingsCount(filters: BookingFilters): Promise<number> {
        try {
            // Create a count query (excluding limit and offset)
            const countFilters = { ...filters };
            delete countFilters.limit;
            delete countFilters.offset;
            
            const query = this.buildBookingsQuery(countFilters);
            const snapshot = await query.get();
            return snapshot.size;
        } catch (error) {
            console.error('Error getting bookings count:', error);
            return 0;
        }
    }

    private calculateRefundEligibility(booking: any): {
        refundEligible: boolean;
        refundAmount: number;
    } {
        const bookedAt = booking.bookedAt?.toDate() || new Date(booking.bookedAt);
        const travelDate = booking.travelDate?.toDate() || new Date(booking.travelDate);
        const now = new Date();
        
        // Check if within cancellation window (1 hour after booking)
        const cancellationDeadline = new Date(bookedAt.getTime() + (Constants.CANCELLATION_WINDOW_HOURS * 60 * 60 * 1000));
        const isWithinCancellationWindow = now <= cancellationDeadline;
        
        // Also check if travel date hasn't passed
        const isTravelDateValid = travelDate > now;
        
        const refundEligible = isWithinCancellationWindow && isTravelDateValid;
        const refundAmount = refundEligible ? booking.totalAmount : 0;

        return { refundEligible, refundAmount };
    }
}

export const bookingService = new BookingService();