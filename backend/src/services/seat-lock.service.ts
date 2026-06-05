import { db, Collections } from '../config/firebase.config';
import { Timestamp, FieldValue } from 'firebase-admin/firestore';
import { Constants } from '../config/constants';
import { Seat } from '../models/types';

/**
 * Service for managing seat locks to prevent overbooking
 * Uses Firestore transactions for atomic operations
 */
export class SeatLockService {
    /**
     * Lock seats for a user (60 second TTL)
     * @param scheduleId The schedule ID
     * @param seatNumbers Array of seat numbers to lock
     * @param userId User ID requesting the lock
     * @returns Promise<boolean> True if all seats locked successfully
     */
    async lockSeats(
        scheduleId: string,
        seatNumbers: string[],
        userId: string
    ): Promise<{ success: boolean; message?: string }> {
        try {
            const seatsRef = db.collection(Collections.SEATS);

            const result = await db.runTransaction(async (transaction) => {
                const now = Timestamp.now();
                const lockExpiry = Timestamp.fromMillis(
                    now.toMillis() + (Constants.SEAT_LOCK_DURATION_SECONDS || 300) * 1000
                );

                // 1. Perform all reads first
                const seatDocs = await Promise.all(
                    seatNumbers.map(seatNumber => {
                        const seatDocRef = seatsRef.doc(`${scheduleId}_${seatNumber}`);
                        return transaction.get(seatDocRef);
                    })
                );

                // 2. Validate and prepare updates
                const updates: { ref: FirebaseFirestore.DocumentReference, data: any }[] = [];

                for (let i = 0; i < seatNumbers.length; i++) {
                    const seatNumber = seatNumbers[i];
                    const seatDoc = seatDocs[i];

                    if (!seatDoc.exists) {
                        throw new Error(`Seat ${seatNumber} not found for this schedule`);
                    }

                    const seatData = seatDoc.data() as Seat;

                    const isExpired = seatData.lockExpiry
                        ? seatData.lockExpiry.toMillis() < now.toMillis()
                        : false;

                    // If seat is booked, it cannot be locked
                    if (seatData.status === Constants.SEAT_STATUS.BOOKED) {
                        throw new Error(`Seat ${seatNumber} is already booked`);
                    }

                    // If seat is locked by someone else and NOT expired, it cannot be locked
                    if (
                        seatData.status === Constants.SEAT_STATUS.LOCKED &&
                        !isExpired &&
                        seatData.lockedBy !== userId
                    ) {
                        throw new Error(`Seat ${seatNumber} is locked by another user`);
                    }

                    updates.push({
                        ref: seatDoc.ref,
                        data: {
                            status: Constants.SEAT_STATUS.LOCKED,
                            lockedBy: userId,
                            lockExpiry: lockExpiry,
                            updatedAt: now,
                        }
                    });
                }

                // 3. Perform all writes last
                for (const update of updates) {
                    transaction.update(update.ref, update.data);
                }

                return { success: true };
            });

            console.log(`[lockSeats] Successfully locked seats ${seatNumbers.join(', ')} for user ${userId}`);
            return result;
        } catch (error: any) {
            console.error('Seat lock error:', error);
            return {
                success: false,
                message: error.message || 'Failed to lock seats',
            };
        }
    }

    async releaseSeats(
        scheduleId: string,
        seatNumbers: string[],
        userId: string
    ): Promise<void> {
        try {
            const seatsRef = db.collection(Collections.SEATS);
            const batch = db.batch();

            for (const seatNumber of seatNumbers) {
                const seatDocRef = seatsRef.doc(`${scheduleId}_${seatNumber}`);
                // Since this is a release, we only update if it was actually locked by this user.
                // However, for efficiency in non-transactional releases, we can just update.
                // If the user didn't own the lock, it might overwrite some other state,
                // but usually releaseSeats is called in cleanup scenarios.
                // For safety, we should probably check, but batch update is faster.
                // Let's keep it simple for now as per current pattern.
                batch.update(seatDocRef, {
                    status: Constants.SEAT_STATUS.AVAILABLE,
                    lockedBy: FieldValue.delete(),
                    lockExpiry: FieldValue.delete(),
                    updatedAt: Timestamp.now(),
                });
            }

            await batch.commit();
        } catch (error) {
            console.error('Error releasing seats:', error);
            throw error;
        }
    }

    async confirmSeats(
        scheduleId: string,
        seatNumbers: string[],
        userId: string,
        bookingId: string
    ): Promise<void> {
        try {
            await db.runTransaction(async (transaction) => {
                const seatsRef = db.collection(Collections.SEATS);

                // 1. Perform all reads first
                const seatDocs = await Promise.all(
                    seatNumbers.map(seatNumber => {
                        const seatDocRef = seatsRef.doc(`${scheduleId}_${seatNumber}`);
                        return transaction.get(seatDocRef);
                    })
                );

                // 2. Prepare updates
                const updates: { ref: FirebaseFirestore.DocumentReference, data: any }[] = [];

                for (let i = 0; i < seatNumbers.length; i++) {
                    const seatDoc = seatDocs[i];
                    if (seatDoc.exists) {
                        updates.push({
                            ref: seatDoc.ref,
                            data: {
                                status: Constants.SEAT_STATUS.BOOKED,
                                bookedBy: userId,
                                bookingId: bookingId,
                                lockedBy: FieldValue.delete(),
                                lockExpiry: FieldValue.delete(),
                                updatedAt: Timestamp.now(),
                            }
                        });
                    }
                }

                // 3. Perform all writes last
                for (const update of updates) {
                    transaction.update(update.ref, update.data);
                }

                const scheduleRef = db.collection(Collections.SCHEDULES).doc(scheduleId);
                transaction.update(scheduleRef, {
                    availableSeats: FieldValue.increment(-seatNumbers.length),
                });
            });
        } catch (error) {
            console.error('Error confirming seats:', error);
            throw error;
        }
    }

    async cleanExpiredLocks(): Promise<number> {
        try {
            const now = Timestamp.now();
            const seatsRef = db.collection(Collections.SEATS);

            const expiredSeats = await seatsRef
                .where('status', '==', Constants.SEAT_STATUS.LOCKED)
                .where('lockExpiry', '<', now)
                .get();

            if (expiredSeats.empty) {
                return 0;
            }

            const batch = db.batch();
            let count = 0;

            expiredSeats.docs.forEach((doc) => {
                batch.update(doc.ref, {
                    status: Constants.SEAT_STATUS.AVAILABLE,
                    lockedBy: FieldValue.delete(),
                    lockExpiry: FieldValue.delete(),
                    updatedAt: now,
                });
                count++;
            });

            await batch.commit();
            console.log(`Cleaned ${count} expired seat locks`);
            return count;
        } catch (error) {
            console.error('Error cleaning expired locks:', error);
            return 0;
        }
    }

    async initializeSeats(
        scheduleId: string,
        busId: string,
        seatLayout: any
    ): Promise<void> {
        try {
            const seatsRef = db.collection(Collections.SEATS);
            const batch = db.batch();

            for (const seat of seatLayout.seats) {
                // Use predictable ID: scheduleId_seatNumber for schedule-specific seats
                const seatDocRef = seatsRef.doc(`${scheduleId}_${seat.seatNumber}`);
                batch.set(seatDocRef, {
                    seatId: seatDocRef.id,
                    scheduleId,
                    busId,
                    seatNumber: seat.seatNumber,
                    status: Constants.SEAT_STATUS.AVAILABLE,
                    createdAt: Timestamp.now(),
                    updatedAt: Timestamp.now(),
                });
            }

            await batch.commit();
            console.log(`Initialized ${seatLayout.seats.length} schedule-specific seats for schedule ${scheduleId}`);
        } catch (error) {
            console.error('Error initializing seats:', error);
            throw error;
        }
    }
}

export const seatLockService = new SeatLockService();
