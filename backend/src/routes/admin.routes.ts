import { Router } from 'express';
import { adminController } from '../controllers/admin.controller';
import { verifyToken, requireRole } from '../middleware/auth.middleware';

const router = Router();

// Admin routes (Operators are admins in this system)
router.use(verifyToken);
router.use(requireRole(['operator'])); // Changed from 'admin' to 'operator'

router.get('/operators', (req, res) => adminController.getOperators(req as any, res));
router.post('/operators/verify', (req, res) => adminController.verifyOperator(req as any, res));
router.get('/analytics', (req, res) => adminController.getAnalytics(req as any, res));

export default router;
