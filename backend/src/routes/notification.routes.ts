import { Router } from 'express';
import { notificationController } from '../controllers/notification.controller';
import { verifyToken } from '../middleware/auth.middleware';

const router = Router();

// All notification routes require authentication
router.use(verifyToken);

// Send notification (for operators)
router.post('/send', (req, res) => notificationController.sendNotification(req as any, res));

// Get notifications history
router.get('/', (req, res) => notificationController.getNotifications(req as any, res));

// Get notification templates
router.get('/templates', (req, res) => notificationController.getTemplates(req as any, res));

// Mark notification as read
router.put('/:notificationId/read', (req, res) => notificationController.markAsRead(req as any, res));

// Mark all notifications as read
router.put('/mark-all-read', (req, res) => notificationController.markAllAsRead(req as any, res));

// Delete notification
router.delete('/:notificationId', (req, res) => notificationController.deleteNotification(req as any, res));

export default router;