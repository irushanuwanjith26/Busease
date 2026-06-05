import * as admin from 'firebase-admin';
import dotenv from 'dotenv';

dotenv.config();

const projectId = process.env.FIREBASE_PROJECT_ID;

if (!admin.apps.length) {
    try {
        // Try loading from service account file first
        const serviceAccount = require('../../serviceAccountKey.json');
        admin.initializeApp({
            credential: admin.credential.cert(serviceAccount),
            projectId: serviceAccount.project_id, // Ensure projectId is set from the file
        });
        console.log('Firebase Admin initialized with serviceAccountKey.json');
    } catch (error) {
        console.warn('serviceAccountKey.json not found or invalid, falling back to environment variables.');
        if (process.env.FIREBASE_PRIVATE_KEY && process.env.FIREBASE_CLIENT_EMAIL) {
            // Option 2: Use individual environment variables
            admin.initializeApp({
                credential: admin.credential.cert({
                    projectId,
                    privateKey: process.env.FIREBASE_PRIVATE_KEY.replace(/\\n/g, '\n'),
                    clientEmail: process.env.FIREBASE_CLIENT_EMAIL,
                }),
                projectId,
            });
        } else {
             // Fallback
             admin.initializeApp({ projectId });
        }
    }
}

export const db = admin.firestore();
export const auth = admin.auth();
export const messaging = admin.messaging();
export const Timestamp = admin.firestore.Timestamp;

export const Collections = {
    USERS: 'users',
    OPERATORS: 'operators',
    BUSES: 'buses',
    ROUTES: 'routes',
    SCHEDULES: 'schedules',
    SEATS: 'seats',
    BOOKINGS: 'bookings',
    PAYMENTS: 'payments',
    NOTIFICATIONS: 'notifications',
    REVIEWS: 'reviews',
    SEAT_LOCKS: 'seatLocks', // Keeping for legacy reference if needed, though we seem to use SEATS now with status
};
