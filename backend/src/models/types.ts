import { Timestamp } from 'firebase-admin/firestore';

// User Types
export interface User {
    uid: string;
    email: string;
    phone: string;
    name: string;
    role: 'passenger' | 'operator' | 'admin';
    profileImage?: string;
    createdAt: Timestamp;
    updatedAt: Timestamp;
}

export interface Operator {
    operatorId: string;
    userId: string;
    companyName: string;
    licenseNumber: string;
    contactEmail: string;
    contactPhone: string;
    isVerified: boolean;
    createdAt: Timestamp;
}

// Bus Types
export interface SeatPosition {
    seatNumber: string;
    position: {
        row: number;
        col: number;
    };
    isAvailable: boolean;
}

export interface SeatLayout {
    rows: number;
    columns: number;
    seats: SeatPosition[];
}

export interface Bus {
    busId: string;
    operatorId: string;
    busNumber: string;
    busType: 'AC' | 'Non-AC' | 'Semi-Luxury' | 'Luxury';
    totalSeats: number;
    seatLayout: SeatLayout;
    amenities: string[];
    isActive: boolean;
    createdAt: Timestamp;
}

// Route Types
export interface RouteStop {
    stopName: string;
    sequence: number;
    estimatedTime: number; // minutes from origin
}

export interface Route {
    routeId: string;
    routeName: string;
    origin: string;
    destination: string;
    stops: RouteStop[];
    distance: number; // kilometers
    baseFare: number; // LKR
    createdAt: Timestamp;
}

// Schedule Types
export interface Schedule {
    scheduleId: string;
    busId: string;
    routeId: string;
    operatorId: string;
    departureTime: Timestamp;
    arrivalTime: Timestamp;
    pricePerSeat: number;
    availableSeats: number;
    status: 'scheduled' | 'in-transit' | 'completed' | 'cancelled';
    createdAt: Timestamp;
}

// Seat Types
export interface Seat {
    seatId: string;
    busId: string;
    scheduleId?: string; // Optional - can be null for bus-level seats
    seatNumber: string;
    status: 'available' | 'locked' | 'booked';
    lockedBy?: string;
    lockExpiry?: Timestamp;
    bookedBy?: string;
    bookingId?: string;
    createdAt: Timestamp;
    updatedAt: Timestamp;
}

// Booking Types
export interface PassengerDetails {
    name: string;
    phone: string;
    email: string;
}

export interface Booking {
    bookingId: string;
    userId: string;
    scheduleId: string;
    busId: string;
    routeId: string;
    operatorId: string;
    seatNumbers: string[];
    passengerDetails: PassengerDetails;
    totalAmount: number;
    paymentId: string;
    status: 'pending' | 'confirmed' | 'cancelled' | 'refunded' | 'failed';
    qrCode: string;
    ticketNumber: string;
    bookedAt: Timestamp;
    travelDate: Timestamp;
    updatedAt: Timestamp;
}

// Payment Types
export interface PaymentMetadata {
    cardBrand?: string;
    last4?: string;
}

export interface Payment {
    paymentId: string;
    bookingId: string;
    userId: string;
    amount: number;
    currency: 'LKR';
    externalPaymentId?: string; // To store PayHere's payment_id or similar
    paymentMethod: 'card' | 'payhere';
    status: 'pending' | 'succeeded' | 'failed' | 'refunded';
    refundAmount?: number;
    refundReason?: string;
    refundedAt?: Timestamp;
    metadata: PaymentMetadata; // Can store whatever additional info
    createdAt: Timestamp;
    updatedAt: Timestamp;
}

// Notification Types
export interface Notification {
    notificationId: string;
    userId: string;
    title: string;
    body: string;
    type: 'booking' | 'payment' | 'cancellation' | 'reminder';
    isRead: boolean;
    relatedEntityId?: string;
    sentAt: Timestamp;
}

// Request/Response Types
export interface SearchBusesRequest {
    origin: string;
    destination: string;
    date: string; // ISO date string
    busType?: string;
    minPrice?: number;
    maxPrice?: number;
}

export interface LockSeatsRequest {
    scheduleId: string;
    seatNumbers: string[];
}

export interface CreateBookingRequest {
    scheduleId: string;
    seatNumbers: string[];
    passengerDetails: PassengerDetails;
}

export interface CreatePaymentIntentRequest {
    bookingId: string;
    amount: number;
}

export interface RefundRequest {
    bookingId: string;
    reason: string;
}

// API Response wrapper
export interface ApiResponse<T = any> {
    success: boolean;
    data?: T;
    error?: {
        code: string;
        message: string;
    };
    timestamp: string;
}
