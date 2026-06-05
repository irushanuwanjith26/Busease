import { Request, Response } from 'express';
import { AuthenticatedRequest } from '../middleware/auth.middleware';
import { db, Collections } from '../config/firebase.config';
import { Timestamp } from 'firebase-admin/firestore';
import { responseSuccess, responseError } from '../utils/response.util';
import { seatLockService } from '../services/seat-lock.service';

export class ScheduleController {
    /**
     * Search schedules
     */
    async searchSchedules(req: Request, res: Response): Promise<void> {
        try {
            const { origin, destination, date, busType, minPrice, maxPrice } = req.query;

            if (!origin || !destination || !date) {
                res.status(400).json(
                    responseError('VALIDATION_ERROR', 'Origin, destination, and date are required')
                );
                return;
            }

            // Parse date - use UTC to avoid timezone shift from date string like "2026-02-12"
            const [year, month, day] = (date as string).split('-').map(Number);
            const startOfDay = new Date(Date.UTC(year, month - 1, day, 0, 0, 0, 0));
            const endOfDay = new Date(Date.UTC(year, month - 1, day, 23, 59, 59, 999));

            // Get routes matching origin and destination.
            // NOTE: We don't filter by isActive here because routes created via the operator
            // dashboard may not have that field set. We use a simpler query to avoid
            // composite index requirements and filter in memory.
            const routesSnapshot = await db.collection(Collections.ROUTES)
                .where('origin', '==', origin)
                .where('destination', '==', destination)
                .get();

            const routeIds = routesSnapshot.docs.map((doc) => doc.id);
            console.log(`Found ${routeIds.length} routes for ${origin} -> ${destination}`);

            if (routeIds.length === 0) {
                res.status(200).json(responseSuccess([]));
                return;
            }

            // Get schedules for these routes. Avoid composite index issues by only filtering
            // on routeId and fetching all, then filtering date range in memory.
            // Schedules can have status 'active' (operator dashboard) or 'scheduled' (schedule controller).
            const schedulesSnapshot = await db.collection(Collections.SCHEDULES)
                .where('routeId', 'in', routeIds)
                .get();

            // Filter by date range in memory
            const startTs = Timestamp.fromDate(startOfDay);
            const endTs = Timestamp.fromDate(endOfDay);
            const filteredScheduleDocs = schedulesSnapshot.docs.filter(doc => {
                const data = doc.data();
                const depTime: Timestamp = data.departureTime;
                const validStatus = data.status === 'active' || data.status === 'scheduled';
                return validStatus
                    && depTime.toMillis() >= startTs.toMillis()
                    && depTime.toMillis() <= endTs.toMillis();
            });

            console.log(`Found ${filteredScheduleDocs.length} schedules after date/status filter`);

            const schedules = [];

            for (const scheduleDoc of filteredScheduleDocs) {
                const schedule = scheduleDoc.data() as any;

                // Get bus details
                const busDoc = await db.collection(Collections.BUSES).doc(schedule.busId).get();
                const bus = busDoc.data() as any;

                // Apply filters
                if (busType && bus?.busType !== busType) continue;
                if (minPrice && schedule.pricePerSeat < Number(minPrice)) continue;
                if (maxPrice && schedule.pricePerSeat > Number(maxPrice)) continue;

                // Get route details
                const routeDoc = await db.collection(Collections.ROUTES).doc(schedule.routeId).get();
                const route = routeDoc.data() as any;

                // Get operator details
                const operatorDoc = await db.collection(Collections.OPERATORS).doc(schedule.operatorId).get();
                const operator = operatorDoc.data() as any;

                schedules.push({
                    scheduleId: scheduleDoc.id,
                    route: {
                        routeId: routeDoc.id,
                        routeName: route?.routeName,
                        origin: route?.origin,
                        destination: route?.destination,
                        distance: route?.distance,
                    },
                    bus: {
                        busId: busDoc.id,
                        busNumber: bus?.busNumber,
                        busType: bus?.busType,
                        totalSeats: bus?.totalSeats,
                        amenities: bus?.amenities || [],
                    },
                    operator: {
                        operatorId: operatorDoc.id,
                        companyName: operator?.companyName,
                    },
                    departureTime: schedule.departureTime,
                    arrivalTime: schedule.arrivalTime,
                    pricePerSeat: schedule.pricePerSeat,
                    availableSeats: schedule.availableSeats,
                    status: schedule.status,
                });
            }

            res.status(200).json(responseSuccess(schedules));
        } catch (error: any) {
            console.error('Search schedules error:', error);
            res.status(500).json(
                responseError('INTERNAL_ERROR', error.message || 'Failed to search schedules')
            );
        }
    }

    /**
     * Get schedule details with seat layout
     */
    async getScheduleDetails(req: Request, res: Response): Promise<void> {
        try {
            const { scheduleId } = req.params;

            const scheduleDoc = await db.collection(Collections.SCHEDULES).doc(scheduleId).get();
            if (!scheduleDoc.exists) {
                res.status(404).json(responseError('NOT_FOUND', 'Schedule not found'));
                return;
            }

            const schedule = scheduleDoc.data()!;

            // Get bus details for seat layout
            const busDoc = await db.collection(Collections.BUSES).doc(schedule.busId).get();
            if (!busDoc.exists) {
                res.status(404).json(responseError('NOT_FOUND', 'Bus not found'));
                return;
            }
            
            const bus = busDoc.data()!;

            // Get route details
            const routeDoc = await db.collection(Collections.ROUTES).doc(schedule.routeId).get();
            const route = routeDoc.data()!;

            // Get operator details
            const operatorDoc = await db.collection(Collections.OPERATORS).doc(schedule.operatorId).get();
            const operator = operatorDoc.data()!;

            // Get dynamic seat status from seats collection (schedule-specific first, then bus-level)
            let seatsSnapshot = await db
                .collection(Collections.SEATS)
                .where('scheduleId', '==', scheduleId)
                .get();

            // If no schedule-specific seats, get bus-level seats
            if (seatsSnapshot.empty) {
                seatsSnapshot = await db
                    .collection(Collections.SEATS)
                    .where('busId', '==', schedule.busId)
                    .get();
                
                // Filter for bus-level seats (those without scheduleId)
                const busLevelSeats = seatsSnapshot.docs.filter(doc => !doc.data().scheduleId);
                seatsSnapshot = { docs: busLevelSeats, empty: busLevelSeats.length === 0 } as any;
            }

            const seatStatusMap = new Map();
            seatsSnapshot.docs.forEach(doc => {
                const data = doc.data();
                seatStatusMap.set(data.seatNumber, {
                    status: data.status,
                    lockedBy: data.lockedBy,
                    lockExpiry: data.lockExpiry
                });
            });

            // If still no seats found, initialize them from bus layout
            if (seatsSnapshot.empty && bus.seatLayout?.seats?.length > 0) {
                console.log(`Initializing seats for schedule ${scheduleId}`);
                await seatLockService.initializeSeats(scheduleId, schedule.busId, bus.seatLayout);
                
                // Re-fetch the newly created seats
                const newSeatsSnapshot = await db
                    .collection(Collections.SEATS)
                    .where('scheduleId', '==', scheduleId)
                    .get();
                    
                newSeatsSnapshot.docs.forEach(doc => {
                    const data = doc.data();
                    seatStatusMap.set(data.seatNumber, {
                        status: data.status,
                        lockedBy: data.lockedBy,
                        lockExpiry: data.lockExpiry
                    });
                });
            }

            // Generate a fallback layout if none exists
            let busSeatLayout = bus.seatLayout;
            
            // Handle mismatched Next.js 'totalRows' vs Flutter 'rows' naming
            if (busSeatLayout) {
                if (busSeatLayout.totalRows !== undefined && busSeatLayout.rows === undefined) {
                    busSeatLayout.rows = busSeatLayout.totalRows;
                }
                if (busSeatLayout.totalColumns !== undefined && busSeatLayout.columns === undefined) {
                    busSeatLayout.columns = busSeatLayout.totalColumns;
                }
            }

            if (!busSeatLayout || !busSeatLayout.seats || busSeatLayout.seats.length === 0) {
                const totalSeats = bus.totalSeats || 40;
                const rows = Math.ceil(totalSeats / 4);
                const columns = 4;
                const fallbackSeats = [];
                const colLabels = ['A', 'B', 'C', 'D'];
                
                let seatsGenerated = 0;
                for (let r = 1; r <= rows; r++) {
                    for (let c = 0; c < columns; c++) {
                        if (seatsGenerated >= totalSeats) break;
                        fallbackSeats.push({
                            seatNumber: `${r}${colLabels[c]}`,
                            position: { row: r, col: c + 1 },
                            isAvailable: true
                        });
                        seatsGenerated++;
                    }
                }
                busSeatLayout = { rows, columns, seats: fallbackSeats };
            }

            // Combine bus seat layout with dynamic status
            const seats = (busSeatLayout.seats || []).map((seat: any) => {
                const seatStatus = seatStatusMap.get(seat.seatNumber) || {
                    status: 'available'
                };
                
                return {
                    seatNumber: seat.seatNumber,
                    status: seatStatus.status,
                    position: seat.position,
                    type: seat.type,
                    column: seat.column,
                    row: seat.row,
                    isAvailable: seat.isAvailable && seatStatus.status === 'available',
                    lockedBy: seatStatus.lockedBy,
                    lockExpiry: seatStatus.lockExpiry
                };
            });

            const responseData = {
                schedule: {
                    ...schedule,
                    scheduleId: scheduleDoc.id,
                },
                bus: {
                    ...bus,
                    busId: busDoc.id,
                    seatLayout: {
                        ...busSeatLayout,
                        seats: seats
                    }
                },
                route: {
                    ...route,
                    routeId: routeDoc.id,
                },
                operator: {
                    ...operator,
                    operatorId: operatorDoc.id,
                },
                seats,
            };

            res.status(200).json(responseSuccess(responseData));
        } catch (error: any) {
            console.error('Get schedule details error:', error);
            res.status(500).json(
                responseError('INTERNAL_ERROR', error.message || 'Failed to get schedule details')
            );
        }
    }

    /**
     * Create a new schedule (operator only)
     */
    async createSchedule(req: AuthenticatedRequest, res: Response): Promise<void> {
        try {
            const { busId, routeId, departureTime, arrivalTime, pricePerSeat } = req.body;
            const userId = req.user!.uid;

            // Validation
            if (!busId || !routeId || !departureTime || !arrivalTime || !pricePerSeat) {
                res.status(400).json(responseError('VALIDATION_ERROR', 'Missing required fields: busId, routeId, departureTime, arrivalTime, pricePerSeat'));
                return;
            }

            // Validate price per seat is positive
            if (typeof pricePerSeat !== 'number' || pricePerSeat <= 0) {
                res.status(400).json(responseError('VALIDATION_ERROR', 'Price per seat must be greater than 0'));
                return;
            }

            // Validate and parse times
            const depTime = new Date(departureTime);
            const arrTime = new Date(arrivalTime);

            if (isNaN(depTime.getTime()) || isNaN(arrTime.getTime())) {
                res.status(400).json(responseError('VALIDATION_ERROR', 'Invalid date format for departure or arrival time'));
                return;
            }

            // Validate departure time is before arrival time
            if (depTime >= arrTime) {
                res.status(400).json(responseError('VALIDATION_ERROR', 'Departure time must be before arrival time'));
                return;
            }

            // Validate departure time is in the future
            const now = new Date();
            if (depTime <= now) {
                res.status(400).json(responseError('VALIDATION_ERROR', 'Departure time must be in the future'));
                return;
            }

            // Get bus and verify ownership
            const busDoc = await db.collection(Collections.BUSES).doc(busId).get();
            if (!busDoc.exists) {
                res.status(404).json(responseError('NOT_FOUND', 'Bus not found'));
                return;
            }

            const bus = busDoc.data()!;
            const operatorDoc = await db.collection(Collections.OPERATORS).doc(bus.operatorId).get();
            const operator = operatorDoc.data()!;

            if (operator.userId !== userId) {
                res.status(403).json(responseError('FORBIDDEN', 'Access denied'));
                return;
            }

            // Create schedule
            const scheduleRef = db.collection(Collections.SCHEDULES).doc();
            const scheduleData = {
                scheduleId: scheduleRef.id,
                busId,
                routeId,
                operatorId: bus.operatorId,
                departureTime: Timestamp.fromDate(depTime),
                arrivalTime: Timestamp.fromDate(arrTime),
                pricePerSeat,
                availableSeats: bus.totalSeats,
                status: 'scheduled',
                createdAt: Timestamp.now(),
                updatedAt: Timestamp.now(),
            };

            await scheduleRef.set(scheduleData);

            // Initialize seats
            await seatLockService.initializeSeats(scheduleRef.id, busId, bus.seatLayout);

            res.status(201).json(responseSuccess(scheduleData));
        } catch (error: any) {
            console.error('Create schedule error:', error);
            res.status(500).json(
                responseError('INTERNAL_ERROR', error.message || 'Failed to create schedule')
            );
        }
    }
}

export const scheduleController = new ScheduleController();
