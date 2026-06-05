import { db, Collections } from '../config/firebase.config';
import { Timestamp } from 'firebase-admin/firestore';
import { PerformanceMonitor, DatabaseOptimizer } from '../utils/performance.util';
import { emailService } from './email.service';
import { seatLockService } from './seat-lock.service';

export interface BusRegistrationRequest {
    busNumber: string;
    busType: string;
    totalSeats: number;
    amenities?: string[];
    seatLayout: any;
    operatorId: string;
}

export interface ScheduleCreateRequest {
    routeId: string;
    busId: string;
    departureTime: Date;
    arrivalTime: Date;
    pricePerSeat: number;
    operatorId: string;
    status?: string;
}

export interface OperatorFilters {
    operatorId?: string;
    status?: string;
    busType?: string;
    routeId?: string;
    startDate?: string;
    endDate?: string;
    limit?: number;
    offset?: number;
}

export interface RevenueReportRequest {
    operatorId: string;
    startDate?: string;
    endDate?: string;
    groupBy?: 'day' | 'week' | 'month' | 'route';
}

/**
 * Operator Service - Handles all operator-related business logic
 */
export class OperatorService {
    private monitor = PerformanceMonitor.getInstance();

    /**
     * Register a new bus for an operator
     */
    async registerBus(request: BusRegistrationRequest): Promise<any> {
        const { busNumber, busType, totalSeats, amenities, seatLayout, operatorId } = request;

        // Validate input
        if (!busNumber || !busType || !totalSeats || !seatLayout) {
            throw new Error('VALIDATION_ERROR:Missing required bus fields: busNumber, busType, totalSeats, seatLayout');
        }

        if (typeof totalSeats !== 'number' || totalSeats <= 0) {
            throw new Error('VALIDATION_ERROR:totalSeats must be a positive number');
        }

        if (busNumber.trim().length === 0) {
            throw new Error('VALIDATION_ERROR:busNumber cannot be empty');
        }

        try {
            // Check for duplicate bus number
            const existingBusSnap = await this.monitor.measureDbOperation(
                'check_duplicate_bus',
                db.collection(Collections.BUSES)
                    .where('operatorId', '==', operatorId)
                    .where('busNumber', '==', busNumber.trim())
                    .where('status', '!=', 'deactivate')
                    .get()
            );

            if (existingBusSnap.size > 0) {
                throw new Error('DUPLICATE:Bus number already exists');
            }

            // Create bus document
            const busData = {
                operatorId,
                busNumber: busNumber.trim(),
                busType,
                totalSeats,
                amenities: amenities || [],
                seatLayout,
                status: 'active',
                createdAt: Timestamp.now(),
                updatedAt: Timestamp.now()
            };

            const busRef = await this.monitor.measureDbOperation(
                'create_bus',
                db.collection(Collections.BUSES).add(busData)
            );

            // Create bus-level seats in SEATS collection
            await this.initializeBusSeats(busRef.id, seatLayout);

            console.log(`Bus registered successfully: ${busRef.id} for operator ${operatorId}`);

            return {
                busId: busRef.id,
                ...busData,
                createdAt: busData.createdAt.toDate().toISOString(),
                updatedAt: busData.updatedAt.toDate().toISOString()
            };
        } catch (error: any) {
            if (error.message.includes('VALIDATION_ERROR') || error.message.includes('DUPLICATE')) {
                throw error;
            }
            throw new Error(`INTERNAL_ERROR:Failed to register bus: ${error.message}`);
        }
    }

    /**
     * Create a new schedule
     */
    async createSchedule(request: ScheduleCreateRequest): Promise<any> {
        const { routeId, busId, departureTime, arrivalTime, pricePerSeat, operatorId, status = 'active' } = request;

        // Validate input
        if (!routeId || !busId || !departureTime || !arrivalTime || !pricePerSeat) {
            throw new Error('VALIDATION_ERROR:Missing required schedule fields');
        }

        if (pricePerSeat <= 0) {
            throw new Error('VALIDATION_ERROR:pricePerSeat must be positive');
        }

        if (departureTime >= arrivalTime) {
            throw new Error('VALIDATION_ERROR:Departure time must be before arrival time');
        }

        try {
            // Validate that bus and route exist and belong to operator
            const [busDoc, routeDoc] = await Promise.all([
                this.monitor.measureDbOperation('validate_bus', 
                    db.collection(Collections.BUSES).doc(busId).get()),
                this.monitor.measureDbOperation('validate_route', 
                    db.collection(Collections.ROUTES).doc(routeId).get())
            ]);

            if (!busDoc.exists) {
                throw new Error('NOT_FOUND:Bus not found');
            }

            if (!routeDoc.exists) {
                throw new Error('NOT_FOUND:Route not found');
            }

            const busData = busDoc.data()!;
            if (busData.operatorId !== operatorId) {
                throw new Error('FORBIDDEN:Bus does not belong to this operator');
            }

            // Check for schedule conflicts
            await this.checkScheduleConflicts(busId, departureTime, arrivalTime);

            // Create schedule
            const scheduleData = {
                operatorId,
                routeId,
                busId,
                departureTime: Timestamp.fromDate(departureTime),
                arrivalTime: Timestamp.fromDate(arrivalTime),
                pricePerSeat,
                status,
                availableSeats: busData.totalSeats,
                totalSeats: busData.totalSeats,
                createdAt: Timestamp.now(),
                updatedAt: Timestamp.now()
            };

            const scheduleRef = await this.monitor.measureDbOperation(
                'create_schedule',
                db.collection(Collections.SCHEDULES).add(scheduleData)
            );

            // Initialize seat availability using the bus seat layout
            await seatLockService.initializeSeats(scheduleRef.id, busId, busData.seatLayout);

            console.log(`Schedule created successfully: ${scheduleRef.id} for operator ${operatorId}`);

            return {
                scheduleId: scheduleRef.id,
                ...scheduleData,
                departureTime: scheduleData.departureTime.toDate().toISOString(),
                arrivalTime: scheduleData.arrivalTime.toDate().toISOString(),
                createdAt: scheduleData.createdAt.toDate().toISOString(),
                updatedAt: scheduleData.updatedAt.toDate().toISOString()
            };
        } catch (error: any) {
            if (error.message.includes('VALIDATION_ERROR') || 
                error.message.includes('NOT_FOUND') || 
                error.message.includes('FORBIDDEN') ||
                error.message.includes('CONFLICT')) {
                throw error;
            }
            throw new Error(`INTERNAL_ERROR:Failed to create schedule: ${error.message}`);
        }
    }

    /**
     * Get operator's buses with optional filtering
     */
    async getBuses(operatorId: string, filters: OperatorFilters = {}): Promise<any[]> {
        try {
            let query: any = db.collection(Collections.BUSES);

            if (filters.status) {
                query = query.where('status', '==', filters.status);
            }

            if (filters.busType) {
                query = query.where('busType', '==', filters.busType);
            }

            const busesSnap: any = await this.monitor.measureDbOperation(
                'get_operator_buses',
                query.orderBy('createdAt', 'desc').get()
            );

            return busesSnap.docs.map((doc: any) => ({
                busId: doc.id,
                ...doc.data(),
                createdAt: doc.data().createdAt?.toDate()?.toISOString(),
                updatedAt: doc.data().updatedAt?.toDate()?.toISOString()
            }));
        } catch (error: any) {
            console.error('Error fetching operator buses:', error);
            throw new Error(`INTERNAL_ERROR:Failed to retrieve buses: ${error.message}`);
        }
    }

    /**
     * Get operator's schedules with optional filtering
     */
    async getOperatorSchedules(operatorId: string, filters: OperatorFilters = {}): Promise<any[]> {
        try {
            let query: any = db.collection(Collections.SCHEDULES)
                .where('operatorId', '==', operatorId);

            if (filters.status) {
                query = query.where('status', '==', filters.status);
            }

            if (filters.routeId) {
                query = query.where('routeId', '==', filters.routeId);
            }

            if (filters.startDate) {
                const startTimestamp = Timestamp.fromDate(new Date(filters.startDate));
                query = query.where('departureTime', '>=', startTimestamp);
            }

            if (filters.endDate) {
                const endTimestamp = Timestamp.fromDate(new Date(filters.endDate));
                query = query.where('departureTime', '<=', endTimestamp);
            }

            const schedulesSnap: any = await this.monitor.measureDbOperation(
                'get_operator_schedules',
                query.orderBy('departureTime', 'desc').get()
            );

            // Enrich with route and bus data
            const schedules = await Promise.all(
                schedulesSnap.docs.map(async (doc: any) => {
                    const scheduleData = doc.data();
                    
                    // Fetch route and bus data in parallel
                    const [routeDoc, busDoc] = await Promise.all([
                        db.collection(Collections.ROUTES).doc(scheduleData.routeId).get(),
                        db.collection(Collections.BUSES).doc(scheduleData.busId).get()
                    ]);

                    return {
                        id: doc.id,
                        ...scheduleData,
                        departureTime: scheduleData.departureTime?.toDate()?.toISOString(),
                        arrivalTime: scheduleData.arrivalTime?.toDate()?.toISOString(),
                        createdAt: scheduleData.createdAt?.toDate()?.toISOString(),
                        updatedAt: scheduleData.updatedAt?.toDate()?.toISOString(),
                        route: routeDoc.exists ? { id: routeDoc.id, ...routeDoc.data() } : null,
                        bus: busDoc.exists ? { id: busDoc.id, ...busDoc.data() } : null
                    };
                })
            );

            return schedules;
        } catch (error: any) {
            console.error('Error fetching operator schedules:', error);
            throw new Error(`INTERNAL_ERROR:Failed to retrieve schedules: ${error.message}`);
        }
    }

    /**
     * Update bus information
     */
    async updateBus(busId: string, operatorId: string, updateData: Partial<BusRegistrationRequest>): Promise<any> {
        try {
            const busDoc = await this.monitor.measureDbOperation(
                'get_bus_for_update',
                db.collection(Collections.BUSES).doc(busId).get()
            );

            if (!busDoc.exists) {
                throw new Error('NOT_FOUND:Bus not found');
            }

            const busData = busDoc.data()!;
            if (busData.operatorId !== operatorId) {
                throw new Error('FORBIDDEN:Bus does not belong to this operator');
            }

            // If bus number is being updated, check for duplicates
            if (updateData.busNumber && updateData.busNumber !== busData.busNumber) {
                const existingBusSnap = await db.collection(Collections.BUSES)
                    .where('operatorId', '==', operatorId)
                    .where('busNumber', '==', updateData.busNumber.trim())
                    .where('status', '!=', 'deactivate')
                    .get();

                if (existingBusSnap.size > 0) {
                    throw new Error('DUPLICATE:Bus number already exists');
                }
            }

            const updatedData = {
                ...updateData,
                updatedAt: Timestamp.now()
            };

            await this.monitor.measureDbOperation(
                'update_bus',
                db.collection(Collections.BUSES).doc(busId).update(updatedData)
            );

            // If seat layout is being updated, update bus-level seats
            if (updateData.seatLayout) {
                await this.updateBusSeats(busId, updateData.seatLayout);
            }

            return {
                id: busId,
                ...busData,
                ...updatedData,
                updatedAt: updatedData.updatedAt.toDate().toISOString()
            };
        } catch (error: any) {
            if (error.message.includes('NOT_FOUND') || 
                error.message.includes('FORBIDDEN') || 
                error.message.includes('DUPLICATE')) {
                throw error;
            }
            throw new Error(`INTERNAL_ERROR:Failed to update bus: ${error.message}`);
        }
    }

    /**
     * Delete/deactivate a bus
     */
    async deleteBus(busId: string, operatorId: string): Promise<{ success: boolean; message: string }> {
        try {
            const busDoc = await db.collection(Collections.BUSES).doc(busId).get();

            if (!busDoc.exists) {
                throw new Error('NOT_FOUND:Bus not found');
            }

            const busData = busDoc.data()!;
            if (busData.operatorId !== operatorId) {
                throw new Error('FORBIDDEN:Bus does not belong to this operator');
            }

            // Check for active schedules
            const activeSchedulesSnap = await db.collection(Collections.SCHEDULES)
                .where('busId', '==', busId)
                .where('status', '==', 'active')
                .where('departureTime', '>', Timestamp.now())
                .get();

            if (activeSchedulesSnap.size > 0) {
                throw new Error('CONFLICT:Cannot delete bus with active future schedules');
            }

            // Soft delete by updating status
            await db.collection(Collections.BUSES).doc(busId).update({
                status: 'deactivate',
                updatedAt: Timestamp.now()
            });

            return {
                success: true,
                message: 'Bus deleted successfully'
            };
        } catch (error: any) {
            if (error.message.includes('NOT_FOUND') || 
                error.message.includes('FORBIDDEN') || 
                error.message.includes('CONFLICT')) {
                throw error;
            }
            throw new Error(`INTERNAL_ERROR:Failed to delete bus: ${error.message}`);
        }
    }

    /**
     * Generate revenue report for operator
     */
    async generateRevenueReport(request: RevenueReportRequest): Promise<any> {
        const { operatorId, startDate, endDate, groupBy = 'day' } = request;

        try {
            // Build bookings query
            let query: any = db.collection(Collections.BOOKINGS)
                .where('operatorId', '==', operatorId)
                .where('status', '==', 'confirmed');

            if (startDate) {
                query = query.where('bookedAt', '>=', Timestamp.fromDate(new Date(startDate)));
            }

            if (endDate) {
                query = query.where('bookedAt', '<=', Timestamp.fromDate(new Date(endDate)));
            }

            const bookingsSnap: any = await this.monitor.measureDbOperation(
                'revenue_report_bookings',
                query.get()
            );

            const bookings = bookingsSnap.docs.map((doc: any) => doc.data());

            // Group by specified period
            const reportData = this.groupRevenueData(bookings, groupBy);

            // Calculate summary statistics
            const totalRevenue = bookings.reduce((sum: number, booking: any) => sum + (booking.totalAmount || 0), 0);
            const totalBookings = bookings.length;
            const averageBookingValue = totalBookings > 0 ? totalRevenue / totalBookings : 0;

            return {
                summary: {
                    totalRevenue,
                    totalBookings,
                    averageBookingValue: Math.round(averageBookingValue * 100) / 100,
                    reportPeriod: { startDate, endDate },
                    groupBy
                },
                data: reportData
            };
        } catch (error: any) {
            console.error('Error generating revenue report:', error);
            throw new Error(`INTERNAL_ERROR:Failed to generate revenue report: ${error.message}`);
        }
    }

    // Private helper methods

    private async checkScheduleConflicts(busId: string, departureTime: Date, arrivalTime: Date): Promise<void> {
        const conflictQuery = db.collection(Collections.SCHEDULES)
            .where('busId', '==', busId)
            .where('status', '==', 'active');

        const existingSchedules = await conflictQuery.get();

        for (const doc of existingSchedules.docs) {
            const schedule = doc.data();
            const existingDeparture = schedule.departureTime.toDate();
            const existingArrival = schedule.arrivalTime.toDate();

            // Check for time overlap
            const hasConflict = (
                (departureTime >= existingDeparture && departureTime < existingArrival) ||
                (arrivalTime > existingDeparture && arrivalTime <= existingArrival) ||
                (departureTime <= existingDeparture && arrivalTime >= existingArrival)
            );

            if (hasConflict) {
                throw new Error(`CONFLICT:Bus is already scheduled during this time period`);
            }
        }
    }

    private groupRevenueData(bookings: any[], groupBy: string): any[] {
        const revenueGroups: { [key: string]: { revenue: number, bookings: number } } = {};

        bookings.forEach(booking => {
            try {
                const bookingDate = booking.bookedAt?.toDate() || new Date(booking.bookedAt);
                let groupKey: string;

                switch (groupBy) {
                    case 'day':
                        groupKey = bookingDate.toISOString().split('T')[0];
                        break;
                    case 'week':
                        const weekStart = new Date(bookingDate);
                        weekStart.setDate(bookingDate.getDate() - bookingDate.getDay());
                        groupKey = weekStart.toISOString().split('T')[0];
                        break;
                    case 'month':
                        groupKey = bookingDate.toISOString().slice(0, 7);
                        break;
                    case 'route':
                        groupKey = booking.routeId || 'unknown';
                        break;
                    default:
                        groupKey = bookingDate.toISOString().split('T')[0];
                }

                if (!revenueGroups[groupKey]) {
                    revenueGroups[groupKey] = { revenue: 0, bookings: 0 };
                }

                revenueGroups[groupKey].revenue += booking.totalAmount || 0;
                revenueGroups[groupKey].bookings += 1;
            } catch (error) {
                console.error('Error processing booking for revenue grouping:', error);
            }
        });

        return Object.entries(revenueGroups)
            .map(([key, data]) => ({
                period: key,
                revenue: data.revenue,
                bookings: data.bookings
            }))
            .sort((a, b) => a.period.localeCompare(b.period));
    }

    /**
     * Initialize bus-level seats when a bus is created
     */
    private async initializeBusSeats(busId: string, seatLayout: any): Promise<void> {
        try {
            const seatsRef = db.collection(Collections.SEATS);
            const batch = db.batch();

            for (const seat of seatLayout.seats) {
                // Use predictable ID: busId_seatNumber (without scheduleId)
                const seatDocRef = seatsRef.doc(`${busId}_${seat.seatNumber}`);
                batch.set(seatDocRef, {
                    seatId: seatDocRef.id,
                    busId,
                    // No scheduleId - this is a bus-level seat
                    seatNumber: seat.seatNumber,
                    status: 'available',
                    createdAt: Timestamp.now(),
                    updatedAt: Timestamp.now(),
                });
            }

            await batch.commit();
            console.log(`Initialized ${seatLayout.seats.length} bus-level seats for bus ${busId}`);
        } catch (error) {
            console.error('Error initializing bus seats:', error);
            throw error;
        }
    }

    /**
     * Update bus-level seats when seat layout changes
     */
    private async updateBusSeats(busId: string, seatLayout: any): Promise<void> {
        try {
            // Delete existing bus-level seats
            const existingSeats = await db.collection(Collections.SEATS)
                .where('busId', '==', busId)
                .get();
                
            const busLevelSeats = existingSeats.docs.filter(doc => !doc.data().scheduleId);
            
            if (busLevelSeats.length > 0) {
                const deleteBatch = db.batch();
                busLevelSeats.forEach(doc => deleteBatch.delete(doc.ref));
                await deleteBatch.commit();
            }

            // Create new bus-level seats
            await this.initializeBusSeats(busId, seatLayout);
            
            console.log(`Updated bus-level seats for bus ${busId}`);
        } catch (error) {
            console.error('Error updating bus seats:', error);
            throw error;
        }
    }
}

export const operatorService = new OperatorService();