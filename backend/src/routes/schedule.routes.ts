import { Router } from 'express';
import { scheduleController } from '../controllers/schedule.controller';
import { verifyToken } from '../middleware/auth.middleware';

const router = Router();

// Public routes
router.get('/search', (req, res) => scheduleController.searchSchedules(req, res));
router.get('/:scheduleId', (req, res) => scheduleController.getScheduleDetails(req, res));

// Protected routes (operator only)
router.post('/create', verifyToken, (req, res) => scheduleController.createSchedule(req as any, res));

export default router;
