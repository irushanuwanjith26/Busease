import QRCode from 'qrcode';
import PDFDocument from 'pdfkit';

/**
 * Service for generating tickets and QR codes
 */
export class TicketService {
    /**
     * Generate a unique ticket number
     */
    generateTicketNumber(): string {
        const timestamp = Date.now().toString(36).toUpperCase();
        const random = Math.random().toString(36).substring(2, 8).toUpperCase();
        return `BE-${timestamp}-${random}`;
    }

    /**
     * Generate PDF ticket
     */
    async generateTicketPDF(booking: any, bus: any, route: any): Promise<Buffer> {
        return new Promise(async (resolve, reject) => {
            try {
                const doc = new PDFDocument({ size: [300, 450], margin: 20 });
                const buffers: Buffer[] = [];

                doc.on('data', buffers.push.bind(buffers));
                doc.on('end', () => {
                    const pdfData = Buffer.concat(buffers);
                    resolve(pdfData);
                });

                // Header - plain black text on white background
                doc.fillColor('#000000').fontSize(18).font('Helvetica-Bold').text('BusEase Ticket', { align: 'center' });
                doc.fontSize(10).font('Helvetica').text('Your Journey Starts Here', { align: 'center' });
                doc.moveDown(1);

                // Title separator
                doc.moveTo(20, doc.y).lineTo(280, doc.y).stroke();
                doc.moveDown(1);

                // Route Info
                doc.fontSize(12).font('Helvetica-Bold').text(`${route.origin}  -  ${route.destination}`);
                doc.moveDown(0.5);
                const travelDate = booking.travelDate?.toDate 
                    ? booking.travelDate.toDate() 
                    : booking.travelDate?._seconds 
                        ? new Date(booking.travelDate._seconds * 1000) 
                        : new Date(booking.travelDate);
                doc.fontSize(10).font('Helvetica').text(`Date: ${travelDate.toLocaleDateString()}`);
                doc.text(`Bus No: ${bus.busNumber}`);

                doc.moveDown(1);
                doc.moveTo(20, doc.y).lineTo(280, doc.y).stroke();
                doc.moveDown(1);

                // Passenger Info
                doc.fontSize(12).font('Helvetica-Bold').text('Passenger Information');
                doc.moveDown(0.5);
                doc.fontSize(10).font('Helvetica').text(`Name: ${booking.passengerDetails.name}`);
                doc.text(`Email: ${booking.passengerDetails.email}`);
                doc.text(`Mobile: ${booking.passengerDetails.mobile}`);
                
                doc.moveDown(1);
                doc.moveTo(20, doc.y).lineTo(280, doc.y).stroke();
                doc.moveDown(1);

                // Booking Info
                doc.fontSize(12).font('Helvetica-Bold').text('Booking Information');
                doc.moveDown(0.5);
                doc.fontSize(10).font('Helvetica').text(`Ticket No: ${booking.ticketNumber}`);
                doc.text(`Seat(s): ${booking.seatNumbers.join(', ')}`);
                doc.text(`Amount: LKR ${booking.totalAmount}`);
                doc.text(`Status: ${booking.status.toUpperCase()}`);

                // Footer
                doc.moveDown(2);
                doc.fontSize(8).text('Please show this ticket to the bus conductor.', { align: 'center' });
                doc.text('This is a computer generated ticket.', { align: 'center' });

                doc.end();
            } catch (error) {
                reject(error);
            }
        });
    }

    /**
     * Generate QR code for ticket
     * @param bookingId Booking ID
     * @param ticketNumber Ticket number
     * @param passengerName Passenger name
     */
    async generateQRCode(
        bookingId: string,
        ticketNumber: string,
        passengerName: string
    ): Promise<string> {
        try {
            // QR code data payload
            const qrData = JSON.stringify({
                bookingId,
                ticketNumber,
                passengerName,
                timestamp: Date.now(),
            });

            // Generate QR code as base64 data URL
            const qrCodeDataUrl = await QRCode.toDataURL(qrData, {
                errorCorrectionLevel: 'H',
                type: 'image/png',
                width: 300,
                margin: 2,
            });

            return qrCodeDataUrl;
        } catch (error) {
            console.error('Error generating QR code:', error);
            throw new Error('Failed to generate QR code');
        }
    }

    /**
     * Verify QR code data
     */
    verifyQRCode(qrData: string): {
        valid: boolean;
        bookingId?: string;
        ticketNumber?: string;
    } {
        try {
            const data = JSON.parse(qrData);

            if (!data.bookingId || !data.ticketNumber) {
                return { valid: false };
            }

            return {
                valid: true,
                bookingId: data.bookingId,
                ticketNumber: data.ticketNumber,
            };
        } catch (error) {
            return { valid: false };
        }
    }
}

export const ticketService = new TicketService();
