import { Response } from 'express';
import { AuthenticatedRequest } from '../middleware/auth.middleware';
import { responseSuccess, responseError } from '../utils/response.util';
import { db, Collections, Timestamp } from '../config/firebase.config';
import { analyticsService, AnalyticsFilters } from '../services/analytics.service';
import { operatorService, BusRegistrationRequest, ScheduleCreateRequest, OperatorFilters } from '../services/operator.service';
import { bookingService } from '../services/booking.service';
import { emailService } from '../services/email.service';
import { seatLockService } from '../services/seat-lock.service';
import { PerformanceMonitor } from '../utils/performance.util';

export class OperatorController {
    private monitor = PerformanceMonitor.getInstance();

    /**
     * Register a new bus for the operator
     */
    async registerBus(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { busNumber, busType, totalSeats, amenities, seatLayout } = req.body;
            const operatorId = req.user!.uid;

            const busRequest: BusRegistrationRequest = {
                busNumber,
                busType,
                totalSeats,
                amenities,
                seatLayout,
                operatorId
            };

            const busData = await operatorService.registerBus(busRequest);
            res.status(201).json(responseSuccess(busData));
        } catch (error: any) {
            console.error('Register bus error:', error.message);

            if (error.message.includes('VALIDATION_ERROR')) {
                res.status(400).json(responseError('VALIDATION_ERROR', error.message.split(':')[1]));
            } else if (error.message.includes('DUPLICATE')) {
                res.status(400).json(responseError('DUPLICATE', error.message.split(':')[1]));
            } else {
                res.status(500).json(responseError('INTERNAL_ERROR', 'Failed to register bus'));
            }
        }
    }
    /**
     * Get operator's buses
     */
    async getBuses(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const operatorId = req.user!.uid;
            const filters = this.buildOperatorFilters(req.query);
            
            const buses = await operatorService.getBuses(operatorId, filters);
            res.status(200).json(responseSuccess(buses));
        } catch (error: any) {
            console.error('Error in getBuses:', error.message);
            res.status(500).json(responseError('INTERNAL_ERROR', 'Failed to retrieve buses'));
        }
    }

    /**
     * Get operator's buses (admin view - all buses)
     */
    async getOperatorBuses(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const operatorId = req.user!.uid;
            console.log(`Admin ${operatorId} fetching all buses`);
            
            // For admin view, fetch all buses regardless of operator
            const filters: OperatorFilters = { 
                ...this.buildOperatorFilters(req.query),
                // Remove operatorId filter for admin view
            };
            
            const buses = await operatorService.getBuses('', filters); // Empty operatorId for all buses
            res.status(200).json(responseSuccess(buses));
        } catch (error: any) {
            console.error('Error in getOperatorBuses:', error.message);
            res.status(500).json(responseError('INTERNAL_ERROR', 'Failed to retrieve operator buses'));
        }
    }

    /**
     * Update an existing bus
     */
    async updateBus(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { busId } = req.params;
            const { busNumber, busType, totalSeats, amenities, seatLayout, status } = req.body;
            const operatorId = req.user!.uid;

            if (!busId) {
                res.status(400).json(responseError('BAD_REQUEST', 'Bus ID is required'));
                return;
            }

            // Get the existing bus
            const busDoc = await db.collection(Collections.BUSES).doc(busId).get();

            if (!busDoc.exists) {
                res.status(404).json(responseError('NOT_FOUND', 'Bus not found'));
                return;
            }

            // Operators are admins, so they can update any bus
            console.log(`Operator/Admin ${operatorId} updating bus ${busId}`);

            // Prepare update data (only include fields that are provided)
            const updateData: any = {
                updatedAt: Timestamp.now()
            };

            if (busNumber !== undefined) updateData.busNumber = busNumber;
            if (busType !== undefined) updateData.busType = busType;
            if (totalSeats !== undefined) updateData.totalSeats = totalSeats;
            if (amenities !== undefined) updateData.amenities = amenities;
            if (seatLayout !== undefined) updateData.seatLayout = seatLayout;
            if (status !== undefined) updateData.status = status;

            // Update the bus
            await db.collection(Collections.BUSES).doc(busId).update(updateData);

            // Get the updated bus data
            const updatedBusDoc = await db.collection(Collections.BUSES).doc(busId).get();
            const updatedBus = {
                id: updatedBusDoc.id,
                ...updatedBusDoc.data()
            };

            console.log(`Bus ${busId} updated successfully by operator/admin ${operatorId}`);
            res.status(200).json(responseSuccess(updatedBus));
        } catch (error: any) {
            console.error('Error in updateBus:', error);
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    /**
     * Delete a bus
     */
    async deleteBus(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { busId } = req.params;
            const operatorId = req.user!.uid;

            if (!busId) {
                res.status(400).json(responseError('BAD_REQUEST', 'Bus ID is required'));
                return;
            }

            // Get the existing bus
            const busDoc = await db.collection(Collections.BUSES).doc(busId).get();

            if (!busDoc.exists) {
                res.status(404).json(responseError('NOT_FOUND', 'Bus not found'));
                return;
            }

            // Operators are admins, so they can delete any bus
            console.log(`Operator/Admin ${operatorId} deleting bus ${busId}`);

            // Check if bus has active schedules
            const activeSchedulesSnap = await db.collection(Collections.SCHEDULES)
                .where('busId', '==', busId)
                .where('status', '==', 'active')
                .get();

            if (activeSchedulesSnap.size > 0) {
                res.status(400).json(responseError('BAD_REQUEST', 'Cannot delete bus with active schedules'));
                return;
            }

            // Soft delete - update status to 'deactivate'
            await db.collection(Collections.BUSES).doc(busId).update({
                status: 'deactivate',
                updatedAt: Timestamp.now()
            });

            console.log(`Bus ${busId} deleted successfully by operator/admin ${operatorId}`);
            res.status(200).json(responseSuccess({ message: 'Bus deleted successfully' }));
        } catch (error: any) {
            console.error('Error in deleteBus:', error);
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    /**
     * Create a new schedule
     */
    async createSchedule(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { routeId, busId, departureTime, arrivalTime, pricePerSeat } = req.body;
            const operatorId = req.user!.uid;

            if (!routeId || !busId || !departureTime || !arrivalTime || !pricePerSeat) {
                res.status(400).json(responseError('BAD_REQUEST', 'Missing required schedule fields'));
                return;
            }

            // Verify bus belongs to operator
            const busDoc = await db.collection(Collections.BUSES).doc(busId).get();
            if (!busDoc.exists || busDoc.data()?.operatorId !== operatorId) {
                res.status(403).json(responseError('FORBIDDEN', 'Bus not found or access denied'));
                return;
            }

            // Verify route exists
            const routeDoc = await db.collection(Collections.ROUTES).doc(routeId).get();
            if (!routeDoc.exists) {
                res.status(404).json(responseError('NOT_FOUND', 'Route not found'));
                return;
            }

            const busData = busDoc.data();

            const scheduleData = {
                scheduleId: '',
                operatorId,
                routeId,
                busId,
                departureTime: Timestamp.fromDate(new Date(departureTime)),
                arrivalTime: Timestamp.fromDate(new Date(arrivalTime)),
                pricePerSeat,
                availableSeats: busData?.totalSeats,
                status: 'active',
                createdAt: Timestamp.now(),
                updatedAt: Timestamp.now(),
            };

            const scheduleRef = await db.collection(Collections.SCHEDULES).add(scheduleData);
            const scheduleId = scheduleRef.id;
            await scheduleRef.update({ scheduleId });

            // Initialize seats
            await seatLockService.initializeSeats(
                scheduleId,
                busId,
                busData?.seatLayout
            );

            res.status(201).json(responseSuccess({ ...scheduleData, scheduleId }));
        } catch (error: any) {
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    /**
     * Get schedules (operators are admins - show all schedules)
     */
    async getSchedules(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const operatorId = req.user!.uid;
            
            console.log(`Operator/Admin ${operatorId} fetching all schedules`);

            // Since operators are admins, show all schedules
            let schedulesQuery: any = db.collection(Collections.SCHEDULES)
                .where('status', '!=', 'deactivate')
                .limit(100); // Limit for performance

            const schedulesSnap = await schedulesQuery.get();
            console.log(`Found ${schedulesSnap.size} schedules`);

            const schedules = [];
            
            for (const doc of schedulesSnap.docs) {
                try {
                    const data = doc.data();

                    // Batch fetch bus and route details
                    const [busDoc, routeDoc] = await Promise.all([
                        db.collection(Collections.BUSES).doc(data.busId).get(),
                        db.collection(Collections.ROUTES).doc(data.routeId).get()
                    ]);

                    schedules.push({
                        ...data,
                        bus: busDoc.exists ? busDoc.data() : null,
                        route: routeDoc.exists ? routeDoc.data() : null
                    });
                } catch (docError: any) {
                    console.error(`Error processing schedule ${doc.id}:`, docError);
                    // Continue with other schedules
                }
            }

            // Sort by departure time
            schedules.sort((a: any, b: any) => {
                const dateA = a.departureTime?.toDate?.() || new Date(0);
                const dateB = b.departureTime?.toDate?.() || new Date(0);
                return dateA.getTime() - dateB.getTime();
            });

            console.log(`Successfully processed ${schedules.length} schedules`);
            res.status(200).json(responseSuccess(schedules));
        } catch (error: any) {
            console.error('Error in getSchedules:', error);
            console.error('Error stack:', error.stack);
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    /**
     * Update any schedule (super admin access)
     */
    async updateSchedule(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { scheduleId } = req.params;
            const { departureTime, arrivalTime, pricePerSeat, status } = req.body;
            const operatorId = req.user!.uid;

            // Verify schedule exists (no operator restriction for super admin)
            const scheduleDoc = await db.collection(Collections.SCHEDULES).doc(scheduleId).get();
            if (!scheduleDoc.exists) {
                res.status(404).json(responseError('NOT_FOUND', 'Schedule not found'));
                return;
            }

            console.log(`Super admin ${operatorId} updating schedule ${scheduleId}`);

            const updateData: any = {
                updatedAt: Timestamp.now()
            };

            if (departureTime) updateData.departureTime = Timestamp.fromDate(new Date(departureTime));
            if (arrivalTime) updateData.arrivalTime = Timestamp.fromDate(new Date(arrivalTime));
            if (pricePerSeat) updateData.pricePerSeat = pricePerSeat;
            if (status) updateData.status = status;

            await db.collection(Collections.SCHEDULES).doc(scheduleId).update(updateData);

            res.status(200).json(responseSuccess({ scheduleId, ...updateData }));
        } catch (error: any) {
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    /**
     * Delete any schedule (super admin access)
     */
    async deleteSchedule(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { scheduleId } = req.params;
            const operatorId = req.user!.uid;

            // Verify schedule exists (no operator restriction for super admin)
            const scheduleDoc = await db.collection(Collections.SCHEDULES).doc(scheduleId).get();
            if (!scheduleDoc.exists) {
                res.status(404).json(responseError('NOT_FOUND', 'Schedule not found'));
                return;
            }

            console.log(`Super admin ${operatorId} deleting schedule ${scheduleId}`);

            // Check if there are any confirmed bookings
            const bookingsSnap = await db.collection(Collections.BOOKINGS)
                .where('scheduleId', '==', scheduleId)
                .where('status', '==', 'confirmed')
                .limit(1)
                .get();

            if (!bookingsSnap.empty) {
                res.status(400).json(responseError('BAD_REQUEST', 'Cannot delete schedule with confirmed bookings'));
                return;
            }

            await db.collection(Collections.SCHEDULES).doc(scheduleId).delete();

            res.status(200).json(responseSuccess({ message: 'Schedule deleted successfully' }));
        } catch (error: any) {
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    /**
     * Get seat allocation for any schedule (super admin access)
     */
    async getScheduleSeats(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { scheduleId } = req.params;
            const operatorId = req.user!.uid;

            // Verify schedule exists (no operator restriction for super admin)
            const scheduleDoc = await db.collection(Collections.SCHEDULES).doc(scheduleId).get();
            if (!scheduleDoc.exists) {
                res.status(404).json(responseError('NOT_FOUND', 'Schedule not found'));
                return;
            }

            const scheduleData = scheduleDoc.data()!;

            // Get bus data to access seat layout
            const busDoc = await db.collection(Collections.BUSES).doc(scheduleData.busId).get();
            if (!busDoc.exists) {
                res.status(404).json(responseError('NOT_FOUND', 'Bus not found'));
                return;
            }

            const busData = busDoc.data()!;
            const seatLayout = busData.seatLayout;

            console.log(`Super admin ${operatorId} accessing seats for schedule ${scheduleId}`);

            // Get dynamic seat status from seats collection (schedule-specific first, then bus-level)
            let seatsSnap = await db.collection(Collections.SEATS)
                .where('scheduleId', '==', scheduleId)
                .get();

            // If no schedule-specific seats, get bus-level seats
            if (seatsSnap.empty) {
                const allBusSeats = await db.collection(Collections.SEATS)
                    .where('busId', '==', scheduleData.busId)
                    .get();
                
                // Filter for bus-level seats (those without scheduleId)
                const busLevelSeats = allBusSeats.docs.filter(doc => !doc.data().scheduleId);
                seatsSnap = { docs: busLevelSeats, empty: busLevelSeats.length === 0 } as any;
            }

            const seatStatusMap = new Map();
            seatsSnap.docs.forEach(doc => {
                const data = doc.data();
                seatStatusMap.set(data.seatNumber, {
                    status: data.status,
                    lockedBy: data.lockedBy,
                    lockExpiry: data.lockExpiry,
                    bookedBy: data.bookedBy,
                    bookingId: data.bookingId
                });
            });

            // If still no seats found, initialize them from bus layout
            if (seatsSnap.empty && seatLayout?.seats?.length > 0) {
                console.log(`Initializing seats for schedule ${scheduleId}`);
                await seatLockService.initializeSeats(scheduleId, scheduleData.busId, seatLayout);
                
                // Re-fetch the newly created seats
                seatsSnap = await db.collection(Collections.SEATS)
                    .where('scheduleId', '==', scheduleId)
                    .get();
                    
                seatsSnap.docs.forEach(doc => {
                    const data = doc.data();
                    seatStatusMap.set(data.seatNumber, {
                        status: data.status,
                        lockedBy: data.lockedBy,
                        lockExpiry: data.lockExpiry,
                        bookedBy: data.bookedBy,
                        bookingId: data.bookingId
                    });
                });
            }

            // Get bookings for this schedule to get passenger details for booked seats
            const bookingsSnap = await db.collection(Collections.BOOKINGS)
                .where('scheduleId', '==', scheduleId)
                .get();

            const bookings = bookingsSnap.docs.map(doc => doc.data());
            const seatBookingMap = new Map();

            bookings.forEach(booking => {
                booking.seatNumbers?.forEach((seatNumber: string) => {
                    seatBookingMap.set(seatNumber, {
                        bookingId: booking.bookingId,
                        passengerName: booking.passengerDetails?.name,
                        passengerPhone: booking.passengerDetails?.phone,
                        status: booking.status
                    });
                });
            });

            // Combine bus seat layout with dynamic status
            const seats = (seatLayout?.seats || []).map((seat: any) => {
                const seatStatus = seatStatusMap.get(seat.seatNumber) || {
                    status: 'available'
                };
                
                return {
                    ...seat,
                    ...seatStatus,
                    scheduleId,
                    booking: seatBookingMap.get(seat.seatNumber)
                };
            });

            res.status(200).json(responseSuccess({
                scheduleId,
                seats: seats,
                summary: {
                    totalSeats: seats.length,
                    availableSeats: seats.filter((s:any) => s.status === 'available').length,
                    bookedSeats: seats.filter((s:any) => s.status === 'booked').length,
                    lockedSeats: seats.filter((s:any) => s.status === 'locked').length
                }
            }));
        } catch (error: any) {
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    /**
     * Create Operator Profile
     */
    async createProfile(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { companyName, licenseNumber, contactEmail, contactPhone } = req.body;
            const userId = req.user!.uid;

            if (!companyName || !licenseNumber || !contactEmail || !contactPhone) {
                res.status(400).json(responseError('VALIDATION_ERROR', 'All fields are required'));
                return;
            }

            const operatorData = {
                operatorId: userId, // Use userId as operatorId for 1:1 mapping
                userId,
                companyName,
                licenseNumber,
                contactEmail,
                contactPhone,
                isVerified: false,
                createdAt: Timestamp.now(),
            };

            await db.collection(Collections.OPERATORS).doc(userId).set(operatorData);

            // Also update user role just in case
            await db.collection(Collections.USERS).doc(userId).update({
                role: 'operator'
            });

            res.status(201).json(responseSuccess(operatorData));
        } catch (error: any) {
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    /**
     * Get all bookings (super admin access)
     */
    async getBookings(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const operatorId = req.user!.uid;
            console.log(`Operator/Admin ${operatorId} fetching all bookings`);
            
            // Since operators are admins, show all bookings in the system
            const bookingsSnap = await db.collection(Collections.BOOKINGS).get();

            console.log(`Found ${bookingsSnap.size} total bookings in system`);
            
            const bookings = bookingsSnap.docs.map(doc => {
                const data = doc.data();
                return {
                    id: doc.id,
                    ...data
                };
            });

            // Sort by booking date (newest first)
            bookings.sort((a: any, b: any) => {
                const dateA = a.bookedAt?.toDate?.() || new Date(0);
                const dateB = b.bookedAt?.toDate?.() || new Date(0);
                return dateB.getTime() - dateA.getTime();
            });

            console.log(`Returning ${bookings.length} sorted bookings`);
            res.json(responseSuccess(bookings));
        } catch (error: any) {
            console.error('Error in getBookings:', error);
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    /**
     * Get operator analytics - Optimized for performance
     */
    async getAnalytics(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const operatorId = req.user!.uid;
            const { startDate, endDate } = req.query;
            
            console.log(`Operator/Admin ${operatorId} fetching system analytics`);

            const filters: AnalyticsFilters = {
                startDate: startDate as string,
                endDate: endDate as string,
                // Note: For system-wide analytics, we don't filter by operatorId
            };

            const analyticsData = await analyticsService.getSystemAnalytics(filters);
            res.json(responseSuccess(analyticsData));
        } catch (error: any) {
            console.error('Error in getAnalytics:', error.message);
            res.status(500).json(responseError('INTERNAL_ERROR', 'Failed to generate analytics'));
        }
    }

    /**
     * Process booking statistics efficiently in memory
     */
    private processBookingStatistics(bookings: any[]) {
        const stats = {
            totalBookings: bookings.length,
            totalRevenue: 0,
            confirmedBookings: 0,
            cancelledBookings: 0,
            pendingBookings: 0,
            refundedAmount: 0,
            revenueByDate: {} as Record<string, number>,
            bookingsByStatus: {} as Record<string, number>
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

        return stats;
    }

    /**
     * Calculate occupancy rate efficiently
     */
    private calculateOccupancyRate(bookings: any[], schedulesSnap: any, busesSnap: any): number {
        const confirmedBookings = bookings.filter((b: any) => b.status === 'confirmed');
        const totalSeatsBooked = confirmedBookings.reduce((total: number, booking: any) => 
            total + (booking.seatNumbers?.length || 0), 0);

        // Create a bus lookup map for O(1) access
        const busLookup: Record<string, number> = {};
        busesSnap.docs.forEach((bus: any) => {
            busLookup[bus.id] = bus.data()?.totalSeats || 0;
        });

        const totalSeatsOffered = schedulesSnap.docs.reduce((total: number, doc: any) => {
            const scheduleData = doc.data();
            return total + (busLookup[scheduleData.busId] || 0);
        }, 0);

        return totalSeatsOffered > 0 ? (totalSeatsBooked / totalSeatsOffered) * 100 : 0;
    }

    /**
     * Get top performing routes - Optimized to fix N+1 query problem
     */
    private async getTopRoutesOptimized(bookings: any[]): Promise<any[]> {
        try {
            const routeStats: Record<string, { revenue: number; bookings: number }> = {};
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

            // Batch fetch all routes in parallel - fixes N+1 query problem
            const routePromises = routeIds.map(routeId => 
                db.collection(Collections.ROUTES).doc(routeId).get().catch(error => {
                    console.error(`Error fetching route ${routeId}:`, error);
                    return null;
                })
            );

            const routeDocs = await Promise.all(routePromises);
            
            // Build final result with route names
            const results = routeIds.map((routeId, index) => {
                const routeDoc = routeDocs[index];
                const routeData = routeDoc?.exists ? routeDoc.data() : null;
                
                return {
                    routeId,
                    routeName: routeData?.routeName || `${routeData?.origin} - ${routeData?.destination}` || 'Unknown Route',
                    revenue: routeStats[routeId].revenue,
                    bookings: routeStats[routeId].bookings
                };
            });

            return results
                .sort((a, b) => b.revenue - a.revenue)
                .slice(0, 5);
        } catch (error: any) {
            console.error('Error in getTopRoutesOptimized:', error);
            return [];
        }
    }

    /**
     * Get monthly statistics for the last 12 months - Optimized with parallel execution
     */
    private async getMonthlyStatsOptimized(startDate?: any, endDate?: any): Promise<any[]> {
        try {
            const now = new Date();
            const monthQueries: Promise<{ month: string, bookingsSnap: any }>[] = [];

            // Create all 12 queries but don't execute yet
            for (let i = 11; i >= 0; i--) {
                const monthStart = new Date(now.getFullYear(), now.getMonth() - i, 1);
                const monthEnd = new Date(now.getFullYear(), now.getMonth() - i + 1, 0);

                let bookingsQuery: any = db.collection(Collections.BOOKINGS)
                    .where('bookedAt', '>=', Timestamp.fromDate(monthStart))
                    .where('bookedAt', '<=', Timestamp.fromDate(monthEnd));

                // Add the query promise to the array
                const queryPromise = bookingsQuery.limit(500).get()
                    .then((snap: any) => ({
                        month: monthStart.toISOString().slice(0, 7), // YYYY-MM format
                        bookingsSnap: snap
                    }))
                    .catch((error: any) => {
                        console.error(`Error processing month ${i}:`, error);
                        return {
                            month: monthStart.toISOString().slice(0, 7),
                            bookingsSnap: null
                        };
                    });

                monthQueries.push(queryPromise);
            }

            // Execute all queries in parallel
            const monthResults = await Promise.all(monthQueries);

            // Process results efficiently
            const monthlyData = monthResults.map(result => {
                if (!result.bookingsSnap) {
                    return {
                        month: result.month,
                        revenue: 0,
                        bookings: 0,
                        totalBookings: 0
                    };
                }

                const bookings = result.bookingsSnap.docs.map((doc: any) => doc.data());
                const confirmedBookings = bookings.filter((b: any) => b.status === 'confirmed');
                const revenue = confirmedBookings.reduce((total: any, booking: any) => 
                    total + (booking.totalAmount || 0), 0);

                return {
                    month: result.month,
                    revenue,
                    bookings: confirmedBookings.length,
                    totalBookings: bookings.length
                };
            });

            return monthlyData;
        } catch (error: any) {
            console.error('Error in getMonthlyStatsOptimized:', error);
            // Return empty array with 12 months of zero data as fallback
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
     * Get detailed revenue report (operator/admin access)
     */
    async getRevenueReport(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const operatorId = req.user!.uid;
            const { startDate, endDate, groupBy = 'day' } = req.query;

            console.log(`Operator/Admin ${operatorId} generating system revenue report`);

            let bookingsQuery: any = db.collection(Collections.BOOKINGS)
                .where('status', '==', 'confirmed');

            if (startDate) {
                bookingsQuery = bookingsQuery.where('bookedAt', '>=', 
                    Timestamp.fromDate(new Date(startDate as string)));
            }
            if (endDate) {
                bookingsQuery = bookingsQuery.where('bookedAt', '<=', 
                    Timestamp.fromDate(new Date(endDate as string)));
            }

            const bookingsSnap = await bookingsQuery.get();
            const bookings = bookingsSnap.docs.map((doc:any) => doc.data());

            // Group bookings by date/month/year based on groupBy parameter
            const groupedData: Record<string, { revenue: number; bookings: number; tickets: number }> = {};

            bookings.forEach((booking:any) => {
                const date = booking.bookedAt.toDate();
                let key: string;

                switch (groupBy) {
                    case 'month':
                        key = `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}`;
                        break;
                    case 'year':
                        key = String(date.getFullYear());
                        break;
                    default: // day
                        key = date.toISOString().split('T')[0];
                        break;
                }

                if (!groupedData[key]) {
                    groupedData[key] = { revenue: 0, bookings: 0, tickets: 0 };
                }

                groupedData[key].revenue += booking.totalAmount;
                groupedData[key].bookings++;
                groupedData[key].tickets += booking.seatNumbers.length;
            });

            const report = Object.entries(groupedData)
                .map(([period, data]) => ({
                    period,
                    ...data
                }))
                .sort((a, b) => a.period.localeCompare(b.period));

            res.json(responseSuccess({
                report,
                summary: {
                    totalRevenue: bookings.reduce((sum:any, b:any) => sum + b.totalAmount, 0),
                    totalBookings: bookings.length,
                    totalTickets: bookings.reduce((sum:any, b:any) => sum + b.seatNumbers.length, 0),
                    averageBookingValue: bookings.length > 0 ? 
                        bookings.reduce((sum:any, b:any) => sum + b.totalAmount, 0) / bookings.length : 0
                }
            }));
        } catch (error: any) {
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    /**
     * Send notification to passengers
     */
    async sendNotification(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { scheduleId, subject, message, userIds, notificationType = 'general' } = req.body;
            const operatorId = req.user!.uid;

            if (!subject || !message) {
                res.status(400).json(responseError('BAD_REQUEST', 'Subject and message are required'));
                return;
            }

            let targetUserIds: string[] = [];

            if (scheduleId) {
                // Verify schedule belongs to operator
                const scheduleDoc = await db.collection(Collections.SCHEDULES).doc(scheduleId).get();
                if (!scheduleDoc.exists || scheduleDoc.data()?.operatorId !== operatorId) {
                    res.status(403).json(responseError('FORBIDDEN', 'Access denied'));
                    return;
                }

                if (userIds && Array.isArray(userIds) && userIds.length > 0) {
                    targetUserIds = userIds;
                } else {
                    // Get all bookings for this schedule
                    const bookingsSnapshot = await db.collection(Collections.BOOKINGS)
                        .where('scheduleId', '==', scheduleId)
                        .where('status', '==', 'confirmed')
                        .get();

                    targetUserIds = bookingsSnapshot.docs.map(doc => doc.data().userId);
                }
            } else if (userIds && Array.isArray(userIds)) {
                // Send to specific users (for general announcements)
                targetUserIds = userIds;
            } else {
                // Send to all passengers who have bookings with this operator
                const bookingsSnapshot = await db.collection(Collections.BOOKINGS)
                    .where('operatorId', '==', operatorId)
                    .where('status', '==', 'confirmed')
                    .get();

                targetUserIds = [...new Set(bookingsSnapshot.docs.map(doc => doc.data().userId))];
            }

            // Remove duplicates
            targetUserIds = [...new Set(targetUserIds)];

            if (targetUserIds.length === 0) {
                res.status(200).json(responseSuccess({ message: 'No users to notify' }));
                return;
            }

            // Process users in batches to avoid Firestore limits
            const batchSize = 10;
            const batches = [];
            for (let i = 0; i < targetUserIds.length; i += batchSize) {
                batches.push(targetUserIds.slice(i, i + batchSize));
            }

            let totalSent = 0;
            const errors = [];

            for (const batch of batches) {
                try {
                    // Get user emails for this batch
                    const usersSnapshot = await db.collection(Collections.USERS)
                        .where('uid', 'in', batch)
                        .get();

                    // Send emails and create notification records
                    const emailPromises = usersSnapshot.docs.map(async (doc) => {
                        const user = doc.data();
                        if (user.email) {
                            try {
                                // Send email
                                await emailService.sendNotification(user.email, subject, message);

                                // Create notification record
                                await db.collection(Collections.NOTIFICATIONS || 'notifications').add({
                                    userId: user.uid,
                                    title: subject,
                                    body: message,
                                    type: notificationType,
                                    isRead: false,
                                    relatedEntityId: scheduleId || null,
                                    sentAt: Timestamp.now(),
                                    sentBy: operatorId
                                });

                                return true;
                            } catch (error) {
                                console.error(`Failed to send notification to ${user.email}:`, error);
                                return false;
                            }
                        }
                        return false;
                    });

                    const results = await Promise.all(emailPromises);
                    totalSent += results.filter(Boolean).length;
                } catch (error: any) {
                    console.error('Error processing batch:', error);
                    errors.push(`Batch error: ${error.message}`);
                }
            }

            res.status(200).json(responseSuccess({ 
                sentCount: totalSent, 
                totalTargeted: targetUserIds.length,
                errors: errors.length > 0 ? errors : undefined
            }));

        } catch (error: any) {
            console.error('Error in sendNotification:', error);
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    /**
     * Send automatic booking confirmation notification
     */
    async sendBookingConfirmation(bookingId: string): Promise<void> {
        try {
            const bookingDoc = await db.collection(Collections.BOOKINGS).doc(bookingId).get();
            if (!bookingDoc.exists) {
                console.error(`Booking ${bookingId} not found`);
                return;
            }

            const booking = bookingDoc.data()!;
            const userDoc = await db.collection(Collections.USERS).doc(booking.userId).get();
            
            if (!userDoc.exists || !userDoc.data()?.email) {
                console.error(`User ${booking.userId} not found or no email`);
                return;
            }

            const user = userDoc.data()!;
            
            // Get schedule and route details
            const scheduleDoc = await db.collection(Collections.SCHEDULES).doc(booking.scheduleId).get();
            const routeDoc = await db.collection(Collections.ROUTES).doc(booking.routeId).get();
            
            const schedule = scheduleDoc.exists ? scheduleDoc.data() : null;
            const route = routeDoc.exists ? routeDoc.data() : null;

            const subject = `Booking Confirmed - Ticket ${booking.ticketNumber}`;
            const message = `
Dear ${booking.passengerDetails?.name || user.name},

Your bus ticket has been confirmed!

Ticket Details:
- Ticket Number: ${booking.ticketNumber}
- Route: ${route?.origin || 'Unknown'} to ${route?.destination || 'Unknown'}
- Date: ${schedule?.departureTime?.toDate?.()?.toLocaleDateString() || 'TBD'}
- Time: ${schedule?.departureTime?.toDate?.()?.toLocaleTimeString() || 'TBD'}
- Seats: ${booking.seatNumbers?.join(', ') || 'N/A'}
- Amount: LKR ${booking.totalAmount?.toFixed(2) || '0.00'}

Please arrive at the departure point 15 minutes before departure time.

Thank you for choosing our service!
            `;

            await emailService.sendNotification(user.email, subject, message);

            // Create notification record
            await db.collection(Collections.NOTIFICATIONS || 'notifications').add({
                userId: booking.userId,
                title: subject,
                body: 'Your bus ticket has been confirmed. Check your email for details.',
                type: 'booking',
                isRead: false,
                relatedEntityId: bookingId,
                sentAt: Timestamp.now()
            });

        } catch (error) {
            console.error('Error sending booking confirmation:', error);
        }
    }

    /**
     * Get notification templates
     */
    async getNotificationTemplates(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const templates = [
                {
                    id: 'delay',
                    name: 'Schedule Delay',
                    subject: 'Bus Schedule Delay - Route {routeName}',
                    message: 'Dear Passenger,\n\nWe regret to inform you that the bus service on route {routeName} scheduled for {departureTime} has been delayed by {delayMinutes} minutes.\n\nNew departure time: {newDepartureTime}\n\nWe apologize for any inconvenience caused.\n\nThank you for your patience.'
                },
                {
                    id: 'cancellation',
                    name: 'Schedule Cancellation',
                    subject: 'Service Cancellation - Route {routeName}',
                    message: 'Dear Passenger,\n\nWe regret to inform you that the bus service on route {routeName} scheduled for {departureTime} has been cancelled due to {reason}.\n\nFull refund will be processed within 3-5 business days.\n\nWe apologize for the inconvenience.\n\nFor assistance, contact us at {contactNumber}.'
                },
                {
                    id: 'reminder',
                    name: 'Travel Reminder',
                    subject: 'Reminder: Your Journey Tomorrow - Ticket {ticketNumber}',
                    message: 'Dear {passengerName},\n\nThis is a friendly reminder about your bus journey tomorrow.\n\nTicket: {ticketNumber}\nRoute: {routeName}\nDeparture: {departureTime}\nSeats: {seatNumbers}\n\nPlease arrive 15 minutes before departure.\n\nSafe travels!'
                },
                {
                    id: 'general',
                    name: 'General Announcement',
                    subject: 'Important Announcement',
                    message: 'Dear Valued Passengers,\n\n[Your message here]\n\nThank you for choosing our services.'
                }
            ];

            res.json(responseSuccess(templates));
        } catch (error: any) {
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    /**
     * Debug method to check booking data structure
     */
    async debugBookings(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const operatorId = req.user!.uid;
            console.log(`=== DEBUGGING BOOKINGS FOR OPERATOR: ${operatorId} ===`);
            
            // First, let's get ALL bookings to see the data structure
            const allBookingsSnap = await db.collection(Collections.BOOKINGS).limit(10).get();
            console.log(`Total bookings in collection: ${allBookingsSnap.size}`);
            
            allBookingsSnap.docs.forEach(doc => {
                const data = doc.data();
                console.log(`Booking ${doc.id}:`, {
                    operatorId: data.operatorId,
                    userId: data.userId,
                    status: data.status,
                    scheduleId: data.scheduleId
                });
            });
            
            // Now let's check if the operator exists and get their details
            const operatorDoc = await db.collection(Collections.OPERATORS).doc(operatorId).get();
            console.log(`Operator exists:`, operatorDoc.exists);
            if (operatorDoc.exists) {
                console.log(`Operator data:`, operatorDoc.data());
            }
            
            // Check user document
            const userDoc = await db.collection(Collections.USERS).doc(operatorId).get();
            console.log(`User exists:`, userDoc.exists);
            if (userDoc.exists) {
                const userData = userDoc.data();
                console.log(`User role:`, userData?.role);
            }
            
            res.json(responseSuccess({
                operatorId,
                totalBookings: allBookingsSnap.size,
                operatorExists: operatorDoc.exists,
                userExists: userDoc.exists
            }));
            
        } catch (error: any) {
            console.error('Debug error:', error);
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    /**
     * Get all operators (admin function - since operators are admins)
     */
    async getAllOperators(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const operatorsSnap = await db.collection(Collections.OPERATORS).get();
            const operators = operatorsSnap.docs.map(doc => ({
                id: doc.id,
                ...doc.data()
            }));
            
            console.log(`Retrieved ${operators.length} operators`);
            res.json(responseSuccess(operators));
        } catch (error: any) {
            console.error('Error in getAllOperators:', error);
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    /**
     * Verify an operator (admin function - since operators are admins)
     */
    async verifyOperator(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { operatorId, status } = req.body;

            if (!operatorId || !status) {
                res.status(400).json(responseError('BAD_REQUEST', 'Missing operatorId or status'));
                return;
            }

            // operatorId is userId in our 1:1 mapping
            const opRef = db.collection(Collections.OPERATORS).doc(operatorId);
            const doc = await opRef.get();
            
            if (!doc.exists) {
                res.status(404).json(responseError('NOT_FOUND', 'Operator not found'));
                return;
            }

            // Update operator verification status
            await opRef.update({
                isVerified: status === 'verified',
                status: status,
                updatedAt: Timestamp.now()
            });

            // Also update user document to reflect verification
            await db.collection(Collections.USERS).doc(operatorId).update({
                isVerified: status === 'verified',
                updatedAt: Timestamp.now()
            });

            console.log(`Operator ${operatorId} verification status updated to ${status}`);
            res.json(responseSuccess({ 
                operatorId, 
                status: status === 'verified' ? 'verified' : 'rejected',
                message: `Operator ${status === 'verified' ? 'verified' : 'rejected'} successfully` 
            }));

        } catch (error: any) {
            console.error('Error in verifyOperator:', error);
            res.status(500).json(responseError('INTERNAL_ERROR', error.message));
        }
    }

    // Helper methods for building filters
    private buildOperatorFilters(query: any): OperatorFilters {
        return {
            status: query.status,
            busType: query.busType,
            routeId: query.routeId,
            startDate: query.startDate,
            endDate: query.endDate,
            limit: query.limit ? parseInt(query.limit) : undefined,
            offset: query.offset ? parseInt(query.offset) : undefined
        };
    }

    private buildBookingFilters(query: any) {
        return {
            status: query.status,
            startDate: query.startDate,
            endDate: query.endDate,
            limit: query.limit ? parseInt(query.limit) : 20,
            offset: query.offset ? parseInt(query.offset) : 0
        };
    }
}

// Export singleton instance
export const operatorController = new OperatorController();
