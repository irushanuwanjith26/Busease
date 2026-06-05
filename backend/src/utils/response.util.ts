export interface ApiResponse<T = any> {
    success: boolean;
    data?: T;
    error?: {
        code: string;
        message: string;
    };
    timestamp: string;
}

export function responseSuccess<T>(data: T): ApiResponse<T> {
    return {
        success: true,
        data,
        timestamp: new Date().toISOString(),
    };
}

export function responseError(code: string, message: string): ApiResponse {
    return {
        success: false,
        error: {
            code,
            message,
            timestamp: new Date().toISOString(),
        } as any, // Adjusting to match common pattern if needed, or stick to interface
        timestamp: new Date().toISOString(),
    };
}
