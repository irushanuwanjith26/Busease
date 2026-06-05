import { Response } from 'express';
import { AuthenticatedRequest } from '../middleware/auth.middleware';
import { db, Collections, messaging } from '../config/firebase.config';
import { Timestamp } from 'firebase-admin/firestore';
import { responseSuccess, responseError } from '../utils/response.util';

export class NotificationController {
    /**
     * Send notification to users
     */
    async sendNotification(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { title, body, type, scheduleId, userIds, topic } = req.body;
            const senderId = req.user!.uid;

            if (!title || !body) {
                res.status(400).json(
                    responseError('VALIDATION_ERROR', 'Title and body are required')
                );
                return;
            }

            // Build base message properties
            const baseMessage = {
                notification: {
                    title,
                    body,
                },
                data: {
                    type: type || 'general',
                    scheduleId: scheduleId || '',
                    senderId,
                    timestamp: Date.now().toString(),
                },
            };

            let messagesSent = 0;

            // Send to specific users
            if (userIds && userIds.length > 0) {
                const tokens: string[] = [];
                
                // Get FCM tokens for specified users
                for (const userId of userIds) {
                    const userDoc = await db.collection(Collections.USERS).doc(userId).get();
                    if (userDoc.exists && userDoc.data()?.fcmToken) {
                        tokens.push(userDoc.data()!.fcmToken);
                    }
                }

                if (tokens.length > 0) {
                    const response = await messaging.sendEachForMulticast({
                        ...baseMessage,
                        tokens: tokens,
                    });
                    messagesSent += response.successCount;
                }
            }

            // Send to topic
            if (topic) {
                try {
                    await messaging.send({
                        ...baseMessage,
                        topic: topic,
                    });
                    messagesSent += 1; // Topic doesn't return count, so we increment by 1
                } catch (error) {
                    console.error('Error sending to topic:', error);
                }
            }

            // Send to schedule-specific users
            if (scheduleId) {
                // Get all bookings for this schedule
                const bookingsSnapshot = await db
                    .collection(Collections.BOOKINGS)
                    .where('scheduleId', '==', scheduleId)
                    .get();

                const userTokens: string[] = [];

                for (const bookingDoc of bookingsSnapshot.docs) {
                    const booking = bookingDoc.data();
                    const userDoc = await db.collection(Collections.USERS).doc(booking.userId).get();
                    if (userDoc.exists && userDoc.data()?.fcmToken) {
                        userTokens.push(userDoc.data()!.fcmToken);
                    }
                }

                if (userTokens.length > 0) {
                    const response = await messaging.sendEachForMulticast({
                        ...baseMessage,
                        tokens: userTokens,
                    });
                    messagesSent += response.successCount;
                }
            }

            // Save notification to database for history
            await db.collection(Collections.NOTIFICATIONS).add({
                title,
                body,
                type: type || 'general',
                scheduleId: scheduleId || null,
                senderId,
                senderRole: req.user!.role || 'operator',
                targetType: userIds ? 'specific_users' : topic ? 'topic' : scheduleId ? 'schedule' : 'general',
                targetData: {
                    userIds: userIds || null,
                    topic: topic || null,
                    scheduleId: scheduleId || null,
                },
                messagesSent,
                createdAt: Timestamp.now(),
            });

            res.status(200).json(
                responseSuccess({
                    sent: true,
                    messagesSent,
                    message: `Notification sent successfully to ${messagesSent} recipients`,
                })
            );
        } catch (error: any) {
            console.error('Send notification error:', error);
            res.status(500).json(
                responseError('INTERNAL_ERROR', error.message || 'Failed to send notification')
            );
        }
    }

    /**
     * Get notification history for operator
     */
    async getNotifications(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const senderId = req.user!.uid;
            
            // Getting the latest 100 notifications
            let query = db.collection(Collections.NOTIFICATIONS).orderBy('createdAt', 'desc').limit(100);
            const snapshot = await query.get();
            
            let notifications = snapshot.docs.map((doc: any) => ({
                id: doc.id,
                ...doc.data(),
                createdAt: doc.data().createdAt?.toDate?.(),
            }));

            // Filter for passengers to bypass Firestore composite index limitations
            if (req.user!.role !== 'operator') {
                const userId = req.user!.uid;
                notifications = notifications.filter((n: any) => {
                    if (n.targetType === 'general') return true;
                    if (n.targetType === 'topic' && (n.targetData?.topic === 'passengers' || n.targetData?.topic === 'general')) return true;
                    if (n.targetType === 'specific_users' && n.targetData?.userIds?.includes(userId)) return true;
                    if (n.targetType === 'schedule') return true; 
                    return false;
                }).slice(0, 50);
            } else {
                notifications = notifications.slice(0, 50);
            }

            res.status(200).json(responseSuccess(notifications));
        } catch (error: any) {
            console.error('Get notifications error:', error);
            res.status(500).json(
                responseError('INTERNAL_ERROR', error.message || 'Failed to get notifications')
            );
        }
    }

    /**
     * Mark notification as read
     */
    async markAsRead(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { notificationId } = req.params;
            const userId = req.user!.uid;

            // For now, we'll just acknowledge the request
            // In a full implementation, we'd track read status per user
            res.status(200).json(responseSuccess({ marked: true }));
        } catch (error: any) {
            console.error('Mark as read error:', error);
            res.status(500).json(
                responseError('INTERNAL_ERROR', error.message || 'Failed to mark as read')
            );
        }
    }

    /**
     * Mark all notifications as read
     */
    async markAllAsRead(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const userId = req.user!.uid;
            
            // For now, we'll just acknowledge the request
            // In a full implementation, we'd track read status per user
            res.status(200).json(responseSuccess({ marked: true }));
        } catch (error: any) {
            console.error('Mark all as read error:', error);
            res.status(500).json(
                responseError('INTERNAL_ERROR', error.message || 'Failed to mark all as read')
            );
        }
    }

    /**
     * Delete notification
     */
    async deleteNotification(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { notificationId } = req.params;
            const userId = req.user!.uid;

            // Only allow operators to delete notifications they sent
            const notificationDoc = await db.collection(Collections.NOTIFICATIONS).doc(notificationId).get();
            
            if (!notificationDoc.exists) {
                res.status(404).json(responseError('NOT_FOUND', 'Notification not found'));
                return;
            }

            const notification = notificationDoc.data()!;
            
            if (notification.senderId !== userId && req.user!.role !== 'operator') {
                res.status(403).json(responseError('FORBIDDEN', 'Cannot delete this notification'));
                return;
            }

            await notificationDoc.ref.delete();

            res.status(200).json(responseSuccess({ deleted: true }));
        } catch (error: any) {
            console.error('Delete notification error:', error);
            res.status(500).json(
                responseError('INTERNAL_ERROR', error.message || 'Failed to delete notification')
            );
        }
    }

    /**
     * Get notification templates
     */
    async getTemplates(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const templates = [
                {
                    id: 'delay',
                    title: 'Service Delay Notice',
                    body: 'Your bus service has been delayed due to traffic conditions. We apologize for the inconvenience.',
                    type: 'schedule_delay',
                },
                {
                    id: 'cancellation',
                    title: 'Service Cancellation',
                    body: 'Unfortunately, your scheduled service has been cancelled. Please contact customer service for rebooking.',
                    type: 'schedule_cancellation',
                },
                {
                    id: 'maintenance',
                    title: 'Maintenance Notice',
                    body: 'Our services will be temporarily suspended for scheduled maintenance. Thank you for your patience.',
                    type: 'general',
                },
                {
                    id: 'new_route',
                    title: 'New Route Available',
                    body: 'We\'re excited to announce a new route! Check out our latest schedules for more convenient travel options.',
                    type: 'general',
                },
            ];

            res.status(200).json(responseSuccess(templates));
        } catch (error: any) {
            console.error('Get templates error:', error);
            res.status(500).json(
                responseError('INTERNAL_ERROR', error.message || 'Failed to get templates')
            );
        }
    }

    /**
     * Update user FCM token
     */
    async updateFCMToken(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { token } = req.body;
            const userId = req.user!.uid;

            if (!token) {
                res.status(400).json(responseError('VALIDATION_ERROR', 'FCM token is required'));
                return;
            }

            // Update user's FCM token
            await db.collection(Collections.USERS).doc(userId).update({
                fcmToken: token,
                fcmTokenUpdatedAt: Timestamp.now(),
            });

            res.status(200).json(responseSuccess({ updated: true }));
        } catch (error: any) {
            console.error('Update FCM token error:', error);
            res.status(500).json(
                responseError('INTERNAL_ERROR', error.message || 'Failed to update FCM token')
            );
        }
    }
}

export const notificationController = new NotificationController();