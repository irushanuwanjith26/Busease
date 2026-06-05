import { Router } from 'express';
import { operatorController } from '../controllers/operator.controller';
import { verifyToken, requireRole } from '../middleware/auth.middleware';

const router = Router();

// Operator routes (Must be authenticated and have operator role)
// Note: Operators are admins in this system
router.use(verifyToken);
router.use(requireRole(['operator']));

// Platform Management (admin functions)
router.get('/', (req, res) => operatorController.getAllOperators(req as any, res)); // Get all operators
router.post('/verify', (req, res) => operatorController.verifyOperator(req as any, res)); // Verify operator

// Bus Management
router.get('/buses', (req, res) => operatorController.getBuses(req as any, res)); // Get operator's buses
router.post('/buses', (req, res) => operatorController.registerBus(req as any, res)); // Register new bus
router.put('/buses/:busId', (req, res) => operatorController.updateBus(req as any, res)); // Update bus
router.delete('/buses/:busId', (req, res) => operatorController.deleteBus(req as any, res)); // Delete bus

// Schedule Management
router.get('/schedules', (req, res) => operatorController.getSchedules(req as any, res));
router.post('/schedules', (req, res) => operatorController.createSchedule(req as any, res));
router.put('/schedules/:scheduleId', (req, res) => operatorController.updateSchedule(req as any, res));
router.delete('/schedules/:scheduleId', (req, res) => operatorController.deleteSchedule(req as any, res));

// Seat Management
router.get('/schedules/:scheduleId/seats', (req, res) => operatorController.getScheduleSeats(req as any, res));

// Booking Management
router.get('/bookings', (req, res) => operatorController.getBookings(req as any, res));

// Debug route (temporary)
router.get('/debug/bookings', (req, res) => operatorController.debugBookings(req as any, res));

// Analytics and Revenue
router.get('/analytics', (req, res) => operatorController.getAnalytics(req as any, res));
router.get('/revenue-report', (req, res) => operatorController.getRevenueReport(req as any, res));

// Profile Management
router.post('/profile', (req, res) => operatorController.createProfile(req as any, res));

// Notifications
router.post('/notifications/send', (req, res) => operatorController.sendNotification(req as any, res));
router.get('/notifications/templates', (req, res) => operatorController.getNotificationTemplates(req as any, res));

export default router;
