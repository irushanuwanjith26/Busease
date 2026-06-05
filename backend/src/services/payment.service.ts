import { db, Collections } from '../config/firebase.config';
import { PayHereConfig } from '../config/payhere.config';
import { Timestamp } from 'firebase-admin/firestore';
import { Constants } from '../config/constants';
import { Payment } from '../models/types';
import { v4 as uuidv4 } from 'uuid';
import CryptoJS from 'crypto-js';

/**
 * Service for handling PayHere payment operations
 */
export class PaymentService {
    /**
     * Generate PayHere hash for checkout initiation
     * Hash = Merchant ID + Order ID + Amount + Currency + MD5(Merchant Secret).toUpperCase()
     */
    generatePayHereHash(orderId: string, amount: number, currency: string = 'LKR'): string {
        const merchantId = PayHereConfig.MERCHANT_ID;
        const merchantSecret = PayHereConfig.MERCHANT_SECRET;

        const formattedAmount = amount.toFixed(2); // Ensure 2 decimal places

        const merchantSecretHash = CryptoJS.MD5(merchantSecret).toString().toUpperCase();
        const hashString = `${merchantId}${orderId}${formattedAmount}${currency}${merchantSecretHash}`;

        return CryptoJS.MD5(hashString).toString().toUpperCase();
    }

    /**
     * Verify signature for PayHere notification/webhook
     * Hash = Merchant ID + Order ID + PayHere Amount + PayHere Currency + Status Code + MD5(Merchant Secret).toUpperCase()
     */
    private verifyNotificationSignature(data: any): boolean {
        const {
            merchant_id,
            order_id,
            payhere_amount,
            payhere_currency,
            status_code,
            md5sig
        } = data;

        const merchantSecret = PayHereConfig.MERCHANT_SECRET;
        const merchantSecretHash = CryptoJS.MD5(merchantSecret).toString().toUpperCase();

        // PayHere provides payhere_amount in notification which is already formatted
        const hashString = `${merchant_id}${order_id}${payhere_amount}${payhere_currency}${status_code}${merchantSecretHash}`;
        const localSig = CryptoJS.MD5(hashString).toString().toUpperCase();

        return localSig === md5sig;
    }

    /**
     * Create a pending payment record
     */
    async createPendingPayment(
        userId: string,
        bookingId: string,
        amount: number,
        metadata?: Record<string, any>
    ): Promise<string> {
        const paymentId = uuidv4();

        const paymentData: Payment = {
            paymentId,
            bookingId,
            userId,
            amount,
            currency: 'LKR',
            paymentMethod: 'payhere',
            status: Constants.PAYMENT_STATUS.PENDING as any,
            metadata: metadata || {},
            createdAt: Timestamp.now(),
            updatedAt: Timestamp.now(),
        };

        await db.collection(Collections.PAYMENTS).doc(paymentId).set(paymentData);

        return paymentId;
    }

    /**
     * Confirms payment and updates booking status.
     * Can be called by the app directly upon successful completion of SDK flow.
     */
    async confirmPayment(paymentId: string, userId: string): Promise<boolean> {
        try {
            console.log(`[confirmPayment] Attempting to confirm payment ${paymentId} for user ${userId}`);
            const paymentRef = db.collection(Collections.PAYMENTS).doc(paymentId);
            const paymentDoc = await paymentRef.get();

            if (!paymentDoc.exists) {
                console.error(`[confirmPayment] Payment document ${paymentId} not found`);
                return false;
            }

            const paymentData = paymentDoc.data() as Payment;

            console.log(`[confirmPayment] Fetched payment document ${paymentId}: status=${paymentData.status}, userId=${paymentData.userId}`);

            // Simple security check
            if (paymentData.userId !== userId) {
                console.error(`[confirmPayment] Unauthorized confirmation attempt for payment ${paymentId}. Expected user: ${paymentData.userId}, Got: ${userId}`);
                return false;
            }

            // If already succeeded, nothing more to do
            // Check both root status and potential metadata status if weird structure exists
            const status = paymentData.status || (paymentData as any).metadata?.status;
            if (status === Constants.PAYMENT_STATUS.SUCCEEDED) {
                console.log(`[confirmPayment] Payment ${paymentId} already succeeded (status: ${status})`);
                return true;
            }

            // For mobile callback (client-side confirm), we update status.
            // In a production app you'd ideally want to poll a backend service from the merchant server 
            // if PayHere has a status API, but usually we wait for webhook.
            // As a backup, we update now so the user can see it confirmed.

            await this.completePaymentConfirmation(paymentId, paymentData, 'SDK_CONFIRMED');

            return true;
        } catch (error) {
            console.error('[confirmPayment] Error confirming payment:', error);
            return false;
        }
    }

    /**
     * Logic shared between webhook and manual confirmation
     */
    private async completePaymentConfirmation(paymentId: string, paymentData: Payment, externalId: string): Promise<void> {
        console.log(`[completePaymentConfirmation] Updating payment ${paymentId} to SUCCEEDED`);
        const paymentRef = db.collection(Collections.PAYMENTS).doc(paymentId);

        try {
            await paymentRef.update({
                status: Constants.PAYMENT_STATUS.SUCCEEDED,
                externalPaymentId: externalId,
                updatedAt: Timestamp.now(),
            });
            console.log(`[completePaymentConfirmation] Payment status updated successfully`);
        } catch (updateError) {
             console.error(`[completePaymentConfirmation] Failed to update payment status:`, updateError);
             throw updateError;
        }

        // Update booking
        const bookingRef = db.collection(Collections.BOOKINGS).doc(paymentData.bookingId);
        const bookingDoc = await bookingRef.get();

        if (bookingDoc.exists) {
            const bookingData = bookingDoc.data()!;

            // Confirm seats (Move them from LOCKED to BOOKED)
            const { seatLockService } = await import('./seat-lock.service');
            await seatLockService.confirmSeats(
                bookingData.scheduleId,
                bookingData.seatNumbers,
                bookingData.userId,
                paymentData.bookingId
            );

            // Fetch Route and Bus details for email
            const routeDoc = await db.collection(Collections.ROUTES).doc(bookingData.routeId).get();
            const routeData = routeDoc.exists ? routeDoc.data() : null;

            const busDoc = await db.collection(Collections.BUSES).doc(bookingData.busId).get();
            const busData = busDoc.exists ? busDoc.data() : null;

            // Generate PDF Ticket
            const { ticketService } = await import('./ticket.service');
            let pdfBuffer;
            try {
                // Prepare booking data with ID and updated status
                const bookingForPdf = { 
                    ...bookingData, 
                    bookingId: paymentData.bookingId, 
                    status: Constants.BOOKING_STATUS.CONFIRMED 
                };
                pdfBuffer = await ticketService.generateTicketPDF(
                    bookingForPdf, 
                    busData || { busNumber: 'Unknown' }, 
                    routeData || { origin: 'Unknown', destination: 'Unknown' }
                );
            } catch (err) {
                console.error('Error generating PDF for email:', err);
            }

            // Send Email
            const { emailService } = await import('./email.service');
            await emailService.sendBookingConfirmation(
                bookingData.passengerDetails.email,
                {
                    bookingId: paymentData.bookingId,
                    passengerName: bookingData.passengerDetails.name,
                    ticketNumber: bookingData.ticketNumber,
                    amount: paymentData.amount,
                    departureTime: bookingData.travelDate.toDate().toLocaleString(),
                    from: routeData?.origin || 'Unknown',
                    to: routeData?.destination || 'Unknown',
                    busNumber: busData?.busNumber || 'Unknown',
                },
                pdfBuffer
            );

            await bookingRef.update({
                status: Constants.BOOKING_STATUS.CONFIRMED,
                paymentId: paymentId,
                updatedAt: Timestamp.now(),
            });

            console.log(`[completePaymentConfirmation] Booking ${paymentData.bookingId} confirmed via payment ${paymentId}`);
        }
    }

    /**
     * Handle PayHere notification (webhook)
     */
    async handlePaymentNotification(data: any): Promise<void> {
        try {
            const {
                order_id,
                payment_id,
                status_code,
            } = data;

            // Verify signature
            if (!this.verifyNotificationSignature(data)) {
                console.error('PayHere signature mismatch');
                throw new Error('Invalid signature');
            }

            const paymentId = order_id;
            const paymentRef = db.collection(Collections.PAYMENTS).doc(paymentId);
            const paymentDoc = await paymentRef.get();

            if (!paymentDoc.exists) {
                console.error(`Payment record not found for ID: ${paymentId}`);
                return;
            }

            const paymentData = paymentDoc.data() as Payment;

            if (status_code === '2') {
                // Success
                await this.completePaymentConfirmation(paymentId, paymentData, payment_id);
                console.log(`Payment ${paymentId} succeeded for booking ${paymentData.bookingId}`);
            } else if (status_code === '-1' || status_code === '-2') {
                // Failed or Cancelled
                await paymentRef.update({
                    status: Constants.PAYMENT_STATUS.FAILED,
                    externalPaymentId: payment_id,
                    updatedAt: Timestamp.now(),
                });

                // Update booking
                const bookingRef = db.collection(Collections.BOOKINGS).doc(paymentData.bookingId);
                const bookingDoc = await bookingRef.get();

                if (bookingDoc.exists) {
                    const bookingData = bookingDoc.data()!;

                    // Release seats
                    const { seatLockService } = await import('./seat-lock.service');
                    await seatLockService.releaseSeats(
                        bookingData.scheduleId,
                        bookingData.seatNumbers,
                        bookingData.userId
                    );

                    await bookingRef.update({
                        status: Constants.BOOKING_STATUS.FAILED,
                        updatedAt: Timestamp.now(),
                    });
                }

                console.log(`Payment ${paymentId} failed/cancelled`);
            }

        } catch (error) {
            console.error('Error handling payment notification:', error);
            throw error;
        }
    }

    async processRefund(
        bookingId: string,
        bookingTime: Timestamp,
        reason: string
    ): Promise<{
        success: boolean;
        refundAmount: number;
        message: string;
    }> {
        try {
            const paymentsRef = db.collection(Collections.PAYMENTS);
            const paymentQuery = await paymentsRef
                .where('bookingId', '==', bookingId)
                .where('status', '==', Constants.PAYMENT_STATUS.SUCCEEDED)
                .limit(1)
                .get();

            if (paymentQuery.empty) {
                throw new Error('No successful payment found for this booking');
            }

            const paymentDoc = paymentQuery.docs[0];
            const paymentData = paymentDoc.data() as Payment;

            const now = Timestamp.now();
            // Calculate hours since booking (not hours until departure)
            const hoursSinceBooking =
                (now.toMillis() - bookingTime.toMillis()) / (1000 * 60 * 60);

            let refundPercentage = 0;
            let message = '';

            // Check if within 1-hour cancellation window
            if (hoursSinceBooking <= Constants.CANCELLATION_WINDOW_HOURS) {
                refundPercentage = 100;
                message = 'Full refund processed (cancelled within 1 hour of booking)';
            } else {
                return {
                    success: false,
                    refundAmount: 0,
                    message: 'No refund available - cancellation must be done within 1 hour of booking',
                };
            }

            const refundAmount = (paymentData.amount * refundPercentage) / 100;

            console.log(`[PayHere] Please manually refund LKR ${refundAmount} for Order ID ${paymentData.paymentId}`);

            await paymentDoc.ref.update({
                status: Constants.PAYMENT_STATUS.REFUNDED,
                refundAmount,
                refundReason: reason,
                refundedAt: Timestamp.now(),
                updatedAt: Timestamp.now(),
            });

            return {
                success: true,
                refundAmount,
                message: `${message}. (Note: PayHere refund might need manual processing)`,
            };

        } catch (error: any) {
            console.error('Error processing refund:', error);
            throw new Error(`Refund failed: ${error.message}`);
        }
    }

    /**
     * Delete booking and payment if payment was cancelled/rejected
     */
    async cleanupPayment(paymentId: string, userId: string): Promise<boolean> {
        try {
            const paymentRef = db.collection(Collections.PAYMENTS).doc(paymentId);
            const paymentDoc = await paymentRef.get();

            if (!paymentDoc.exists) return false;

            const paymentData = paymentDoc.data() as Payment;
            if (paymentData.userId !== userId) {
                throw new Error('Unauthorized');
            }

            // Only cleanup if still pending or already marked failed/cancelled
            // If it's SUCCEEDED, we MUST NOT delete it.
            if (paymentData.status === Constants.PAYMENT_STATUS.SUCCEEDED) {
                return false;
            }

            const bookingRef = db.collection(Collections.BOOKINGS).doc(paymentData.bookingId);
            const bookingDoc = await bookingRef.get();

            if (bookingDoc.exists) {
                const bookingData = bookingDoc.data()!;
                // Release seats
                const { seatLockService } = await import('./seat-lock.service');
                await seatLockService.releaseSeats(
                    bookingData.scheduleId,
                    bookingData.seatNumbers,
                    userId
                );
                await bookingRef.delete();
            }

            await paymentRef.delete();
            return true;
        } catch (error) {
            console.error('Error in cleanupPayment:', error);
            throw error;
        }
    }
}

export const paymentService = new PaymentService();
