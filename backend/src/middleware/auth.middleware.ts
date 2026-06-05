import { Request, Response, NextFunction } from 'express';
import { auth, db, Collections } from '../config/firebase.config';
import { responseError } from '../utils/response.util';

// Extend Express Request to include user data
export interface AuthenticatedRequest extends Request {
    user?: {
        uid: string;
        email?: string;
        role?: string;
        [key: string]: any;
    };
}

/**
 * Middleware to verify Firebase Auth token
 * Extracts token from Authorization header and verifies it
 */
export const verifyToken = async (
    req: AuthenticatedRequest,
    res: Response,
    next: NextFunction
): Promise<void> => {
    try {
        // Get token from Authorization header
        const authHeader = req.headers.authorization;

        if (!authHeader || !authHeader.startsWith('Bearer ')) {
            res.status(401).json(
                responseError('UNAUTHORIZED', 'No token provided or invalid format')
            );
            return;
        }

        const token = authHeader.split('Bearer ')[1];

        // Verify the token with Firebase Auth
        const decodedToken = await auth.verifyIdToken(token);

        let role = (decodedToken.role as string);

        // If role is missing in token, check Firestore (lazy sync)
        if (!role) {
            try {
                const userDoc = await db.collection(Collections.USERS).doc(decodedToken.uid).get();
                if (userDoc.exists) {
                    const userData = userDoc.data();
                    role = userData?.role || 'passenger';

                    // Try to update custom claims so future tokens have it
                    // This is optional and won't block if IAM permissions are missing
                    try {
                        await auth.setCustomUserClaims(decodedToken.uid, { role });
                        console.log(`Updated custom claims for user ${decodedToken.uid} to role: ${role}`);
                    } catch (claimsError: any) {
                        // Log clearly but don't fail - this usually happens due to missing IAM permissions
                        // like 'Service Usage Consumer' or 'Firebase Admin'.
                        if (claimsError.message?.includes('PERMISSION_DENIED') || claimsError.message?.includes('403')) {
                            console.warn(`[Optional Service] Custom claims sync failed: Missing IAM permissions for project ${process.env.FIREBASE_PROJECT_ID}. This is normal if using a restricted service account.`);
                        } else {
                            console.warn(`Could not update custom claims: ${claimsError.message}`);
                        }
                    }
                } else {
                    role = 'passenger';
                }
            } catch (dbError) {
                console.error('Error fetching user role from Firestore:', dbError);
                role = 'passenger';
            }
        }

        // Attach user data to request object
        req.user = {
            ...decodedToken,
            role: role || 'passenger',
        };

        // Check email verification (required for all authenticated endpoints)
        // Note: email_verified is a standard Firebase Auth claim
        if (!decodedToken.email_verified) {
            res.status(403).json(
                responseError(
                    'EMAIL_NOT_VERIFIED',
                    'Please verify your email address before accessing this resource'
                )
            );
            return;
        }

        next();
    } catch (error: any) {
        console.error('Token verification error:', error);

        if (error.code === 'auth/id-token-expired') {
            res.status(401).json(
                responseError('TOKEN_EXPIRED', 'Authentication token has expired')
            );
            return;
        }

        res.status(401).json(
            responseError('INVALID_TOKEN', 'Invalid authentication token')
        );
    }
};

/**
 * Middleware to check if user has required role
 * Must be used after verifyToken middleware
 */
export const requireRole = (allowedRoles: string[]) => {
    return (req: AuthenticatedRequest, res: Response, next: NextFunction): void => {
        if (!req.user) {
            res.status(401).json(
                responseError('UNAUTHORIZED', 'Authentication required')
            );
            return;
        }

        const userRole = req.user.role || 'passenger';

        if (!allowedRoles.includes(userRole)) {
            res.status(403).json(
                responseError(
                    'FORBIDDEN',
                    `Access denied. Required role: ${allowedRoles.join(' or ')}`
                )
            );
            return;
        }

        next();
    };
};

/**
 * Optional authentication - doesn't fail if no token provided
 * Useful for endpoints that work differently for authenticated users
 */
export const optionalAuth = async (
    req: AuthenticatedRequest,
    res: Response,
    next: NextFunction
): Promise<void> => {
    try {
        const authHeader = req.headers.authorization;

        if (authHeader && authHeader.startsWith('Bearer ')) {
            const token = authHeader.split('Bearer ')[1];
            const decodedToken = await auth.verifyIdToken(token);

            req.user = {
                ...decodedToken,
                role: (decodedToken.role as string) || 'passenger',
            };
        }

        next();
    } catch (error) {
        // Continue without user data if token is invalid
        next();
    }
};
