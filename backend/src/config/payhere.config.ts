import * as dotenv from 'dotenv';

dotenv.config();

export const PayHereConfig = {
    MERCHANT_ID: process.env.PAYHERE_MERCHANT_ID || '',
    MERCHANT_SECRET: process.env.PAYHERE_MERCHANT_SECRET || '',
    NOTIFY_URL: process.env.PAYHERE_NOTIFY_URL || '',
    CURRENCY: 'LKR',
    MODE: process.env.PAYHERE_MODE || 'sandbox', // sandbox or production
};
