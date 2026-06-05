import express from 'express';
import cors from 'cors';
import helmet from 'helmet';
import morgan from 'morgan';
import dotenv from 'dotenv';
import path from 'path';

// Load environment variables
dotenv.config();

// Import routes
import paymentRoutes from './routes/payment.routes';
import bookingRoutes from './routes/booking.routes';
import scheduleRoutes from './routes/schedule.routes';
import operatorRoutes from './routes/operator.routes';
import adminRoutes from './routes/admin.routes';
import authRoutes from './routes/auth.routes';
import routesRoutes from './routes/routes.routes';
import notificationRoutes from './routes/notification.routes';
import { seatLockService } from './services/seat-lock.service';
import { notificationController } from './controllers/notification.controller';
import { verifyToken } from './middleware/auth.middleware';
import { PerformanceMonitor } from './utils/performance.util';

const app = express();
const PORT = process.env.PORT || 5000;

// Middleware
app.use(cors());
app.use(helmet());
app.use(morgan('dev'));
app.use(express.json());
app.use(express.urlencoded({ extended: true }));

// Performance monitoring middleware
app.use(PerformanceMonitor.requestPerformanceMiddleware());

// Routes
app.use('/api/payments', paymentRoutes);
app.use('/api/bookings', bookingRoutes);
app.use('/api/schedules', scheduleRoutes);
app.use('/api/routes', routesRoutes);
app.use('/api/operators', operatorRoutes);
app.use('/api/admin', adminRoutes);
app.use('/api/auth', authRoutes);
app.use('/api/notifications', notificationRoutes);

// User FCM token update route (requires authentication)  
app.put('/api/users/fcm-token', verifyToken, (req, res) => notificationController.updateFCMToken(req as any, res));

// Health check
app.get('/api/health', (req, res) => {
    res.status(200).json({ status: 'ok', timestamp: new Date().toISOString() });
});

// Error handling middleware
app.use((err: any, req: express.Request, res: express.Response, next: express.NextFunction) => {
    console.error('Error:', err);
    res.status(500).json({
        success: false,
        error: {
            code: 'INTERNAL_ERROR',
            message: err.message || 'Internal server error',
        },
        timestamp: new Date().toISOString(),
    });
});

// Clean expired seat locks every minute
const seatLockInterval = setInterval(async () => {
    try {
        await seatLockService.cleanExpiredLocks();
    } catch (error: any) {
        console.error('Error cleaning expired locks:', error.message);
        // Stop the interval if authentication fails to prevent log spam
        if (error.code === 16 || error.message.includes('UNAUTHENTICATED')) {
            console.error('CRITICAL: Firebase Authentication failed. Stopping seat lock cleanup task. Please check your FIREBASE_PRIVATE_KEY in .env');
            clearInterval(seatLockInterval);
        }
    }
}, 60 * 1000);

app.listen(Number(PORT), '0.0.0.0', () => {
    console.log(`BusEase Backend server running on port ${PORT} (accessible at 0.0.0.0)`);
});

export default app;
