import { db, Collections } from '../config/firebase.config';
import { Timestamp } from 'firebase-admin/firestore';
import { PerformanceMonitor, DatabaseOptimizer } from '../utils/performance.util';

export interface AnalyticsFilters {
    startDate?: string;
    endDate?: string;
    operatorId?: string;
}

export interface BookingStats {
    totalBookings: number;
    totalRevenue: number;
    confirmedBookings: number;
    cancelledBookings: number;
    pendingBookings: number;
    refundedAmount: number;
    revenueByDate: { [key: string]: number };
    bookingsByStatus: { [key: string]: number };
}

export interface TopRoute {
    routeId: string;
    routeName: string;
    revenue: number;
    bookings: number;
}

export interface MonthlyStats {
    month: string;
    revenue: number;
    bookings: number;
    totalBookings: number;
}

export interface AnalyticsOverview {
    totalBuses: number;
    totalSchedules: number;
    occupancyRate: number;
    executionTime: string;
    recordsProcessed: number;
}

/**
 * Analytics Service - Handles all analytics-related business logic
 */
export class AnalyticsService {
    private monitor = PerformanceMonitor.getInstance();

    /**
     * Get comprehensive analytics data
     */
    async getSystemAnalytics(filters: AnalyticsFilters = {}): Promise<{
        overview: AnalyticsOverview & BookingStats;
        topRoutes: TopRoute[];
        monthlyStats: MonthlyStats[];
    }> {
        const startTime = Date.now();
        
        try {
            // Execute main queries in parallel for optimal performance
            const [bookingsSnap, busesSnap, schedulesSnap] = await Promise.all([
                this.buildBookingsQuery(filters).limit(1000).get(),
                this.monitor.measureDbOperation('buses_count', 
                    db.collection(Collections.BUSES).where('status', '!=', 'deleted').get()
                ),
                this.monitor.measureDbOperation('schedules_count',
                    db.collection(Collections.SCHEDULES).where('status', '!=', 'deleted').get()
                )
            ]);

            const bookings = bookingsSnap.docs.map((doc: any) => ({ 
                id: doc.id, 
                ...doc.data() 
            }));

            // Process all analytics data in parallel
            const [bookingStats, topRoutes, monthlyStats, occupancyRate] = await Promise.all([
                this.processBookingStatistics(bookings),
                this.getTopRoutes(bookings),
                this.getMonthlyStats(filters.startDate, filters.endDate),
                this.calculateOccupancyRate(bookings, schedulesSnap, busesSnap)
            ]);

            const executionTime = Date.now() - startTime;

            return {
                overview: {
                    ...bookingStats,
                    totalBuses: busesSnap.size,
                    totalSchedules: schedulesSnap.size,
                    occupancyRate: Math.round(occupancyRate * 100) / 100,
                    executionTime: `${executionTime}ms`,
                    recordsProcessed: bookings.length
                },
                topRoutes,
                monthlyStats
            };
        } catch (error: any) {
            console.error('Error in getSystemAnalytics:', error);
            throw new Error(`Analytics generation failed: ${error?.message || 'Unknown error'}`);
        }
    }

    /**
     * Build bookings query with filters
     */
    private buildBookingsQuery(filters: AnalyticsFilters) {
        let query: any = db.collection(Collections.BOOKINGS);

        if (filters.startDate) {
            const startTimestamp = Timestamp.fromDate(new Date(filters.startDate));
            query = query.where('bookedAt', '>=', startTimestamp);
        }

        if (filters.endDate) {
            const endTimestamp = Timestamp.fromDate(new Date(filters.endDate));
            query = query.where('bookedAt', '<=', endTimestamp);
        }

        if (filters.operatorId) {
            query = query.where('operatorId', '==', filters.operatorId);
        }

        return query.orderBy('bookedAt', 'desc');
    }

    /**
     * Process booking statistics efficiently
     */
    async processBookingStatistics(bookings: any[]): Promise<BookingStats> {
        return new Promise((resolve) => {
            const stats: BookingStats = {
                totalBookings: bookings.length,
                totalRevenue: 0,
                confirmedBookings: 0,
                cancelledBookings: 0,
                pendingBookings: 0,
                refundedAmount: 0,
                revenueByDate: {},
                bookingsByStatus: {}
            };

            for (const booking of bookings) {
                const status = booking.status;
                stats.bookingsByStatus[status] = (stats.bookingsByStatus[status] || 0) + 1;

                switch (status) {
                    case 'confirmed':
                        stats.totalRevenue += booking.totalAmount || 0;
                        stats.confirmedBookings++;
                        break;
                    case 'cancelled':
                        stats.cancelledBookings++;
                        if (booking.refundAmount) {
                            stats.refundedAmount += booking.refundAmount;
                        }
                        break;
                    case 'pending':
                        stats.pendingBookings++;
                        break;
                }

                // Revenue by date - optimized date processing
                if (status === 'confirmed' && booking.bookedAt) {
                    try {
                        const bookingDate = booking.bookedAt?.toDate?.()?.toISOString()?.split('T')[0];
                        if (bookingDate) {
                            stats.revenueByDate[bookingDate] = (stats.revenueByDate[bookingDate] || 0) + (booking.totalAmount || 0);
                        }
                    } catch (dateError) {
                        console.error('Error processing booking date:', dateError);
                    }
                }
            }

            resolve(stats);
        });
    }

    /**
     * Calculate occupancy rate efficiently
     */
    private async calculateOccupancyRate(bookings: any[], schedulesSnap: any, busesSnap: any): Promise<number> {
        return new Promise((resolve) => {
            const confirmedBookings = bookings.filter((b: any) => b.status === 'confirmed');
            const totalSeatsBooked = confirmedBookings.reduce((total: number, booking: any) => 
                total + (booking.seatNumbers?.length || 0), 0);

            // Create a bus lookup map for O(1) access
            const busLookup: {[key: string]: number} = {};
            busesSnap.docs.forEach((bus: any) => {
                busLookup[bus.id] = bus.data()?.totalSeats || 0;
            });

            const totalSeatsOffered = schedulesSnap.docs.reduce((total: any, doc: any) => {
                const scheduleData = doc.data();
                return total + (busLookup[scheduleData.busId] || 0);
            }, 0);

            const rate = totalSeatsOffered > 0 ? (totalSeatsBooked / totalSeatsOffered) * 100 : 0;
            resolve(rate);
        });
    }

    /**
     * Get top performing routes - Optimized to eliminate N+1 queries
     */
    async getTopRoutes(bookings: any[], limit: number = 5): Promise<TopRoute[]> {
        try {
            const routeStats: { [key: string]: { revenue: number, bookings: number } } = {};
            const confirmedBookings = bookings.filter(b => b.status === 'confirmed');

            // First pass: collect unique route IDs and calculate stats
            for (const booking of confirmedBookings) {
                const routeId = booking.routeId;
                if (!routeId) continue;

                if (!routeStats[routeId]) {
                    routeStats[routeId] = { revenue: 0, bookings: 0 };
                }

                routeStats[routeId].revenue += booking.totalAmount || 0;
                routeStats[routeId].bookings++;
            }

            const routeIds = Object.keys(routeStats);
            if (routeIds.length === 0) return [];

            // Batch fetch all routes using the database optimizer
            const routeData = await DatabaseOptimizer.batchGetDocuments(
                db.collection(Collections.ROUTES),
                routeIds,
                { chunkSize: 10 }
            );
            
            // Build final result with route names
            const results: TopRoute[] = routeIds.map(routeId => {
                const route = routeData.get(routeId);
                
                return {
                    routeId,
                    routeName: route?.routeName || `${route?.origin} - ${route?.destination}` || 'Unknown Route',
                    revenue: routeStats[routeId].revenue,
                    bookings: routeStats[routeId].bookings
                };
            });

            return results
                .sort((a, b) => b.revenue - a.revenue)
                .slice(0, limit);
        } catch (error: any) {
            console.error('Error in getTopRoutes:', error);
            return [];
        }
    }

    /**
     * Get monthly statistics - Parallelized for performance
     */
    async getMonthlyStats(startDate?: string, endDate?: string): Promise<MonthlyStats[]> {
        try {
            const now = new Date();
            
            // Create 12 parallel query promises
            const monthQueries = Array.from({ length: 12 }, (_, i) => {
                const monthStart = new Date(now.getFullYear(), now.getMonth() - (11 - i), 1);
                const monthEnd = new Date(now.getFullYear(), now.getMonth() - (11 - i) + 1, 0);

                const monthQuery = db.collection(Collections.BOOKINGS)
                    .where('bookedAt', '>=', Timestamp.fromDate(monthStart))
                    .where('bookedAt', '<=', Timestamp.fromDate(monthEnd))
                    .limit(500)
                    .get();

                return this.monitor.measureDbOperation(`monthly_stats_${i}`, monthQuery)
                    .then(snap => ({
                        month: monthStart.toISOString().slice(0, 7),
                        bookings: snap.docs.map((doc: any) => doc.data())
                    }))
                    .catch(error => {
                        console.error(`Error processing month ${i}:`, error);
                        return {
                            month: monthStart.toISOString().slice(0, 7),
                            bookings: []
                        };
                    });
            });

            // Execute all queries in parallel
            const monthResults = await Promise.all(monthQueries);

            // Process results efficiently
            return monthResults.map(({ month, bookings }) => {
                const confirmedBookings = bookings.filter((b: any) => b.status === 'confirmed');
                const revenue = confirmedBookings.reduce((total: any, booking: any) => 
                    total + (booking.totalAmount || 0), 0);

                return {
                    month,
                    revenue,
                    bookings: confirmedBookings.length,
                    totalBookings: bookings.length
                };
            });
        } catch (error: any) {
            console.error('Error in getMonthlyStats:', error);
            // Return fallback data
            const now = new Date();
            return Array.from({ length: 12 }, (_, i) => ({
                month: new Date(now.getFullYear(), now.getMonth() - (11 - i), 1).toISOString().slice(0, 7),
                revenue: 0,
                bookings: 0,
                totalBookings: 0
            }));
        }
    }

    /**
     * Get revenue report with flexible filters
     */
    async getRevenueReport(filters: AnalyticsFilters & { 
        groupBy?: 'day' | 'month' | 'route';
        limit?: number;
    }): Promise<any[]> {
        try {
            const bookingsQuery = this.buildBookingsQuery(filters);
            const bookingsSnap: any = await this.monitor.measureDbOperation(
                'revenue_report',
                bookingsQuery.limit(filters.limit || 1000).get()
            );

            const bookings = bookingsSnap.docs.map((doc: any) => ({
                id: doc.id,
                ...doc.data()
            }));

            const confirmedBookings = bookings.filter((b: any) => b.status === 'confirmed');

            switch (filters.groupBy) {
                case 'day':
                    return this.groupRevenueByDay(confirmedBookings);
                case 'month':
                    return this.groupRevenueByMonth(confirmedBookings);
                case 'route':
                    return this.groupRevenueByRoute(confirmedBookings);
                default:
                    return this.groupRevenueByDay(confirmedBookings);
            }
        } catch (error: any) {
            console.error('Error in getRevenueReport:', error);
            throw new Error(`Revenue report generation failed: ${error.message}`);
        }
    }

    private groupRevenueByDay(bookings: any[]): any[] {
        const revenueByDay: { [key: string]: number } = {};
        
        bookings.forEach(booking => {
            try {
                const date = booking.bookedAt?.toDate?.()?.toISOString()?.split('T')[0];
                if (date) {
                    revenueByDay[date] = (revenueByDay[date] || 0) + (booking.totalAmount || 0);
                }
            } catch (error) {
                console.error('Error processing booking date for revenue grouping:', error);
            }
        });

        return Object.entries(revenueByDay)
            .map(([date, revenue]) => ({ date, revenue }))
            .sort((a, b) => a.date.localeCompare(b.date));
    }

    private groupRevenueByMonth(bookings: any[]): any[] {
        const revenueByMonth: { [key: string]: number } = {};
        
        bookings.forEach(booking => {
            try {
                const month = booking.bookedAt?.toDate?.()?.toISOString()?.slice(0, 7);
                if (month) {
                    revenueByMonth[month] = (revenueByMonth[month] || 0) + (booking.totalAmount || 0);
                }
            } catch (error) {
                console.error('Error processing booking month for revenue grouping:', error);
            }
        });

        return Object.entries(revenueByMonth)
            .map(([month, revenue]) => ({ month, revenue }))
            .sort((a, b) => a.month.localeCompare(b.month));
    }

    private async groupRevenueByRoute(bookings: any[]): Promise<any[]> {
        const revenueByRoute: { [key: string]: number } = {};
        const routeIds: string[] = [];

        // Collect route stats
        bookings.forEach(booking => {
            const routeId = booking.routeId;
            if (routeId) {
                revenueByRoute[routeId] = (revenueByRoute[routeId] || 0) + (booking.totalAmount || 0);
                if (!routeIds.includes(routeId)) {
                    routeIds.push(routeId);
                }
            }
        });

        // Batch fetch route details
        const routeData = await DatabaseOptimizer.batchGetDocuments(
            db.collection(Collections.ROUTES),
            routeIds
        );

        return routeIds.map(routeId => {
            const route = routeData.get(routeId);
            return {
                routeId,
                routeName: route?.routeName || `${route?.origin} - ${route?.destination}` || 'Unknown Route',
                revenue: revenueByRoute[routeId] || 0
            };
        }).sort((a, b) => b.revenue - a.revenue);
    }
}

export const analyticsService = new AnalyticsService();