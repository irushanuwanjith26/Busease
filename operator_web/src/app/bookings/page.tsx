'use client';
import { useEffect, useState } from 'react';
import apiClient from '@/lib/api';
import { 
  User, 
  Calendar, 
  MapPin, 
  Search, 
  Filter,
  RefreshCw,
  Download,
  Eye,
  CheckCircle,
  XCircle,
  Clock,
  Users,
  DollarSign,
  Phone,
  Mail,
  MoreHorizontal
} from 'lucide-react';

interface Booking {
  bookingId: string;
  userId: string;
  scheduleId: string;
  seats: string[];
  totalAmount: number;
  status: string;
  createdAt: any;
  passengerName?: string;
  passengerPhone?: string;
  passengerEmail?: string;
  routeName?: string;
  busNumber?: string;
  departureTime?: string;
  departureDate?: string;
}

interface FilterState {
  status: string;
  dateRange: string;
  busNumber: string;
}

export default function BookingsPage() {
  const [bookings, setBookings] = useState<Booking[]>([]);
  const [loading, setLoading] = useState(true);
  const [refreshing, setRefreshing] = useState(false);
  const [searchQuery, setSearchQuery] = useState('');
  const [showFilters, setShowFilters] = useState(false);
  const [selectedBooking, setSelectedBooking] = useState<Booking | null>(null);
  
  const [filters, setFilters] = useState<FilterState>({
    status: 'all',
    dateRange: 'all',
    busNumber: 'all'
  });

  useEffect(() => {
    fetchBookings();
  }, []);

  const fetchBookings = async () => {
    try {
      setLoading(true);
      const res = await apiClient.get('/bookings/operator/all');
      if (res.data.success) {
        // Handle pagination object { bookings: [...], total, hasMore }
        const bookingsData = Array.isArray(res.data.data) 
          ? res.data.data 
          : (res.data.data?.bookings || []);
          
        // Enhance booking data with mock information
        const enhancedBookings = bookingsData.map((booking: any) => ({
          ...booking,
          passengerName: `Passenger ${Math.floor(Math.random() * 1000)}`,
          passengerPhone: `+94 ${Math.floor(Math.random() * 90000000) + 10000000}`,
          passengerEmail: `passenger${Math.floor(Math.random() * 1000)}@email.com`,
          routeName: `Route ${Math.floor(Math.random() * 10) + 1}`,
          busNumber: `NB-${Math.floor(Math.random() * 9000) + 1000}`,
          departureTime: new Date(Date.now() + Math.random() * 24 * 60 * 60 * 1000).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }),
          departureDate: new Date(Date.now() + Math.random() * 7 * 24 * 60 * 60 * 1000).toLocaleDateString()
        }));
        setBookings(enhancedBookings);
      }
    } catch (error) {
      console.error('Failed to fetch bookings', error);
    } finally {
      setLoading(false);
      setRefreshing(false);
    }
  };

  const handleRefresh = async () => {
    setRefreshing(true);
    await fetchBookings();
  };

  const handleStatusChange = async (bookingId: string, newStatus: string) => {
    try {
      // API call would go here
      setBookings(prev => prev.map(booking => 
        booking.bookingId === bookingId 
          ? { ...booking, status: newStatus }
          : booking
      ));
    } catch (error) {
      console.error('Failed to update booking status', error);
    }
  };

  const filteredBookings = bookings.filter(booking => {
    const matchesSearch = 
      booking.bookingId.toLowerCase().includes(searchQuery.toLowerCase()) ||
      booking.passengerName?.toLowerCase().includes(searchQuery.toLowerCase()) ||
      booking.busNumber?.toLowerCase().includes(searchQuery.toLowerCase()) ||
      booking.routeName?.toLowerCase().includes(searchQuery.toLowerCase());

    const matchesStatus = filters.status === 'all' || booking.status === filters.status;
    const matchesBus = filters.busNumber === 'all' || booking.busNumber === filters.busNumber;

    return matchesSearch && matchesStatus && matchesBus;
  });

  const getStatusColor = (status: string) => {
    switch (status.toLowerCase()) {
      case 'confirmed': return 'bg-green-100 text-green-800 border-green-200';
      case 'cancelled': return 'bg-red-100 text-red-800 border-red-200';
      case 'pending': return 'bg-yellow-100 text-yellow-800 border-yellow-200';
      case 'completed': return 'bg-blue-100 text-blue-800 border-blue-200';
      default: return 'bg-gray-100 text-gray-800 border-gray-200';
    }
  };

  const getStatusIcon = (status: string) => {
    switch (status.toLowerCase()) {
      case 'confirmed': return CheckCircle;
      case 'cancelled': return XCircle;
      case 'pending': return Clock;
      case 'completed': return CheckCircle;
      default: return Clock;
    }
  };

  const uniqueBusNumbers = Array.from(new Set(bookings.map(b => b.busNumber).filter(Boolean)));

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col lg:flex-row lg:items-center lg:justify-between gap-4">
        <div>
          <h1 className="text-3xl font-bold text-gray-900">Booking Management</h1>
          <p className="text-gray-600 mt-1">
            {filteredBookings.length} of {bookings.length} bookings
          </p>
        </div>
      </div>

      {/* Search and Filters */}
      <div className="bg-white rounded-lg border border-gray-200 p-4">
        <div className="flex flex-col lg:flex-row gap-4">
          {/* Search */}
          <div className="relative flex-1">
            <Search className="absolute left-3 top-1/2 transform -translate-y-1/2 text-gray-400 w-4 h-4" />
            <input
              type="text"
              placeholder="Search bookings, passengers, bus numbers..."
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              className="w-full pl-10 pr-4 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500 focus:border-blue-500"
            />
          </div>

          {/* Filters */}
          <div className="flex items-center gap-3">
            <button
              onClick={() => setShowFilters(!showFilters)}
              className="flex items-center gap-2 px-4 py-2 border border-gray-300 rounded-lg hover:bg-gray-50 transition-colors"
            >
              <Filter className="w-4 h-4" />
              Filters
            </button>

            {showFilters && (
              <>
                <select
                  value={filters.status}
                  onChange={(e) => setFilters(prev => ({ ...prev, status: e.target.value }))}
                  className="px-3 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500 focus:border-blue-500"
                >
                  <option value="all">All Status</option>
                  <option value="pending">Pending</option>
                  <option value="confirmed">Confirmed</option>
                  <option value="completed">Completed</option>
                  <option value="cancelled">Cancelled</option>
                </select>

                <select
                  value={filters.busNumber}
                  onChange={(e) => setFilters(prev => ({ ...prev, busNumber: e.target.value }))}
                  className="px-3 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500 focus:border-blue-500"
                >
                  <option value="all">All Buses</option>
                  {uniqueBusNumbers.map(busNumber => (
                    <option key={busNumber} value={busNumber}>{busNumber}</option>
                  ))}
                </select>
              </>
            )}
          </div>
        </div>
      </div>

      {/* Bookings Table */}
      <div className="bg-white rounded-lg border border-gray-200 overflow-hidden">
        {loading ? (
          <div className="flex items-center justify-center h-64">
            <div className="text-center">
              <RefreshCw className="w-8 h-8 animate-spin text-blue-600 mx-auto mb-3" />
              <p className="text-gray-500">Loading bookings...</p>
            </div>
          </div>
        ) : filteredBookings.length === 0 ? (
          <div className="text-center py-16">
            <Users className="mx-auto h-16 w-16 text-gray-400 mb-4" />
            <h3 className="text-lg font-medium text-gray-900 mb-2">No bookings found</h3>
            <p className="text-gray-500">Try adjusting your search or filter criteria</p>
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left">
              <thead className="bg-gray-50 border-b border-gray-200">
                <tr>
                  <th className="p-4 font-medium text-gray-600">Booking Details</th>
                  <th className="p-4 font-medium text-gray-600">Passenger</th>
                  <th className="p-4 font-medium text-gray-600">Journey</th>
                  <th className="p-4 font-medium text-gray-600">Seats & Amount</th>
                  <th className="p-4 font-medium text-gray-600">Status</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-gray-200">
                {filteredBookings.map((booking) => {
                  const StatusIcon = getStatusIcon(booking.status);
                  
                  return (
                    <tr key={booking.bookingId} className="hover:bg-gray-50 transition-colors">
                      <td className="p-4">
                        <div>
                          <p className="font-mono text-sm text-gray-900">
                            {booking.bookingId.slice(0, 12)}...
                          </p>
                          <p className="text-xs text-gray-500">
                            {new Date(booking.createdAt?.seconds * 1000).toLocaleDateString() || 'Date N/A'}
                          </p>
                        </div>
                      </td>
                      
                      <td className="p-4">
                        <div className="flex items-center gap-3">
                          <div className="w-8 h-8 bg-blue-100 rounded-full flex items-center justify-center">
                            <User className="w-4 h-4 text-blue-600" />
                          </div>
                          <div>
                            <p className="text-sm font-medium text-gray-900">
                              {booking.passengerName}
                            </p>
                            <p className="text-xs text-gray-500 flex items-center gap-1">
                              <Phone className="w-3 h-3" />
                              {booking.passengerPhone}
                            </p>
                          </div>
                        </div>
                      </td>

                      <td className="p-4">
                        <div>
                          <p className="text-sm font-medium text-gray-900 flex items-center gap-1">
                            <MapPin className="w-3 h-3" />
                            {booking.routeName}
                          </p>
                          <p className="text-xs text-gray-500">{booking.busNumber}</p>
                          <p className="text-xs text-gray-500 flex items-center gap-1">
                            <Calendar className="w-3 h-3" />
                            {booking.departureDate} at {booking.departureTime}
                          </p>
                        </div>
                      </td>

                      <td className="p-4">
                        <div>
                          <div className="flex items-center gap-1 mb-1">
                            <span className="bg-blue-100 text-blue-800 px-2 py-1 rounded text-xs font-medium">
                              {booking.seats?.join(', ') || 'N/A'}
                            </span>
                          </div>
                          <p className="text-sm font-bold text-gray-900">
                            Rs. {booking.totalAmount.toLocaleString()}
                          </p>
                        </div>
                      </td>

                      <td className="p-4">
                        <div className="flex items-center gap-2">
                          <span className={`inline-flex items-center gap-1 px-2 py-1 rounded border text-xs font-medium capitalize ${getStatusColor(booking.status)}`}>
                            <StatusIcon className="w-3 h-3" />
                            {booking.status}
                          </span>
                        </div>
                      </td>

                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}
      </div>

      {/* Booking Details Modal */}
      {selectedBooking && (
        <div className="fixed inset-0 bg-black/50 flex items-center justify-center z-50 p-4">
          <div className="bg-white rounded-lg p-6 w-full max-w-2xl max-h-[90vh] overflow-y-auto">
            <div className="flex items-center justify-between mb-6">
              <h2 className="text-xl font-bold text-gray-900">Booking Details</h2>
              <button
                onClick={() => setSelectedBooking(null)}
                className="p-2 text-gray-400 hover:text-gray-600"
              >
                ✕
              </button>
            </div>
            
            <div className="space-y-6">
              {/* Status Badge */}
              <div className="flex items-center gap-3">
                {(() => {
                  const StatusIcon = getStatusIcon(selectedBooking.status);
                  return (
                    <span className={`inline-flex items-center gap-2 px-3 py-2 rounded-lg border ${getStatusColor(selectedBooking.status)}`}>
                      <StatusIcon className="w-4 h-4" />
                      {selectedBooking.status.toUpperCase()}
                    </span>
                  );
                })()}
                <span className="text-sm text-gray-500">
                  Booking ID: {selectedBooking.bookingId}
                </span>
              </div>

              {/* Passenger Information */}
              <div className="bg-gray-50 rounded-lg p-4">
                <h3 className="font-semibold text-gray-900 mb-3">Passenger Information</h3>
                <div className="grid grid-cols-1 md:grid-cols-2 gap-3">
                  <div>
                    <p className="text-sm text-gray-600">Name</p>
                    <p className="font-medium">{selectedBooking.passengerName}</p>
                  </div>
                  <div>
                    <p className="text-sm text-gray-600">Phone</p>
                    <p className="font-medium">{selectedBooking.passengerPhone}</p>
                  </div>
                  <div className="md:col-span-2">
                    <p className="text-sm text-gray-600">Email</p>
                    <p className="font-medium">{selectedBooking.passengerEmail}</p>
                  </div>
                </div>
              </div>

              {/* Journey Details */}
              <div className="bg-gray-50 rounded-lg p-4">
                <h3 className="font-semibold text-gray-900 mb-3">Journey Information</h3>
                <div className="grid grid-cols-1 md:grid-cols-2 gap-3">
                  <div>
                    <p className="text-sm text-gray-600">Route</p>
                    <p className="font-medium">{selectedBooking.routeName}</p>
                  </div>
                  <div>
                    <p className="text-sm text-gray-600">Bus Number</p>
                    <p className="font-medium">{selectedBooking.busNumber}</p>
                  </div>
                  <div>
                    <p className="text-sm text-gray-600">Departure Date</p>
                    <p className="font-medium">{selectedBooking.departureDate}</p>
                  </div>
                  <div>
                    <p className="text-sm text-gray-600">Departure Time</p>
                    <p className="font-medium">{selectedBooking.departureTime}</p>
                  </div>
                </div>
              </div>

              {/* Booking Details */}
              <div className="bg-gray-50 rounded-lg p-4">
                <h3 className="font-semibold text-gray-900 mb-3">Booking Summary</h3>
                <div className="space-y-3">
                  <div className="flex justify-between">
                    <span className="text-gray-600">Selected Seats:</span>
                    <span className="font-medium">{selectedBooking.seats?.join(', ') || 'N/A'}</span>
                  </div>
                  <div className="flex justify-between">
                    <span className="text-gray-600">Number of Seats:</span>
                    <span className="font-medium">{selectedBooking.seats?.length || 0}</span>
                  </div>
                  <div className="flex justify-between text-lg font-bold">
                    <span>Total Amount:</span>
                    <span>Rs. {selectedBooking.totalAmount.toLocaleString()}</span>
                  </div>
                </div>
              </div>

              {/* Action Buttons */}
              <div className="flex gap-3 pt-4 border-t">
                {selectedBooking.status === 'pending' && (
                  <button 
                    onClick={() => {
                      handleStatusChange(selectedBooking.bookingId, 'confirmed');
                      setSelectedBooking({...selectedBooking, status: 'confirmed'});
                    }}
                    className="flex-1 bg-green-600 text-white py-2 px-4 rounded-lg hover:bg-green-700 transition-colors"
                  >
                    Confirm Booking
                  </button>
                )}
                
                {selectedBooking.status !== 'cancelled' && (
                  <button 
                    onClick={() => {
                      handleStatusChange(selectedBooking.bookingId, 'cancelled');
                      setSelectedBooking({...selectedBooking, status: 'cancelled'});
                    }}
                    className="flex-1 bg-red-600 text-white py-2 px-4 rounded-lg hover:bg-red-700 transition-colors"
                  >
                    Cancel Booking
                  </button>
                )}
              </div>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
