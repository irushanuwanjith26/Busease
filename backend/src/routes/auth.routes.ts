import { Router } from 'express';
import { sendVerificationEmail, verifyEmail, verifyOTP } from '../controllers/auth.controller';

const router = Router();

// Route to send verification email (OTP)
router.post('/send-verification-email', sendVerificationEmail);

// Route to verify email with code
router.post('/verify-otp', verifyOTP);

// Route to verify email via link (optional/legacy)
router.get('/verify-email/:token', verifyEmail);

export default router;
