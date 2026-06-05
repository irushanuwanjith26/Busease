export class Constants {
    // Seat lock duration
    static readonly SEAT_LOCK_DURATION_SECONDS = parseInt(
        process.env.SEAT_LOCK_DURATION_SECONDS || '300'
    );

    // Seat status
    static readonly SEAT_STATUS = {
        AVAILABLE: 'available',
        LOCKED: 'locked',
        BOOKED: 'booked',
    };

    // Booking status
    static readonly BOOKING_STATUS = {
        PENDING: 'pending',
        CONFIRMED: 'confirmed',
        CANCELLED: 'cancelled',
        REFUNDED: 'refunded',
        FAILED: 'failed',
    };

    // Payment status
    static readonly PAYMENT_STATUS = {
        PENDING: 'pending',
        SUCCEEDED: 'succeeded',
        FAILED: 'failed',
        REFUNDED: 'refunded',
    };

    // Refund policy - Users can cancel within 1 hour of booking for full refund
    static readonly CANCELLATION_WINDOW_HOURS = parseInt(process.env.CANCELLATION_WINDOW_HOURS || '1');
    // Deprecated - kept for backward compatibility
    static readonly FULL_REFUND_HOURS = parseInt(process.env.FULL_REFUND_HOURS || '1');
    static readonly PARTIAL_REFUND_HOURS = 0; // No partial refund - only full refund within 1h
    static readonly PARTIAL_REFUND_PERCENTAGE = 0; // No partial refund

    // User roles
    static readonly ROLES = {
        PASSENGER: 'passenger',
        OPERATOR: 'operator',
        ADMIN: 'admin',
    };
}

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
    SEAT_LOCKS: 'seatLocks',
};
