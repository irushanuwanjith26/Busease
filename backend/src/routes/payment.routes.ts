import { Router } from 'express';
import { paymentController } from '../controllers/payment.controller';
import { verifyToken } from '../middleware/auth.middleware';
import express from 'express';

const router = Router();

/**
 * POST /api/payments/initiate
 * Initiate PayHere payment (requires authentication)
 */
router.post(
    '/initiate',
    verifyToken,
    (req, res) => paymentController.initiatePayment(req as any, res)
);

/**
 * POST /api/payments/webhook
 * PayHere notification endpoint (no auth - uses hash verification)
 */
router.post(
    '/webhook',
    express.urlencoded({ extended: true }), // PayHere sends form-urlencoded data
    (req, res) => paymentController.handleWebhook(req, res)
);

/**
 * POST /api/payments/refund
 * Process refund (requires authentication)
 */
router.post(
    '/refund',
    verifyToken,
    (req, res) => paymentController.processRefund(req as any, res)
);

/**
 * DELETE /api/payments/:paymentId/cleanup
 * Cleanup (Delete) booking and payment if cancelled (requires authentication)
 */
router.delete(
    '/:paymentId/cleanup',
    verifyToken,
    (req, res) => paymentController.cleanupPayment(req as any, res)
);

/**
 * POST /api/payments/confirm
 * Manually confirm payment after successful SDK flow (requires authentication)
 */
router.post(
    '/confirm',
    verifyToken,
    (req, res) => paymentController.confirmPayment(req as any, res)
);

/**
 * GET /api/payments/operator
 * Get all payment history for admin/operator (requires authentication)
 */
router.get(
    '/operator',
    verifyToken,
    (req, res) => paymentController.getPayments(req as any, res)
);

/**
 * POST /api/payments/operator/refund
 * Process refund by operator (requires authentication)
 */
router.post(
    '/operator/refund',
    verifyToken,
    (req, res) => paymentController.processOperatorRefund(req as any, res)
);

export default router;
