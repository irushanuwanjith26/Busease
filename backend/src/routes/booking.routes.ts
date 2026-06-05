import { Router } from 'express';
import { bookingController } from '../controllers/booking.controller';
import { verifyToken } from '../middleware/auth.middleware';

const router = Router();

// All booking routes require authentication
router.use(verifyToken);

// Lock seats temporarily
router.post('/lock-seats', (req, res) => bookingController.lockSeats(req as any, res));

// Create booking
router.post('/create', (req, res) => bookingController.createBooking(req as any, res));

// Get user bookings
router.get('/user/:userId', (req, res) => bookingController.getUserBookings(req as any, res));

// Get operator bookings (for operators/admins)
router.get('/operator/all', (req, res) => bookingController.getOperatorBookings(req as any, res));

// Get bookings for specific schedule
router.get('/schedule/:scheduleId', (req, res) => bookingController.getScheduleBookings(req as any, res));

// Cancel booking
router.post('/cancel', (req, res) => bookingController.cancelBooking(req as any, res));

// Get single booking
router.get('/:bookingId', (req, res) => bookingController.getBooking(req as any, res));

// Download ticket
router.get('/:bookingId/download', (req, res) => bookingController.downloadTicket(req as any, res));

export default router;
