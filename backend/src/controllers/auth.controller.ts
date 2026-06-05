import { Request, Response } from 'express';
import { v4 as uuidv4 } from 'uuid';
import * as admin from 'firebase-admin';
import { emailService } from '../services/email.service';

const db = admin.firestore();

/**
 * Send verification OTP to user email
 * POST /api/auth/send-verification-email
 */
export const sendVerificationEmail = async (req: Request, res: Response) => {
    try {
        const { userId, email, name } = req.body;

        if (!userId || !email) {
            return res.status(400).json({
                success: false,
                error: {
                    code: 'MISSING_FIELDS',
                    message: 'User ID and email are required',
                },
            });
        }

        // Generate 6-digit OTP
        const otp = Math.floor(100000 + Math.random() * 900000).toString();
        const expiresAt = new Date();
        expiresAt.setMinutes(expiresAt.getMinutes() + 15); // OTP expires in 15 minutes

        // Store verification OTP in Firestore
        // We use email as the doc ID to easily find the latest OTP for a user
        await db.collection('emailVerifications').doc(email).set({
            userId,
            email,
            otp,
            expiresAt: admin.firestore.Timestamp.fromDate(expiresAt),
            verified: false,
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
        });

        // Send verification email with OTP
        await emailService.sendVerificationEmail(email, name || 'User', otp);

        res.status(200).json({
            success: true,
            message: 'Verification OTP sent successfully',
            data: {
                email,
                expiresAt: expiresAt.toISOString(),
            },
        });
    } catch (error: any) {
        console.error('Error sending verification email:', error);
        res.status(500).json({
            success: false,
            error: {
                code: 'EMAIL_SEND_FAILED',
                message: error.message || 'Failed to send verification email',
            },
        });
    }
};

/**
 * Verify email with OTP code
 * POST /api/auth/verify-otp
 */
export const verifyOTP = async (req: Request, res: Response) => {
    try {
        const { email, otp } = req.body;

        if (!email || !otp) {
            return res.status(400).json({
                success: false,
                error: {
                    code: 'MISSING_FIELDS',
                    message: 'Email and OTP code are required',
                },
            });
        }

        // Get verification document for this email
        const verificationDoc = await db.collection('emailVerifications').doc(email).get();

        if (!verificationDoc.exists) {
            return res.status(404).json({
                success: false,
                error: {
                    code: 'NOT_FOUND',
                    message: 'No verification request found for this email',
                },
            });
        }

        const verificationData = verificationDoc.data();

        // Check if OTP matches
        if (verificationData?.otp !== otp) {
            return res.status(400).json({
                success: false,
                error: {
                    code: 'INVALID_OTP',
                    message: 'The verification code you entered is incorrect',
                },
            });
        }

        // Check if already verified
        if (verificationData?.verified) {
            return res.status(400).json({
                success: false,
                error: {
                    code: 'ALREADY_VERIFIED',
                    message: 'This email has already been verified',
                },
            });
        }

        // Check if OTP is expired
        const expiresAt = verificationData?.expiresAt?.toDate();
        if (expiresAt && expiresAt < new Date()) {
            return res.status(400).json({
                success: false,
                error: {
                    code: 'OTP_EXPIRED',
                    message: 'The verification code has expired. Please request a new one.',
                },
            });
        }

        // Update user's email verification status in Firebase Auth (Non-blocking)
        try {
            await admin.auth().updateUser(verificationData!.userId, {
                emailVerified: true,
            });
            console.log(`✅ Firebase Auth emailVerified set for ${verificationData!.userId}`);
        } catch (authError: any) {
            // Log IAM/Permission errors but don't fail the request if we can still update Firestore
            console.warn('⚠️ Warning: Could not update Firebase Auth emailVerified status:', authError.message);
        }

        // Explicitly update Firestore users collection as a source of truth
        try {
            await db.collection('users').doc(verificationData!.userId).update({
                isEmailVerified: true,
                updatedAt: admin.firestore.FieldValue.serverTimestamp(),
            });
            console.log(`✅ Firestore users collection updated for ${verificationData!.userId}`);
        } catch (firestoreError: any) {
            console.error('❌ Error updating user document in Firestore:', firestoreError);
            // If this fails, we might have a problem, but usually users collection is accessible
        }

        // Mark OTP as verified
        await db.collection('emailVerifications').doc(email).update({
            verified: true,
            verifiedAt: admin.firestore.Timestamp.now(),
        });

        res.status(200).json({
            success: true,
            message: 'Email verified successfully',
        });
    } catch (error: any) {
        console.error('Error in verifyOTP:', error);
        res.status(500).json({
            success: false,
            error: {
                code: 'INTERNAL_ERROR',
                message: error.message || 'An internal error occurred during verification',
            },
        });
    }
};


/**
 * Verify email with token (keeping if needed for link-based logic)
 * GET /api/auth/verify-email/:token
 * NOTE: This is currently secondary to the new OTP-based verification.
 */
export const verifyEmail = async (req: Request, res: Response) => {
    try {
        const { token } = req.params;

        if (!token) {
            return res.status(400).send('Verification token is required');
        }

        // Find verification doc by token
        const verificationQuery = await db.collection('emailVerifications')
            .where('token', '==', token)
            .limit(1)
            .get();

        if (verificationQuery.empty) {
            return res.status(404).send('Invalid or expired verification link');
        }

        const verificationDoc = verificationQuery.docs[0];
        const verificationData = verificationDoc.data();

        if (verificationData.verified) {
            return res.status(200).send('Email already verified. You can now log in to the app.');
        }

        // Update Firebase Auth (Optional/Non-blocking)
        try {
            await admin.auth().updateUser(verificationData.userId, {
                emailVerified: true,
            });
        } catch (authError: any) {
            console.warn('⚠️ Link Verification: Could not update Firebase Auth:', authError.message);
        }

        // Update Firestore users collection
        try {
            await db.collection('users').doc(verificationData.userId).update({
                isEmailVerified: true,
                updatedAt: admin.firestore.FieldValue.serverTimestamp(),
            });
        } catch (firestoreError: any) {
            console.error('❌ Link Verification: Error updating Firestore:', firestoreError);
        }

        // Mark verification doc as verified
        await verificationDoc.ref.update({
            verified: true,
            verifiedAt: admin.firestore.Timestamp.now(),
        });

        res.status(200).send(`
            <!DOCTYPE html>
            <html>
            <head>
                <meta charset="UTF-8">
                <meta name="viewport" content="width=device-width, initial-scale=1.0">
                <title>Verification Success - BusEase</title>
                <style>
                    body { font-family: 'Inter', sans-serif; background: #f7fafc; display: flex; align-items: center; justify-content: center; min-height: 100vh; margin: 0; }
                    .card { background: white; padding: 40px; border-radius: 16px; box-shadow: 0 4px 6px rgba(0,0,0,0.1); text-align: center; max-width: 400px; }
                    .icon { color: #48bb78; font-size: 48px; margin-bottom: 20px; }
                    h1 { color: #2d3748; font-size: 24px; margin-bottom: 16px; }
                    p { color: #4a5568; line-height: 1.6; }
                </style>
            </head>
            <body>
                <div class="card">
                    <div class="icon">✓</div>
                    <h1>Email Verified!</h1>
                    <p>Your email has been successfully verified. You can now return to the BusEase app and log in to your account.</p>
                </div>
            </body>
            </html>
        `);
    } catch (error: any) {
        console.error('Error in verifyEmail:', error);
        res.status(500).send('An error occurred during verification. Please try again later.');
    }
};
