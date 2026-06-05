import { Response } from 'express';
import { AuthenticatedRequest } from '../middleware/auth.middleware';
import { responseSuccess, responseError } from '../utils/response.util';
import { bookingService, BookingCreateRequest, BookingCancelRequest, BookingFilters } from '../services/booking.service';
import { seatLockService } from '../services/seat-lock.service';
import { PerformanceMonitor } from '../utils/performance.util';

export class BookingController {
    private monitor = PerformanceMonitor.getInstance();

    /**
     * Lock seats temporarily
     */
    async lockSeats(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { scheduleId, seatNumbers } = req.body;
            const userId = req.user!.uid as string;

            if (!scheduleId || !seatNumbers || seatNumbers.length === 0) {
                res.status(400).json(
                    responseError('VALIDATION_ERROR', 'Schedule ID and seat numbers are required')
                );
                return;
            }

            const result = await seatLockService.lockSeats(scheduleId, seatNumbers, userId);

            if (!result.success) {
                res.status(409).json(responseError('SEAT_UNAVAILABLE', result.message || 'Seats unavailable'));
                return;
            }

            res.status(200).json(
                responseSuccess({
                    locked: true,
                    message: result.message,
                    expiresAt: new Date(Date.now() + 300 * 1000), // 5 minutes
                })
            );
        } catch (error: any) {
            console.error('Lock seats error:', error);
            res.status(500).json(
                responseError('INTERNAL_ERROR', error.message || 'Failed to lock seats')
            );
        }
    }

    /**
     * Create a new booking
     */
    async createBooking(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const userId = req.user!.uid as string;
            const bookingRequest: BookingCreateRequest = {
                ...req.body,
                userId
            };

            const booking = await bookingService.createBooking(bookingRequest);
            res.status(201).json(responseSuccess(booking));
        } catch (error: any) {
            console.error('Create booking error:', error.message);

            if (error.message.includes('VALIDATION_ERROR')) {
                res.status(400).json(responseError('VALIDATION_ERROR', error.message.split(':')[1]));
            } else if (error.message.includes('SEAT_UNAVAILABLE')) {
                res.status(409).json(responseError('SEAT_UNAVAILABLE', error.message.split(':')[1]));
            } else if (error.message.includes('INSUFFICIENT_SEATS')) {
                res.status(409).json(responseError('INSUFFICIENT_SEATS', error.message.split(':')[1]));
            } else {
                res.status(500).json(responseError('INTERNAL_ERROR', 'Failed to create booking'));
            }
        }
    }

    /**
     * Get booking by ID
     */
    async getBooking(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const bookingId = req.params.bookingId;
            const userId = req.user!.uid as string;

            const booking = await bookingService.getBookingById(bookingId, userId, req.user!.role === 'admin');
            res.status(200).json(responseSuccess(booking));
        } catch (error: any) {
            console.error('Get booking error:', error.message);

            if (error.message.includes('NOT_FOUND')) {
                res.status(404).json(responseError('NOT_FOUND', error.message.split(':')[1]));
            } else if (error.message.includes('FORBIDDEN')) {
                res.status(403).json(responseError('FORBIDDEN', error.message.split(':')[1]));
            } else {
                res.status(500).json(responseError('INTERNAL_ERROR', 'Failed to retrieve booking'));
            }
        }
    }

    /**
     * Get user's bookings
     */
    async getUserBookings(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const userId = req.params.userId;

            // Check authorization
            if (userId !== req.user!.uid && req.user!.role !== 'admin') {
                res.status(403).json(responseError('FORBIDDEN', 'Access denied'));
                return;
            }

            const filters: BookingFilters = {
                userId,
                ...req.query
            };

            const result = await bookingService.getBookings(filters);
            res.status(200).json(responseSuccess(result));
        } catch (error: any) {
            console.error('Get user bookings error:', error);
            res.status(500).json(
                responseError('INTERNAL_ERROR', error.message || 'Failed to fetch bookings')
            );
        }
    }

    /**
     * Cancel booking
     */
    async cancelBooking(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { bookingId, reason } = req.body;
            const userId = req.user!.uid as string;

            if (!bookingId) {
                res.status(400).json(responseError('VALIDATION_ERROR', 'Booking ID is required'));
                return;
            }

            const cancelRequest: BookingCancelRequest = {
                bookingId,
                userId,
                reason
            };

            const result = await bookingService.cancelBooking(cancelRequest);
            res.status(200).json(responseSuccess(result));
        } catch (error: any) {
            console.error('Cancel booking error:', error.message);

            if (error.message.includes('NOT_FOUND')) {
                res.status(404).json(responseError('NOT_FOUND', error.message.split(':')[1]));
            } else if (error.message.includes('FORBIDDEN')) {
                res.status(403).json(responseError('FORBIDDEN', error.message.split(':')[1]));
            } else if (error.message.includes('INVALID_STATUS')) {
                res.status(400).json(responseError('INVALID_STATUS', error.message.split(':')[1]));
            } else {
                res.status(500).json(responseError('INTERNAL_ERROR', 'Failed to cancel booking'));
            }
        }
    }

    /**
     * Get operator bookings (admin/operator only)
     */
    async getOperatorBookings(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const filters: BookingFilters = {
                operatorId: req.query.operatorId as string,
                ...req.query
            };

            const result = await bookingService.getBookings(filters);
            res.status(200).json(responseSuccess(result));
        } catch (error: any) {
            console.error('Get operator bookings error:', error);
            res.status(500).json(
                responseError('INTERNAL_ERROR', error.message || 'Failed to fetch operator bookings')
            );
        }
    }

    /**
     * Download booking ticket
     */
    async downloadTicket(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const bookingId = req.params.bookingId;
            const userId = req.user!.uid as string;

            const ticketBuffer = await bookingService.generateTicket(bookingId, userId);

            res.setHeader('Content-Type', 'application/pdf');
            res.setHeader('Content-Disposition', `attachment; filename=ticket-${bookingId}.pdf`);
            res.send(ticketBuffer);
        } catch (error: any) {
            console.error('Get ticket error:', error.message);

            if (error.message.includes('NOT_FOUND')) {
                res.status(404).json(responseError('NOT_FOUND', error.message.split(':')[1]));
            } else if (error.message.includes('FORBIDDEN')) {
                res.status(403).json(responseError('FORBIDDEN', error.message.split(':')[1]));
            } else if (error.message.includes('INVALID_STATUS')) {
                res.status(400).json(responseError('INVALID_STATUS', error.message.split(':')[1]));
            } else {
                res.status(500).json(responseError('INTERNAL_ERROR', 'Failed to generate ticket'));
            }
        }
    }

    /**
     * Get bookings for a schedule (admin/operator only)
     */
    async getScheduleBookings(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const scheduleId = req.params.scheduleId;

            // Authorization check is done in middleware for operator/admin routes

            const bookings = await bookingService.getScheduleBookings(scheduleId);
            res.status(200).json(responseSuccess(bookings));
        } catch (error: any) {
            console.error('Get schedule bookings error:', error);
            res.status(500).json(
                responseError('INTERNAL_ERROR', error.message || 'Failed to fetch schedule bookings')
            );
        }
    }
}

// Export singleton instance
export const bookingController = new BookingController();
