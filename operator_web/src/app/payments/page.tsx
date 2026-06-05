'use client';
import { useEffect, useState } from 'react';
import apiClient from '@/lib/api';
import { CreditCard, ArrowUpRight, ArrowDownLeft } from 'lucide-react';

interface Payment {
  paymentId: string;
  bookingId: string;
  amount: number;
  currency: string;
  status: string;
  method: string;
  createdAt: any;
}

export default function PaymentsPage() {
  const [payments, setPayments] = useState<Payment[]>([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    fetchPayments();
  }, []);

  const fetchPayments = async () => {
    try {
      setLoading(true);
      const res = await apiClient.get('/payments/operator');
      if (res.data.success) {
        setPayments(res.data.data?.payments || []);
      }
    } catch (error) {
      console.error('Failed to fetch payments', error);
    } finally {
      setLoading(false);
    }
  };

  return (
    <div>
      <div className="flex justify-between items-center mb-6">
        <h1 className="text-3xl font-bold">Financials & Payments</h1>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-3 gap-6 mb-8">
        <div className="bg-white rounded-lg shadow p-6 border-l-4 border-green-500">
          <h3 className="text-gray-500 text-sm font-medium flex items-center gap-2"><ArrowUpRight className="w-4 h-4 text-green-500" /> Total Successful</h3>
          <p className="text-2xl font-bold mt-2">Rs. {payments.filter(p => p.status?.toLowerCase() === 'succeeded').reduce((acc, curr) => acc + curr.amount, 0).toLocaleString()}</p>
        </div>
        <div className="bg-white rounded-lg shadow p-6 border-l-4 border-yellow-500">
          <h3 className="text-gray-500 text-sm font-medium flex items-center gap-2"><ArrowDownLeft className="w-4 h-4 text-yellow-500" /> Pending/Processing</h3>
          <p className="text-2xl font-bold mt-2">Rs. {payments.filter(p => p.status?.toLowerCase() === 'pending' || p.status?.toLowerCase() === 'processing').reduce((acc, curr) => acc + curr.amount, 0).toLocaleString()}</p>
        </div>
        <div className="bg-white rounded-lg shadow p-6 border-l-4 border-red-500">
          <h3 className="text-gray-500 text-sm font-medium flex items-center gap-2"><ArrowDownLeft className="w-4 h-4 text-red-500" /> Total Refunded</h3>
          <p className="text-2xl font-bold mt-2">Rs. {payments.filter(p => p.status?.toLowerCase() === 'refunded').reduce((acc, curr) => acc + curr.amount, 0).toLocaleString()}</p>
        </div>
      </div>

      <div className="bg-white rounded-lg shadow overflow-hidden">
        {loading ? (
          <div className="p-8 text-center text-gray-500">Loading financials...</div>
        ) : payments.length === 0 ? (
          <div className="p-8 text-center text-gray-500">No payment records found.</div>
        ) : (
          <table className="w-full text-left">
            <thead className="bg-gray-50 border-b">
              <tr>
                <th className="p-4 font-medium text-gray-600">Transaction ID</th>
                <th className="p-4 font-medium text-gray-600">Booking ID</th>
                <th className="p-4 font-medium text-gray-600">Amount</th>

                <th className="p-4 font-medium text-gray-600">Status</th>
                <th className="p-4 font-medium text-gray-600">Date Logged</th>
              </tr>
            </thead>
            <tbody>
              {payments.map((payment, index) => (
                <tr key={payment.paymentId || index} className="border-b hover:bg-gray-50">
                  <td className="p-4 font-mono text-sm text-gray-500">{payment.paymentId?.slice(0, 10)}...</td>
                  <td className="p-4 font-mono text-sm text-blue-600 cursor-pointer">{payment.bookingId?.slice(0, 8)}...</td>
                  <td className="p-4 font-bold">{payment.currency} {payment.amount}</td>

                  <td className="p-4">
                    <span className={`px-2 py-1 rounded text-xs font-semibold ${payment.status?.toLowerCase() === 'succeeded' ? 'bg-green-100 text-green-800' :
                        payment.status?.toLowerCase() === 'refunded' ? 'bg-red-100 text-red-800' :
                          'bg-yellow-100 text-yellow-800'
                      }`}>
                      {payment.status?.toUpperCase()}
                    </span>
                  </td>
                  <td className="p-4 text-sm text-gray-500">
                    {payment.createdAt ? new Date(payment.createdAt).toLocaleDateString() : 'N/A'}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>
    </div>
  );
}
