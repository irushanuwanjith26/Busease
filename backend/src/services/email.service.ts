import nodemailer from 'nodemailer';
import * as dotenv from 'dotenv';

dotenv.config();

// Create SMTP transporter
const transporter = nodemailer.createTransport({
    host: process.env.SMTP_HOST || 'smtp.gmail.com',
    port: parseInt(process.env.SMTP_PORT || '587'),
    secure: process.env.SMTP_PORT === '465', // true for 465, false for other ports
    auth: {
        user: process.env.SMTP_USER,
        pass: process.env.SMTP_PASS,
    },
});

// Verify connection configuration
transporter.verify((error, success) => {
    if (error) {
        console.error('SMTP Connection Error:', error);
    } else {
        console.log('✅ SMTP Server is ready to take our messages');
    }
});

export class EmailService {
    /**
     * Send email verification email with beautiful template
     */
    async sendVerificationEmail(
        to: string,
        name: string,
        code: string
    ): Promise<void> {
        try {
            await transporter.sendMail({
                from: process.env.SMTP_FROM || '"BusEase" <noreply@busease.com>',
                to,
                subject: 'Verify Your Email - BusEase',
               html: `
<!DOCTYPE html>
<html>
<head>
<meta charset="UTF-8">
<title>Email Verification</title>
</head>

<body style="margin:0;background:#f4f6fb;font-family:Arial,Helvetica,sans-serif;">
<table width="100%" cellpadding="0" cellspacing="0" style="padding:30px 0;">
<tr>
<td align="center">

<table width="600" cellpadding="0" cellspacing="0" style="background:#ffffff;border-radius:10px;overflow:hidden;box-shadow:0 4px 10px rgba(0,0,0,0.08);">

<tr>
<td style="padding:30px;text-align:center;">
<h1 style="display:inline-block; margin:0;font-size:26px; vertical-align: middle;">BusEase</h1>
<p style="margin:5px 0 0;font-size:14px;opacity:0.9;">Your Journey Starts Here</p>
</td>
</tr>

<tr>
<td style="padding:35px;text-align:center;">

<h2 style="margin:0;color:#111827;">Verify Your Email</h2>

<p style="color:#4b5563;margin-top:10px;font-size:15px;">
Hello <strong>${name}</strong>, thank you for creating a BusEase account.
</p>

<p style="color:#4b5563;font-size:15px;">
Use the verification code below to activate your account.
</p>

<div style="margin:30px 0;padding:18px;background:#f1f5ff;border-radius:8px;font-size:34px;letter-spacing:6px;font-weight:bold;color:#4f46e5;">
${code}
</div>

<p style="font-size:14px;color:#6b7280;">
This code will expire in <strong>15 minutes</strong>.
</p>

<p style="font-size:13px;color:#9ca3af;margin-top:25px;">
If you didn’t request this email, you can safely ignore it.
</p>

</td>
</tr>

<tr>
<td style="background:#f9fafb;text-align:center;padding:20px;font-size:12px;color:#9ca3af;">
© 2026 BusEase • Secure Bus Ticket Booking
</td>
</tr>

</table>

</td>
</tr>
</table>
</body>
</html>
`,
            });
            console.log(`✅ Verification OTP sent to ${to}`);
        } catch (error) {
            console.error('❌ Error sending verification email:', error);
            throw error;
        }
    }

    /**
     * Send a general notification email
     */
    async sendNotification(
        to: string,
        subject: string,
        message: string
    ): Promise<void> {
        try {
            await transporter.sendMail({
                from: process.env.SMTP_FROM || '"BusEase" <noreply@busease.com>',
                to,
                subject,
                html: `
<!DOCTYPE html>
<html>
<body style="margin:0;background:#f4f6fb;font-family:Arial,Helvetica,sans-serif;">

<table width="100%" cellpadding="0" cellspacing="0" style="padding:30px 0;">
<tr>
<td align="center">

<table width="600" cellpadding="0" cellspacing="0" style="background:white;border-radius:10px;overflow:hidden;box-shadow:0 3px 8px rgba(0,0,0,0.08);">

<tr>
<td style="text-align:center;padding:25px;">
<h2 style="margin:0;">BusEase Notification</h2>
</td>
</tr>

<tr>
<td style="padding:30px;font-size:15px;color:#374151;line-height:1.6;">
${message}
</td>
</tr>

<tr>
<td style="background:#f9fafb;padding:18px;text-align:center;font-size:12px;color:#9ca3af;">
This is an automated message from BusEase.
</td>
</tr>

</table>

</td>
</tr>
</table>

</body>
</html>
`,
            });
            console.log(`✅ Notification email sent to ${to}`);
        } catch (error) {
            console.error('❌ Error sending notification email:', error);
        }
    }

    /**
     * Send booking confirmation email
     */
    async sendBookingConfirmation(
        to: string,
        bookingDetails: {
            bookingId: string;
            passengerName: string;
            ticketNumber: string;
            amount: number;
            departureTime: string;
            from: string;
            to: string;
            busNumber: string;
        },
        pdfBuffer?: Buffer
    ): Promise<void> {
        try {
            const mailOptions: any = {
                from: process.env.SMTP_FROM || '"BusEase" <noreply@busease.com>',
                to,
                subject: `Booking Confirmation - ${bookingDetails.ticketNumber}`,
                html: `
<!DOCTYPE html>
<html>
<body style="margin:0;background:#f4f6fb;font-family:Arial,Helvetica,sans-serif;">

<table width="100%" cellpadding="0" cellspacing="0" style="padding:30px 0;">
<tr>
<td align="center">

<table width="620" cellpadding="0" cellspacing="0" style="background:white;border-radius:10px;overflow:hidden;box-shadow:0 4px 10px rgba(0,0,0,0.08);">

<tr>
<td style="background:#16a34a;color:white;padding:28px;text-align:center;">
<h1 style="margin:0;">Booking Confirmed 🎉</h1>
<p style="margin:6px 0 0;font-size:14px;">Your ticket has been successfully reserved</p>
</td>
</tr>

<tr>
<td style="padding:30px;">

<p style="font-size:15px;color:#374151;">
Dear <strong>${bookingDetails.passengerName}</strong>,
</p>

<p style="font-size:15px;color:#374151;">
Your BusEase booking has been confirmed. Please find your journey details below.
</p>

<table width="100%" style="border-collapse:collapse;margin-top:20px;font-size:14px;">
<tr>
<td style="padding:10px;border-bottom:1px solid #eee;"><strong>Booking ID</strong></td>
<td style="padding:10px;border-bottom:1px solid #eee;">${bookingDetails.bookingId}</td>
</tr>

<tr>
<td style="padding:10px;border-bottom:1px solid #eee;"><strong>Ticket Number</strong></td>
<td style="padding:10px;border-bottom:1px solid #eee;">${bookingDetails.ticketNumber}</td>
</tr>

<tr>
<td style="padding:10px;border-bottom:1px solid #eee;"><strong>Route</strong></td>
<td style="padding:10px;border-bottom:1px solid #eee;">${bookingDetails.from} → ${bookingDetails.to}</td>
</tr>

<tr>
<td style="padding:10px;border-bottom:1px solid #eee;"><strong>Bus Number</strong></td>
<td style="padding:10px;border-bottom:1px solid #eee;">${bookingDetails.busNumber}</td>
</tr>

<tr>
<td style="padding:10px;border-bottom:1px solid #eee;"><strong>Departure Time</strong></td>
<td style="padding:10px;border-bottom:1px solid #eee;">${bookingDetails.departureTime}</td>
</tr>

<tr>
<td style="padding:10px;"><strong>Amount Paid</strong></td>
<td style="padding:10px;">LKR ${bookingDetails.amount.toFixed(2)}</td>
</tr>
</table>

<div style="margin-top:25px;padding:18px;background:#f0fdf4;border-radius:8px;color:#166534;font-size:14px;">
Please present your <strong>ticket number</strong> when boarding the bus.
</div>

</td>
</tr>

<tr>
<td style="background:#f9fafb;text-align:center;padding:20px;font-size:12px;color:#9ca3af;">
Thank you for choosing BusEase.
</td>
</tr>

</table>

</td>
</tr>
</table>

</body>
</html>
`,
            };

            if (pdfBuffer) {
                mailOptions.attachments = [
                    {
                        filename: `ticket_${bookingDetails.ticketNumber}.pdf`,
                        content: pdfBuffer,
                        contentType: 'application/pdf',
                    },
                ];
            }

            await transporter.sendMail(mailOptions);
            console.log(`✅ Booking confirmation email sent to ${to}`);
        } catch (error) {
            console.error('❌ Error sending booking confirmation email:', error);
        }
    }
}

export const emailService = new EmailService();
