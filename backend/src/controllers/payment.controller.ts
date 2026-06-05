import { Response } from 'express';
import { AuthenticatedRequest } from '../middleware/auth.middleware';
import { paymentService } from '../services/payment.service';
import { emailService } from '../services/email.service';
import { seatLockService } from '../services/seat-lock.service';
import { db, Collections } from '../config/firebase.config';
import { PayHereConfig } from '../config/payhere.config';
import { Timestamp } from 'firebase-admin/firestore';
import { responseSuccess, responseError } from '../utils/response.util';
import { Constants } from '../config/constants';

export class PaymentController {
    async initiatePayment(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { bookingId, amount } = req.body;
            const userId = req.user!.uid;

            if (!bookingId || !amount) {
                res.status(400).json(responseError('VALIDATION_ERROR', 'Booking ID and amount are required'));
                return;
            }

            const bookingDoc = await db.collection(Collections.BOOKINGS).doc(bookingId).get();
            if (!bookingDoc.exists) {
                res.status(404).json(responseError('NOT_FOUND', 'Booking not found'));
                return;
            }

            const bookingData = bookingDoc.data()!;
            if (bookingData.userId !== userId) {
                res.status(403).json(responseError('FORBIDDEN', 'Access denied'));
                return;
            }

            const paymentId = await paymentService.createPendingPayment(userId, bookingId, amount);
            const hash = paymentService.generatePayHereHash(paymentId, amount);

            await bookingDoc.ref.update({
                paymentId,
                updatedAt: Timestamp.now(),
            });

            res.status(200).json(responseSuccess({
                paymentId,
                amount,
                hash,
                merchantId: PayHereConfig.MERCHANT_ID,
                currency: PayHereConfig.CURRENCY,
            }));
        } catch (error: any) {
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    async handleWebhook(req: any, res: Response): Promise<void> {
        try {
            const notificationData = req.body;
            await paymentService.handlePaymentNotification(notificationData);
            res.status(200).send('OK');
        } catch (error: any) {
            console.error('Webhook error:', error);
            res.status(200).send('OK'); // Always return 200 to PayHere to stop retries
        }
    }

    async processRefund(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { bookingId, reason } = req.body;
            const userId = req.user!.uid;

            const bookingDoc = await db.collection(Collections.BOOKINGS).doc(bookingId).get();
            if (!bookingDoc.exists || bookingDoc.data()?.userId !== userId) {
                res.status(404).json(responseError('NOT_FOUND', 'Booking not found or access denied'));
                return;
            }

            const bookingData = bookingDoc.data()!;
            const result = await paymentService.processRefund(bookingId, bookingData.bookedAt, reason);

            if (result.success) {
                await bookingDoc.ref.update({
                    status: Constants.BOOKING_STATUS.REFUNDED,
                    updatedAt: Timestamp.now(),
                });
                await seatLockService.releaseSeats(bookingData.scheduleId, bookingData.seatNumbers, userId);
            }

            res.json(responseSuccess(result));
        } catch (error: any) {
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    async cleanupPayment(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { paymentId } = req.params;
            const userId = req.user!.uid;

            const result = await paymentService.cleanupPayment(paymentId, userId);
            res.status(200).json(responseSuccess({ success: result }));
        } catch (error: any) {
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    async confirmPayment(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { paymentId } = req.body;
            const userId = req.user!.uid;

            if (!paymentId) {
                res.status(400).json(responseError('VALIDATION_ERROR', 'Payment ID is required'));
                return;
            }

            const success = await paymentService.confirmPayment(paymentId, userId);
            if (success) {
                res.status(200).json(responseSuccess({ success: true }));
            } else {
                res.status(400).json(responseError('CONFIRMATION_FAILED', 'Failed to confirm payment'));
            }
        } catch (error: any) {
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    async getPayments(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const operatorId = req.user!.uid;
            const { status, limit = 50, offset = 0 } = req.query;
            const startTime = Date.now();

            console.log(`Admin ${operatorId} fetching all payment history`, { status, limit, offset });

            // Validate pagination parameters
            const limitNum = Math.min(Number(limit) || 50, 100); // Cap at 100
            const offsetNum = Number(offset) || 0;

            // Since operators are admins, get ALL payments regardless of ownership
            let paymentsQuery: any = db.collection(Collections.PAYMENTS);

            // Apply status filter if provided (but not 'all')
            if (status && status !== 'all') {
                paymentsQuery = paymentsQuery.where('status', '==', status);
            }

            // Order by creation date (most recent first) and apply pagination
            paymentsQuery = paymentsQuery
                .orderBy('createdAt', 'desc')
                .limit(limitNum);

            if (offsetNum > 0) {
                paymentsQuery = paymentsQuery.offset(offsetNum);
            }

            const paymentsSnap = await paymentsQuery.get();
            const payments = [];

            if (!paymentsSnap.empty) {
                // Process payments in batch for better performance
                const paymentDocs = paymentsSnap.docs;
                const bookingIds = paymentDocs.map((doc: any) => doc.data().bookingId).filter(Boolean);
                
                // Batch fetch bookings if we have any
                const bookingPromises = bookingIds.map((bookingId: string) => 
                    db.collection(Collections.BOOKINGS).doc(bookingId).get()
                        .catch(() => null) // Handle individual failures gracefully
                );
                
                const bookingDocs = await Promise.all(bookingPromises);
                const bookingMap = new Map();
                
                bookingDocs.forEach((doc, index) => {
                    if (doc?.exists) {
                        bookingMap.set(bookingIds[index], doc.data());
                    }
                });

                // Build final payment objects efficiently
                for (const paymentDoc of paymentDocs) {
                    const paymentData = paymentDoc.data();
                    const bookingData = bookingMap.get(paymentData.bookingId);

                    // Flatten payment data with booking details for frontend compatibility
                    const flattenedPayment = {
                        // Payment fields
                        paymentId: paymentDoc.id,
                        bookingId: paymentData.bookingId,
                        amount: paymentData.amount || 0,
                        status: paymentData.status || 'pending',
                        paymentMethod: paymentData.paymentMethod || 'unknown',
                        createdAt: paymentData.createdAt?.toDate?.()?.toISOString(),
                        updatedAt: paymentData.updatedAt?.toDate?.()?.toISOString(),
                        
                        // Flattened booking fields for UI compatibility
                        passengerName: bookingData?.passengerName || 'Unknown',
                        ticketNumber: bookingData?.ticketNumber || 'N/A',
                        passengerPhone: bookingData?.passengerPhone,
                        passengerEmail: bookingData?.passengerEmail,
                        travelDate: bookingData?.travelDate?.toDate?.()?.toISOString(),
                        
                        // Refund fields if applicable
                        ...(paymentData.status === 'refunded' && {
                            refundAmount: paymentData.refundAmount,
                            refundReason: paymentData.refundReason,
                            refundedAt: paymentData.refundedAt?.toDate?.()?.toISOString(),
                            refundedBy: paymentData.refundedBy,
                        }),
                        
                        // Keep nested booking for backward compatibility if needed
                        booking: bookingData ? {
                            ...bookingData,
                            bookedAt: bookingData.bookedAt?.toDate?.()?.toISOString(),
                            travelDate: bookingData.travelDate?.toDate?.()?.toISOString(),
                            createdAt: bookingData.createdAt?.toDate?.()?.toISOString(),
                            updatedAt: bookingData.updatedAt?.toDate?.()?.toISOString(),
                        } : null
                    };

                    payments.push(flattenedPayment);
                }
            }

            const executionTime = Date.now() - startTime;
            console.log(`Payment query completed in ${executionTime}ms, returned ${payments.length} records`);

            res.status(200).json(responseSuccess({
                payments,
                pagination: {
                    limit: limitNum,
                    offset: offsetNum,
                    hasMore: paymentsSnap.size === limitNum
                },
                meta: {
                    executionTime: `${executionTime}ms`,
                    totalReturned: payments.length
                }
            }));
        } catch (error: any) {
        }
    }

    /**
     * Process refund for operator
     */
    async processOperatorRefund(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { paymentId, amount, reason } = req.body;
            const operatorId = req.user!.uid;

            if (!paymentId || !amount || !reason) {
                res.status(400).json(responseError('VALIDATION_ERROR', 'Payment ID, amount, and reason are required'));
                return;
            }

            // Get payment details
            const paymentDoc = await db.collection(Collections.PAYMENTS).doc(paymentId).get();
            if (!paymentDoc.exists) {
                res.status(404).json(responseError('NOT_FOUND', 'Payment not found'));
                return;
            }

            const paymentData = paymentDoc.data()!;
            
            // Verify payment status
            if (paymentData.status !== 'succeeded') {
                res.status(400).json(responseError('BAD_REQUEST', 'Only successful payments can be refunded'));
                return;
            }

            // Get booking details to verify operator ownership
            const bookingDoc = await db.collection(Collections.BOOKINGS).doc(paymentData.bookingId).get();
            if (!bookingDoc.exists) {
                res.status(404).json(responseError('NOT_FOUND', 'Booking not found'));
                return;
            }

            const bookingData = bookingDoc.data()!;
            
            // Verify operator owns this booking's schedule
            const scheduleDoc = await db.collection(Collections.SCHEDULES).doc(bookingData.scheduleId).get();
            if (!scheduleDoc.exists || scheduleDoc.data()?.operatorId !== operatorId) {
                res.status(403).json(responseError('FORBIDDEN', 'Access denied: Not your booking'));
                return;
            }

            // Validate refund amount
            if (amount > paymentData.amount) {
                res.status(400).json(responseError('BAD_REQUEST', 'Refund amount cannot exceed payment amount'));
                return;
            }

            console.log(`Processing refund for payment ${paymentId}: ${amount} LKR`);

            // Update payment record
            await paymentDoc.ref.update({
                status: 'refunded',
                refundAmount: amount,
                refundReason: reason,
                refundedAt: Timestamp.now(),
                refundedBy: operatorId,
                updatedAt: Timestamp.now(),
            });

            // Update booking status
            await bookingDoc.ref.update({
                status: Constants.BOOKING_STATUS.REFUNDED,
                updatedAt: Timestamp.now(),
            });

            // Release seats if full refund
            if (amount === paymentData.amount) {
                await seatLockService.releaseSeats(bookingData.scheduleId, bookingData.seatNumbers, bookingData.userId);
            }

            // Send notification email to passenger (optional)
            try {
                const userDoc = await db.collection(Collections.USERS).doc(bookingData.userId).get();
                if (userDoc.exists && userDoc.data()?.email) {
                    await emailService.sendNotification(
                        userDoc.data()!.email,
                        'Refund Processed - BusEase',
                        `Your refund has been processed for ticket ${bookingData.ticketNumber}. Refund amount: ${amount} LKR. Reason: ${reason}`
                    );
                }
            } catch (emailError) {
                console.warn('Failed to send refund notification email:', emailError);
            }

            console.log(`Refund processed successfully for payment ${paymentId}`);
            res.status(200).json(responseSuccess({
                success: true,
                paymentId,
                refundAmount: amount,
                refundReason: reason,
                refundedAt: new Date().toISOString(),
            }));
        } catch (error: any) {
            console.error('Error in processOperatorRefund:', error);
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }
}

export const paymentController = new PaymentController();
