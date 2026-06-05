import { Response } from 'express';
import { AuthenticatedRequest } from '../middleware/auth.middleware';

/**
 * Performance monitoring utilities for tracking execution times and database operations
 */
export class PerformanceMonitor {
    private static instance: PerformanceMonitor;
    private timers: Map<string, number> = new Map();

    static getInstance(): PerformanceMonitor {
        if (!PerformanceMonitor.instance) {
            PerformanceMonitor.instance = new PerformanceMonitor();
        }
        return PerformanceMonitor.instance;
    }

    /**
     * Start timing an operation
     */
    startTimer(operationId: string): void {
        this.timers.set(operationId, Date.now());
    }

    /**
     * End timing and return duration in milliseconds
     */
    endTimer(operationId: string): number {
        const startTime = this.timers.get(operationId);
        if (!startTime) {
            console.warn(`Timer ${operationId} not found`);
            return 0;
        }
        
        const duration = Date.now() - startTime;
        this.timers.delete(operationId);
        return duration;
    }

    /**
     * Log performance metrics for an operation
     */
    logPerformance(operation: string, duration: number, additionalInfo: any = {}): void {
        const logLevel = duration > 1000 ? 'warn' : 'log';
        console[logLevel](`[PERFORMANCE] ${operation}: ${duration}ms`, additionalInfo);
        
        // If duration is over 5 seconds, log as error for immediate attention
        if (duration > 5000) {
            console.error(`[PERFORMANCE CRITICAL] ${operation} took ${duration}ms - investigate immediately!`);
        }
    }

    /**
     * Measure and log database query performance
     */
    async measureDbOperation<T>(
        operation: string,
        queryPromise: Promise<T>,
        context: any = {}
    ): Promise<T> {
        const timerId = `db_${Date.now()}_${Math.random()}`;
        this.startTimer(timerId);
        
        try {
            const result = await queryPromise;
            const duration = this.endTimer(timerId);
            
            this.logPerformance(`DB_${operation}`, duration, {
                ...context,
                resultSize: Array.isArray(result) ? result.length : result ? 1 : 0
            });
            
            return result;
        } catch (error) {
            const duration = this.endTimer(timerId);
            console.error(`[DB_ERROR] ${operation} failed after ${duration}ms:`, error);
            throw error;
        }
    }

    /**
     * Middleware to track overall request performance
     */
    static requestPerformanceMiddleware() {
        return (req: AuthenticatedRequest, res: Response, next: any) => {
            const startTime = Date.now();
            const originalSend = res.send;
            
            res.send = function(data) {
                const duration = Date.now() - startTime;
                const method = req.method;
                const path = req.path;
                const status = res.statusCode;
                
                // Log performance for all requests
                const logLevel = duration > 2000 ? 'warn' : 'log';
                console[logLevel](`[REQUEST_PERFORMANCE] ${method} ${path} ${status} ${duration}ms`);
                
                // Track slow requests
                if (duration > 3000) {
                    console.warn(`[SLOW_REQUEST] ${method} ${path} took ${duration}ms - User: ${req.user?.uid || 'anonymous'}`);
                }
                
                return originalSend.call(this, data);
            };
            
            next();
        };
    }
}

/**
 * Decorator for method performance monitoring
 */
export function measurePerformance(operationName?: string) {
    return function (target: any, propertyKey: string, descriptor: PropertyDescriptor) {
        const originalMethod = descriptor.value;
        const monitor = PerformanceMonitor.getInstance();
        
        descriptor.value = async function (...args: any[]) {
            const operation = operationName || `${target.constructor.name}.${propertyKey}`;
            const timerId = `method_${Date.now()}_${Math.random()}`;
            
            monitor.startTimer(timerId);
            
            try {
                const result = await originalMethod.apply(this, args);
                const duration = monitor.endTimer(timerId);
                monitor.logPerformance(operation, duration);
                return result;
            } catch (error) {
                const duration = monitor.endTimer(timerId);
                console.error(`[METHOD_ERROR] ${operation} failed after ${duration}ms:`, error);
                throw error;
            }
        };
        
        return descriptor;
    };
}

/**
 * Helper function to batch database operations for better performance
 */
export class DatabaseOptimizer {
    /**
     * Batch multiple document fetches into parallel requests
     */
    static async batchGetDocuments(
        collection: any,
        documentIds: string[],
        options: { chunkSize?: number } = {}
    ): Promise<Map<string, any>> {
        const { chunkSize = 10 } = options;
        const results = new Map<string, any>();
        
        if (documentIds.length === 0) {
            return results;
        }
        
        // Process in chunks to avoid overwhelming the database
        const chunks = [];
        for (let i = 0; i < documentIds.length; i += chunkSize) {
            chunks.push(documentIds.slice(i, i + chunkSize));
        }
        
        const monitor = PerformanceMonitor.getInstance();
        
        // Execute all chunks in parallel
        const chunkPromises = chunks.map(async (chunk, index) => {
            const chunkResults = await Promise.all(
                chunk.map(async (docId) => {
                    try {
                        const doc: any = await monitor.measureDbOperation(
                            `batch_get_${index}`,
                            collection.doc(docId).get(),
                            { documentId: docId }
                        );
                        return { docId, doc: doc.exists ? doc.data() : null };
                    } catch (error) {
                        console.error(`Failed to fetch document ${docId}:`, error);
                        return { docId, doc: null };
                    }
                })
            );
            
            // Add chunk results to main results map
            chunkResults.forEach(({ docId, doc }) => {
                if (doc) {
                    results.set(docId, doc);
                }
            });
        });
        
        await Promise.all(chunkPromises);
        return results;
    }

    /**
     * Helper to execute queries in parallel with proper error handling
     */
    static async parallelQueries<T>(
        queries: Array<{ name: string; query: Promise<T> }>
    ): Promise<Map<string, T>> {
        const monitor = PerformanceMonitor.getInstance();
        const results = new Map<string, T>();
        
        const queryPromises = queries.map(async ({ name, query }) => {
            try {
                const result = await monitor.measureDbOperation(name, query);
                results.set(name, result);
            } catch (error) {
                console.error(`Query ${name} failed:`, error);
                // Don't set result for failed queries, caller can check with .has()
            }
        });
        
        await Promise.all(queryPromises);
        return results;
    }
}