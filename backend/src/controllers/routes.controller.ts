import { Request, Response } from 'express';
import { db, Collections } from '../config/firebase.config';
import { responseSuccess, responseError } from '../utils/response.util';
import { AuthenticatedRequest } from '../middleware/auth.middleware';
import { Timestamp } from 'firebase-admin/firestore';

export class RoutesController {
    /**
     * Get all routes
     */
    async getRoutes(req: Request, res: Response): Promise<void> {
        try {
            console.log('Fetching all routes');

            const routesSnap = await db.collection(Collections.ROUTES).get();
            const routes = routesSnap.docs.map(doc => ({
                id: doc.id,
                ...doc.data()
            }));

            // Sort by routeName
            routes.sort((a: any, b: any) => {
                const nameA = a.routeName || '';
                const nameB = b.routeName || '';
                return nameA.localeCompare(nameB);
            });

            console.log(`Successfully fetched ${routes.length} routes`);
            res.status(200).json(responseSuccess(routes));
        } catch (error: any) {
            console.error('Error in getRoutes:', error);
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    /**
     * Get route by ID
     */
    async getRouteById(req: Request, res: Response): Promise<void> {
        try {
            const { routeId } = req.params;

            if (!routeId) {
                res.status(400).json(responseError('BAD_REQUEST', 'Route ID is required'));
                return;
            }

            const routeDoc = await db.collection(Collections.ROUTES).doc(routeId).get();

            if (!routeDoc.exists) {
                res.status(404).json(responseError('NOT_FOUND', 'Route not found'));
                return;
            }

            const route = {
                id: routeDoc.id,
                ...routeDoc.data()
            };

            res.status(200).json(responseSuccess(route));
        } catch (error: any) {
            console.error('Error in getRouteById:', error);
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    /**
     * Search routes by origin and destination
     */
    async searchRoutes(req: Request, res: Response): Promise<void> {
        try {
            const { origin, destination, date } = req.query;

            console.log('Searching routes with:', { origin, destination, date });

            let routesQuery: any = db.collection(Collections.ROUTES);

            // Apply filters
            if (origin) {
                routesQuery = routesQuery.where('origin', '==', origin);
            }
            if (destination) {
                routesQuery = routesQuery.where('destination', '==', destination);
            }

            const routesSnap = await routesQuery.get();
            let routes = routesSnap.docs.map((doc:any) => ({
                id: doc.id,
                ...doc.data()
            }));

            // If both origin and destination are provided and no results,
            // try a more flexible search
            if (origin && destination && routes.length === 0) {
                console.log('Exact match failed, trying flexible search');
                const allRoutesSnap = await db.collection(Collections.ROUTES).get();
                
                routes = allRoutesSnap.docs
                    .map(doc => ({
                        id: doc.id,
                        ...doc.data()
                    }))
                    .filter((route: any) => {
                        const routeOrigin = route.origin?.toLowerCase() || '';
                        const routeDestination = route.destination?.toLowerCase() || '';
                        const searchOrigin = (origin as string).toLowerCase();
                        const searchDestination = (destination as string).toLowerCase();

                        return routeOrigin.includes(searchOrigin) && 
                               routeDestination.includes(searchDestination);
                    });
            }

            // If date is provided, we could also filter schedules for that date
            if (date && routes.length > 0) {
                // Get schedules for the selected date
                const routeIds = routes.map((route: any) => route.id);
                const schedulesQuery = db.collection(Collections.SCHEDULES)
                    .where('routeId', 'in', routeIds.slice(0, 10)); // Firestore 'in' limit

                const schedulesSnap = await schedulesQuery.get();
                const schedules = schedulesSnap.docs.map(doc => doc.data());

                // Add schedule information to routes
                routes = routes.map((route: any) => ({
                    ...route,
                    schedules: schedules.filter((schedule: any) => schedule.routeId === route.id)
                }));
            }

            console.log(`Found ${routes.length} routes matching search criteria`);
            res.status(200).json(responseSuccess(routes));
        } catch (error: any) {
            console.error('Error in searchRoutes:', error);
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    /**
     * Create a new route (operator/admin only)
     */
    async createRoute(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { routeName, origin, destination, distance } = req.body;
            const userId = req.user!.uid;

            // Validate required fields
            if (!routeName || !origin || !destination || distance === undefined) {
                res.status(400).json(responseError('BAD_REQUEST', 'Missing required fields: routeName, origin, destination, distance'));
                return;
            }

            // Validate distance is a positive number
            if (typeof distance !== 'number') {
                res.status(400).json(responseError('BAD_REQUEST', 'Distance must be a valid number'));
                return;
            }

            if (distance <= 0) {
                res.status(400).json(responseError('BAD_REQUEST', 'Distance must be greater than 0. Negative values and zero are not allowed'));
                return;
            }

            // Check if route with same origin and destination already exists
            const existingRouteSnap = await db.collection(Collections.ROUTES)
                .where('origin', '==', origin.trim())
                .where('destination', '==', destination.trim())
                .get();

            if (existingRouteSnap.size > 0) {
                res.status(400).json(responseError('BAD_REQUEST', 'Route with same origin and destination already exists'));
                return;
            }

            console.log(`Creating new route: ${routeName} (${origin} -> ${destination})`);

            const routeData = {
                routeId: '', // Will be set after document creation
                routeName: routeName.trim(),
                origin: origin.trim(),
                destination: destination.trim(),
                distance,
                createdBy: userId,
                createdAt: Timestamp.now(),
                updatedAt: Timestamp.now(),
            };

            const routeRef = await db.collection(Collections.ROUTES).add(routeData);
            await routeRef.update({ routeId: routeRef.id });

            const newRoute = { ...routeData, routeId: routeRef.id };
            console.log(`Route created successfully with ID: ${routeRef.id}`);
            
            res.status(201).json(responseSuccess(newRoute));
        } catch (error: any) {
            console.error('Error in createRoute:', error);
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    /**
     * Update an existing route (operator/admin only)
     */
    async updateRoute(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { routeId } = req.params;
            const { routeName, origin, destination, distance } = req.body;
            const userId = req.user!.uid;

            if (!routeId) {
                res.status(400).json(responseError('BAD_REQUEST', 'Route ID is required'));
                return;
            }

            // Validate required fields
            if (!routeName || !origin || !destination || distance === undefined) {
                res.status(400).json(responseError('BAD_REQUEST', 'Missing required fields: routeName, origin, destination, distance'));
                return;
            }

            // Validate distance is a positive number
            if (typeof distance !== 'number') {
                res.status(400).json(responseError('BAD_REQUEST', 'Distance must be a valid number'));
                return;
            }

            if (distance <= 0) {
                res.status(400).json(responseError('BAD_REQUEST', 'Distance must be greater than 0. Negative values and zero are not allowed'));
                return;
            }

            const routeDoc = await db.collection(Collections.ROUTES).doc(routeId).get();
            if (!routeDoc.exists) {
                res.status(404).json(responseError('NOT_FOUND', 'Route not found'));
                return;
            }

            // Check if another route with same origin and destination already exists (excluding current route)
            const existingRouteSnap = await db.collection(Collections.ROUTES)
                .where('origin', '==', origin.trim())
                .where('destination', '==', destination.trim())
                .get();

            const conflictingRoute = existingRouteSnap.docs.find(doc => doc.id !== routeId);
            if (conflictingRoute) {
                res.status(400).json(responseError('BAD_REQUEST', 'Another route with same origin and destination already exists'));
                return;
            }

            console.log(`Updating route ${routeId}: ${routeName} (${origin} -> ${destination})`);

            const updateData = {
                routeName: routeName.trim(),
                origin: origin.trim(),
                destination: destination.trim(),
                distance,
                updatedBy: userId,
                updatedAt: Timestamp.now(),
            };

            await routeDoc.ref.update(updateData);

            const updatedRoute = {
                routeId,
                ...routeDoc.data(),
                ...updateData,
            };
            
            console.log(`Route ${routeId} updated successfully`);
            res.status(200).json(responseSuccess(updatedRoute));
        } catch (error: any) {
            console.error('Error in updateRoute:', error);
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    /**
     * Delete a route (operator/admin only)
     */
    async deleteRoute(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { routeId } = req.params;
            const userId = req.user!.uid;

            if (!routeId) {
                res.status(400).json(responseError('BAD_REQUEST', 'Route ID is required'));
                return;
            }

            const routeDoc = await db.collection(Collections.ROUTES).doc(routeId).get();
            if (!routeDoc.exists) {
                res.status(404).json(responseError('NOT_FOUND', 'Route not found'));
                return;
            }

            // Check if there are any active schedules using this route
            const activeSchedulesSnap = await db.collection(Collections.SCHEDULES)
                .where('routeId', '==', routeId)
                .where('status', 'in', ['scheduled', 'in-transit'])
                .get();

            if (activeSchedulesSnap.size > 0) {
                res.status(400).json(responseError('BAD_REQUEST', 'Cannot delete route: Active schedules exist for this route'));
                return;
            }

            console.log(`Deleting route ${routeId}`);

            await routeDoc.ref.delete();
            
            console.log(`Route ${routeId} deleted successfully`);
            res.status(200).json(responseSuccess({ deleted: true, routeId }));
        } catch (error: any) {
            console.error('Error in deleteRoute:', error);
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    /**
     * Get routes for a specific operator
     */
    async getOperatorRoutes(req: Request, res: Response): Promise<void> {
        try {
            const { operatorId } = req.params;

            if (!operatorId) {
                res.status(400).json(responseError('BAD_REQUEST', 'Operator ID is required'));
                return;
            }

            console.log(`Fetching routes for operator ${operatorId}`);

            // For now, return all routes since operators can use any route
            // In future, you might want to filter by operator's created routes
            const routesSnap = await db.collection(Collections.ROUTES).get();
            const routes = routesSnap.docs.map(doc => ({
                id: doc.id,
                ...doc.data()
            }));

            // Sort by routeName
            routes.sort((a: any, b: any) => {
                const nameA = a.routeName || '';
                const nameB = b.routeName || '';
                return nameA.localeCompare(nameB);
            });

            console.log(`Successfully fetched ${routes.length} routes for operator ${operatorId}`);
            res.status(200).json(responseSuccess(routes));
        } catch (error: any) {
            console.error('Error in getOperatorRoutes:', error);
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }
}

export const routesController = new RoutesController();