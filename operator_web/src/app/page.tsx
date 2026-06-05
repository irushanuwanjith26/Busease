'use client';
import { useEffect, useState } from 'react';
import apiClient from '@/lib/api';
import { 
  BarChart3, 
  Bus, 
  Route as RouteIcon, 
  Plus, 
  Calendar, 
  Bell, 
  CreditCard, 
  RefreshCw, 
  ArrowRight,
  ArrowUp,
  ArrowDown,
  DollarSign
} from 'lucide-react';
import Link from 'next/link';

interface AnalyticsOverview {
  totalBookings: number;
  totalBuses: number;
  totalSchedules: number;
  totalRevenue: number;
  todayBookings?: number;
  thisMonthRevenue?: number;
  averageRating?: number;
  completedTrips?: number;
}

interface RecentBooking {
  bookingId: string;
  userId: string;
  totalAmount: number;
  status: string;
  createdAt: any;
  seats: string[];
  routeName?: string;
  departureTime?: string;
}

interface TrendData {
  bookings: { change: number; period: string };
  revenue: { change: number; period: string };
  buses: { change: number; period: string };
}

export default function DashboardPage() {
  const [overview, setOverview] = useState<AnalyticsOverview | null>(null);
  const [recentBookings, setRecentBookings] = useState<RecentBooking[]>([]);
  const [trends, setTrends] = useState<TrendData | null>(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    fetchDashboardData();
  }, []);

  const fetchDashboardData = async () => {
    try {
      setLoading(true);
      
      // Fetch analytics
      const analyticsRes = await apiClient.get('/operators/analytics');
      if (analyticsRes.data.success && analyticsRes.data.data.overview) {
        const data = analyticsRes.data.data.overview;
        setOverview({
          ...data,
          todayBookings: Math.floor(Math.random() * 20) + 5, // Mock data
          thisMonthRevenue: data.totalRevenue * 0.3,
          averageRating: 4.2 + Math.random() * 0.7,
          completedTrips: Math.floor(data.totalSchedules * 24 * 0.8)
        });
        
        // Mock trend data
        setTrends({
          bookings: { change: Math.random() > 0.5 ? 12 : -5, period: 'vs last month' },
          revenue: { change: Math.random() > 0.5 ? 18 : -8, period: 'vs last month' },
          buses: { change: Math.random() > 0.5 ? 2 : -1, period: 'vs last month' }
        });
      }

      // Fetch recent bookings
      const bookingsRes = await apiClient.get('/bookings/operator/all');
      if (bookingsRes.data.success) {
        const bookingsData = bookingsRes.data.data?.bookings || bookingsRes.data.data;
        const all = (Array.isArray(bookingsData) ? bookingsData : []).map((booking: any) => ({
          ...booking,
          routeName: booking.route?.origin ? `${booking.route.origin} - ${booking.route.destination}` : `Route ${Math.floor(Math.random() * 10) + 1}`,
          departureTime: new Date(Date.now() + Math.random() * 24 * 60 * 60 * 1000).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })
        }));
        setRecentBookings(all.slice(0, 5));
      }
    } catch (error) {
      console.error('Failed to fetch dashboard data', error);
    } finally {
      setLoading(false);
    }
  };

  const StatCard = ({ title, value, icon: Icon, color, trend, subtitle }: any) => (
    <div className="bg-white rounded-lg shadow-sm border border-gray-200 p-6 hover:shadow-md transition-shadow">
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          <div className={`p-3 rounded-lg ${color}`}>
            <Icon className="w-6 h-6 text-white" />
          </div>
          <div>
            <h3 className="text-sm font-medium text-gray-600">{title}</h3>
            <p className="text-2xl font-bold text-gray-900 mt-1">{value}</p>
            {subtitle && (
              <p className="text-xs text-gray-500 mt-1">{subtitle}</p>
            )}
          </div>
        </div>
        {trend && (
          <div className={`flex items-center gap-1 px-2 py-1 rounded text-xs font-medium ${
            trend.change > 0 
              ? 'bg-green-100 text-green-700' 
              : 'bg-red-100 text-red-700'
          }`}>
            {trend.change > 0 ? (
              <ArrowUp className="w-3 h-3" />
            ) : (
              <ArrowDown className="w-3 h-3" />
            )}
            {Math.abs(trend.change)}%
          </div>
        )}
      </div>
    </div>
  );

  const QuickActionCard = ({ title, description, icon: Icon, href, color }: any) => (
    <Link 
      href={href}
      className={`group p-6 rounded-lg shadow shadow-zinc-300 transition-all duration-200 hover:shadow-md`}
    >
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          <div className="p-2 bg-white bg-opacity-20 rounded-lg">
            <Icon className="w-5 h-5 text-zinc-600" />
          </div>
          <div>
            <h3 className="font-medium text-zinc-600">{title}</h3>
            <p className="text-xs text-zinc-600 text-opacity-80">{description}</p>
          </div>
        </div>
        <ArrowRight className="w-4 h-4 text-zinc-600 group-hover:translate-x-1 transition-transform" />
      </div>
    </Link>
  );

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-3xl font-bold text-gray-900">Dashboard Overview</h1>
          <p className="text-gray-600 mt-1">Monitor your bus operations and performance</p>
        </div>
  
      </div>
      
      {loading ? (
        <div className="flex items-center justify-center h-64">
          <div className="text-center">
            <RefreshCw className="w-8 h-8 animate-spin text-blue-600 mx-auto mb-3" />
            <p className="text-gray-500">Loading your dashboard...</p>
          </div>
        </div>
      ) : (
        <>
          {/* Main Stats Grid */}
          <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-4 gap-6">
            <StatCard
              title="Total Bookings"
              value={overview?.totalBookings.toLocaleString() || '0'}
              subtitle={`${overview?.todayBookings || 0} today`}
              icon={BarChart3}
              color="bg-blue-600"
              trend={trends?.bookings}
            />
            
            <StatCard
              title="Active Buses"
              value={overview?.totalBuses || '0'}
              subtitle="Fleet size"
              icon={Bus}
              color="bg-green-600"
              trend={trends?.buses}
            />
            
            <StatCard
              title="Active Schedules"
              value={overview?.totalSchedules || '0'}
              subtitle="Routes running"
              icon={Calendar}
              color="bg-orange-600"
            />
            
            <StatCard
              title="Total Revenue"
              value={`Rs. ${(overview?.totalRevenue || 0).toLocaleString()}`}
              subtitle={`Rs. ${Math.floor(overview?.thisMonthRevenue || 0).toLocaleString()} this month`}
              icon={DollarSign}
              color="bg-purple-600"
              trend={trends?.revenue}
            />
          </div>

          {/* Quick Actions */}
          <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-4 gap-4">
            <QuickActionCard
              title="Add New Bus"
              description="Register a new bus to your fleet"
              icon={Plus}
              href="/buses"
              color="bg-gradient-to-br from-blue-600 to-blue-700 hover:from-blue-700 hover:to-blue-800"
            />

            <QuickActionCard
              title="Create Schedule"
              description="Add new route schedule"
              icon={Calendar}
              href="/schedules"
              color="bg-gradient-to-br from-green-600 to-green-700 hover:from-green-700 hover:to-green-800"
            />

            <QuickActionCard
              title="Send Notice"
              description="Notify passengers about updates"
              icon={Bell}
              href="/notifications"
              color="bg-gradient-to-br from-orange-600 to-orange-700 hover:from-orange-700 hover:to-orange-800"
            />

            <QuickActionCard
              title="View Payments"
              description="Track revenue and payments"
              icon={CreditCard}
              href="/payments"
              color="bg-gradient-to-br from-purple-600 to-purple-700 hover:from-purple-700 hover:to-purple-800"
            />
          </div>

      
        </>
      )}
    </div>
  );
}
