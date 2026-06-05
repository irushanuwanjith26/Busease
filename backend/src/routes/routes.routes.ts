import { Router } from 'express';
import { routesController } from '../controllers/routes.controller';
import { verifyToken } from '../middleware/auth.middleware';

const router = Router();

// Public routes - no authentication required for viewing routes
router.get('/', (req, res) => routesController.getRoutes(req, res));
router.get('/search', (req, res) => routesController.searchRoutes(req, res));
router.get('/:routeId', (req, res) => routesController.getRouteById(req, res));

// Operator-specific routes (public for now, but can be restricted later)
router.get('/operator/:operatorId', (req, res) => routesController.getOperatorRoutes(req, res));

// Protected routes - require authentication (operator/admin only)
router.post('/', verifyToken, (req, res) => routesController.createRoute(req as any, res));
router.put('/:routeId', verifyToken, (req, res) => routesController.updateRoute(req as any, res));
router.delete('/:routeId', verifyToken, (req, res) => routesController.deleteRoute(req as any, res));

export default router;