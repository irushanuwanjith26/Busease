import { Response } from 'express';
import { AuthenticatedRequest } from '../middleware/auth.middleware';
import { db, Collections } from '../config/firebase.config';
import { responseSuccess, responseError } from '../utils/response.util';
import { Timestamp } from 'firebase-admin/firestore';

export class AdminController {
    /**
     * Get all operators for verification
     */
    async getOperators(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const operatorsSnap = await db.collection(Collections.OPERATORS).get();
            const operators = operatorsSnap.docs.map(doc => doc.data());
            res.json(responseSuccess(operators));
        } catch (error: any) {
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    /**
     * Verify an operator
     */
    async verifyOperator(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { operatorId, status } = req.body;

            if (!operatorId || !status) {
                res.status(400).json(responseError('BAD_REQUEST', 'Missing operatorId or status'));
                return;
            }

            // operatorId is userId in our 1:1 mapping
            const opRef = db.collection(Collections.OPERATORS).doc(operatorId);
            const doc = await opRef.get();
            
            if (!doc.exists) {
                 res.status(404).json(responseError('NOT_FOUND', 'Operator not found'));
                 return;
            }

            await opRef.update({
                isVerified: status === 'verified',
            });

            res.json(responseSuccess({ message: `Operator status updated to ${status}` }));
        } catch (error: any) {
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    /**
     * Get platform analytics
     */
    async getAnalytics(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const bookingsSnap = await db.collection(Collections.BOOKINGS).get();
            const totalBookings = bookingsSnap.size;

            let totalRevenue = 0;
            bookingsSnap.docs.forEach(doc => {
                const data = doc.data();
                if (data.status === 'confirmed') {
                    totalRevenue += data.totalAmount;
                }
            });

            res.json(responseSuccess({
                totalBookings,
                totalRevenue,
                activeOperators: (await db.collection(Collections.USERS).where('role', '==', 'operator').get()).size,
            }));
        } catch (error: any) {
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }
}

export const adminController = new AdminController();
