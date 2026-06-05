'use client';
import { useState, useEffect } from 'react';
import apiClient from '@/lib/api';
import { Plus, Search, Clock, MapPin, Bus, Calendar, RefreshCw, Edit, Trash2, X } from 'lucide-react';

interface Schedule {
  scheduleId: string;
  routeId: string;
  busId: string;
  departureTime: any;
  arrivalTime: any;
  baseFare?: number;
  pricePerSeat?: number;
  route?: {
    routeId: string;
    startLocation?: string;
    endLocation?: string;
    origin?: string;
    destination?: string;
    distance: number;
  };
  bus?: {
    busId: string;
    busNumber: string;
    busType: string;
  };
}

interface Route {
  routeId: string;
  startLocation?: string;
  endLocation?: string;
  origin?: string;
  destination?: string;
  distance: number;
}

interface Bus {
  busId: string;
  busNumber: string;
  busType: string;
  totalSeats: number;
}

interface CreateScheduleFormData {
  routeId: string;
  busId: string;
  departureTime: string;
  arrivalTime: string;
  pricePerSeat: number;
  availableSeats?: number;
  recurringDays?: string[];
}

const daysOfWeek = [
  { value: 'monday', label: 'Mon' },
  { value: 'tuesday', label: 'Tue' },
  { value: 'wednesday', label: 'Wed' },
  { value: 'thursday', label: 'Thu' },
  { value: 'friday', label: 'Fri' },
  { value: 'saturday', label: 'Sat' },
  { value: 'sunday', label: 'Sun' },
];

// Schedule Card Component
function ScheduleCard({ schedule, onUpdate }: { schedule: Schedule; onUpdate: () => void }) {
  const handleDelete = async () => {
    if (window.confirm('Are you sure you want to delete this schedule?')) {
      try {
        await apiClient.delete(`/operators/schedules/${schedule.scheduleId}`);
        onUpdate();
      } catch (error) {
        console.error('Failed to delete schedule:', error);
      }
    }
  };

  return (
    <div className="bg-white rounded-lg border border-gray-200 p-6 hover:shadow-lg transition-shadow">
      <div className="flex items-start justify-between mb-4">
        <div className="flex items-center gap-3">
          <Bus className="w-8 h-8 text-blue-600 bg-blue-100 rounded-lg p-2" />
          <div>
            <h3 className="font-semibold text-gray-900">{schedule.bus?.busNumber || 'N/A'}</h3>
            <p className="text-sm text-gray-500">{schedule.bus?.busType}</p>
          </div>
        </div>
        <div className="flex gap-2">
          <button className="p-2 text-gray-400 hover:text-blue-600">
            <Edit className="w-4 h-4" />
          </button>
          <button onClick={handleDelete} className="p-2 text-gray-400 hover:text-red-600">
            <Trash2 className="w-4 h-4" />
          </button>
        </div>
      </div>

      <div className="space-y-3">
        <div className="flex items-center gap-2">
          <MapPin className="w-4 h-4 text-gray-400" />
          <span className="text-sm text-gray-600">
            {schedule.route?.origin || 'Unknown'} → {schedule.route?.destination || 'Unknown'}
          </span>
        </div>
        
        <div className="flex items-center gap-2">
          <Clock className="w-4 h-4 text-gray-400" />
          <span className="text-sm text-gray-600">
            {schedule.departureTime?._seconds ? new Date(schedule.departureTime._seconds * 1000).toLocaleTimeString() : new Date(schedule.departureTime).toLocaleTimeString()} - {schedule.arrivalTime?._seconds ? new Date(schedule.arrivalTime._seconds * 1000).toLocaleTimeString() : new Date(schedule.arrivalTime).toLocaleTimeString()}
          </span>
        </div>
        
        <div className="flex justify-between items-center pt-2 border-t">
          <span className="text-sm text-gray-500">Base Fare</span>
          <span className="font-semibold text-blue-600">Rs. {schedule.pricePerSeat || schedule.baseFare || 0}</span>
        </div>
      </div>
    </div>
  );
}

// Create Schedule Modal Component
function CreateScheduleModal({ 
  routes, 
  buses, 
  onClose, 
  onSuccess 
}: { 
  routes: Route[]; 
  buses: Bus[]; 
  onClose: () => void; 
  onSuccess: () => void; 
}) {
  const [formData, setFormData] = useState<CreateScheduleFormData>({
    routeId: '',
    busId: '',
    departureTime: '',
    arrivalTime: '',
    pricePerSeat: 0,
    availableSeats: 0,
    recurringDays: [],
  });
  const [loading, setLoading] = useState(false);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    
    if (formData.pricePerSeat <= 0) {
      alert("Price must be greater than 0");
      return;
    }
    
    if (new Date(formData.departureTime) >= new Date(formData.arrivalTime)) {
      alert("Departure time must be before arrival time");
      return;
    }

    setLoading(true);
    
    try {
      const payload = {
        ...formData,
        availableSeats: formData.availableSeats || buses.find(b => b.busId === formData.busId)?.totalSeats || 0
      };
      const response = await apiClient.post('/operators/schedules', payload);
      if (response.data.success) {
        onSuccess();
      }
    } catch (error) {
      console.error('Failed to create schedule:', error);
    } finally {
      setLoading(false);
    }
  };

  const toggleRecurringDay = (day: string) => {
    setFormData(prev => ({
      ...prev,
      recurringDays: prev.recurringDays?.includes(day)
        ? prev.recurringDays.filter(d => d !== day)
        : [...(prev.recurringDays || []), day]
    }));
  };

  return (
    <div className="fixed inset-0 bg-black/50 flex items-center justify-center z-50">
      <div className="bg-white rounded-lg w-full max-w-md mx-4">
        <div className="flex items-center justify-between p-6 border-b">
          <h2 className="text-lg font-semibold">Create New Schedule</h2>
          <button onClick={onClose} className="text-gray-400 hover:text-gray-600">
            <X className="w-5 h-5" />
          </button>
        </div>

        <form onSubmit={handleSubmit} className="p-6 space-y-4">
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">Route</label>
            <select
              value={formData.routeId}
              onChange={(e) => setFormData(prev => ({ ...prev, routeId: e.target.value }))}
              className="w-full border border-gray-300 rounded-lg px-3 py-2 focus:ring-2 focus:ring-blue-500"
              required
            >
              <option value="">Select a route</option>
              {routes.map((route) => (
                <option key={route.routeId} value={route.routeId}>
                  {route.origin || route.startLocation} → {route.destination || route.endLocation}
                </option>
              ))}
            </select>
          </div>

          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">Bus</label>
            <select
              value={formData.busId}
              onChange={(e) => setFormData(prev => ({ ...prev, busId: e.target.value }))}
              className="w-full border border-gray-300 rounded-lg px-3 py-2 focus:ring-2 focus:ring-blue-500"
              required
            >
              <option value="">Select a bus</option>
              {buses.map((bus) => (
                <option key={bus.busId} value={bus.busId}>
                  {bus.busNumber} - {bus.busType}
                </option>
              ))}
            </select>
          </div>

          <div className="grid grid-cols-2 gap-4">
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">Departure Time</label>
              <input
                type="datetime-local"
                value={formData.departureTime}
                onChange={(e) => setFormData(prev => ({ ...prev, departureTime: e.target.value }))}
                className="w-full border border-gray-300 rounded-lg px-3 py-2 focus:ring-2 focus:ring-blue-500"
                required
              />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">Arrival Time</label>
              <input
                type="datetime-local"
                value={formData.arrivalTime}
                onChange={(e) => setFormData(prev => ({ ...prev, arrivalTime: e.target.value }))}
                className="w-full border border-gray-300 rounded-lg px-3 py-2 focus:ring-2 focus:ring-blue-500"
                required
              />
            </div>
          </div>

          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">Price Per Seat (LKR)</label>
            <input
              type="number"
              value={formData.pricePerSeat}
              onChange={(e) => setFormData(prev => ({ ...prev, pricePerSeat: Number(e.target.value) }))}
              className="w-full border border-gray-300 rounded-lg px-3 py-2 focus:ring-2 focus:ring-blue-500"
              min="1"
              step="0.01"
              required
            />
          </div>

          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">Available Seats (Optional)</label>
            <input
              type="number"
              value={formData.availableSeats || ''}
              onChange={(e) => setFormData(prev => ({ ...prev, availableSeats: Number(e.target.value) }))}
              className="w-full border border-gray-300 rounded-lg px-3 py-2 focus:ring-2 focus:ring-blue-500"
              placeholder="Will default to bus total seats"
              min="1"
            />
          </div>

          <div>
            <label className="block text-sm font-medium text-gray-700 mb-2">Recurring Days</label>
            <div className="flex flex-wrap gap-2">
              {daysOfWeek.map((day) => (
                <button
                  key={day.value}
                  type="button"
                  onClick={() => toggleRecurringDay(day.value)}
                  className={`px-3 py-1 rounded-full text-sm ${
                    formData.recurringDays?.includes(day.value)
                      ? 'bg-blue-600 text-white'
                      : 'bg-gray-100 text-gray-700 hover:bg-gray-200'
                  }`}
                >
                  {day.label}
                </button>
              ))}
            </div>
          </div>

          <div className="flex gap-3 pt-4">
            <button
              type="button"
              onClick={onClose}
              className="flex-1 px-4 py-2 border border-gray-300 rounded-lg text-gray-700 hover:bg-gray-50"
            >
              Cancel
            </button>
            <button
              type="submit"
              disabled={loading}
              className="flex-1 px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 disabled:opacity-50"
            >
              {loading ? 'Creating...' : 'Create Schedule'}
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}

export default function SchedulesPage() {
  const [schedules, setSchedules] = useState<Schedule[]>([]);
  const [routes, setRoutes] = useState<Route[]>([]);
  const [buses, setBuses] = useState<Bus[]>([]);
  const [loading, setLoading] = useState(true);
  const [searchQuery, setSearchQuery] = useState('');
  const [showCreateModal, setShowCreateModal] = useState(false);
  const [refreshing, setRefreshing] = useState(false);

  useEffect(() => {
    fetchData();
  }, []);

  const fetchData = async () => {
    try {
      setLoading(true);
      const [schedulesRes, routesRes, busesRes] = await Promise.all([
        apiClient.get('/operators/schedules'),
        apiClient.get('/routes'),
        apiClient.get('/operators/buses')
      ]);
      
      if (schedulesRes.data.success) setSchedules(schedulesRes.data.data);
      if (routesRes.data.success) setRoutes(routesRes.data.data);
      if (busesRes.data.success) setBuses(busesRes.data.data);
    } catch (error) {
      console.error('Failed to fetch data:', error);
    } finally {
      setLoading(false);
    }
  };

  const handleRefresh = async () => {
    setRefreshing(true);
    await fetchData();
    setRefreshing(false);
  };

  const filteredSchedules = schedules.filter(schedule => {
    const searchLower = searchQuery.toLowerCase();
    return (
      (schedule.route?.origin?.toLowerCase() || '').includes(searchLower) ||
      (schedule.route?.destination?.toLowerCase() || '').includes(searchLower) ||
      (schedule.bus?.busNumber?.toLowerCase() || '').includes(searchLower)
    );
  });

  if (loading) {
    return (
      <div className="flex items-center justify-center h-64">
        <div className="animate-spin rounded-full h-8 w-8 border-b-2 border-blue-600"></div>
      </div>
    );
  }

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
        <div>
          <h1 className="text-2xl font-bold text-gray-900">Schedule Management</h1>
          <p className="text-gray-600 mt-1">{schedules.length} Active Schedules</p>
        </div>
        <div className="flex items-center gap-3">
          <button
            onClick={handleRefresh}
            disabled={refreshing}
            className="flex items-center gap-2 px-4 py-2 text-gray-600 hover:text-gray-800 disabled:opacity-50"
          >
            <RefreshCw className={`w-4 h-4 ${refreshing ? 'animate-spin' : ''}`} />
            Refresh
          </button>
          <button
            onClick={() => setShowCreateModal(true)}
            className="flex items-center gap-2 bg-blue-600 text-white px-4 py-2 rounded-lg hover:bg-blue-700 transition-colors"
          >
            <Plus className="w-4 h-4" />
            Create Schedule
          </button>
        </div>
      </div>

      {/* Search */}
      <div className="relative">
        <Search className="absolute left-3 top-1/2 transform -translate-y-1/2 text-gray-400 w-4 h-4" />
        <input
          type="text"
          placeholder="Search schedules by route or bus..."
          value={searchQuery}
          onChange={(e) => setSearchQuery(e.target.value)}
          className="w-full pl-10 pr-4 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500 focus:border-blue-500"
        />
      </div>

      {/* Schedule Grid */}
      {filteredSchedules.length === 0 ? (
        <div className="text-center py-16">
          <Calendar className="mx-auto h-16 w-16 text-gray-400 mb-4" />
          <h3 className="text-lg font-medium text-gray-900 mb-2">
            {schedules.length === 0 ? 'No schedules created' : 'No schedules found'}
          </h3>
          <p className="text-gray-500 mb-6">
            {schedules.length === 0 ? 'Create your first schedule to start accepting bookings' : 'Try adjusting your search terms'}
          </p>
          {schedules.length === 0 && (
            <button
              onClick={() => setShowCreateModal(true)}
              className="bg-blue-600 text-white px-4 py-2 rounded-lg hover:bg-blue-700"
            >
              Create Schedule
            </button>
          )}
        </div>
      ) : (
        <div className="grid grid-cols-1 lg:grid-cols-2 xl:grid-cols-3 gap-6">
          {filteredSchedules.map((schedule) => (
            <ScheduleCard key={schedule.scheduleId} schedule={schedule} onUpdate={fetchData} />
          ))}
        </div>
      )}

      {/* Create Schedule Modal */}
      {showCreateModal && (
        <CreateScheduleModal
          routes={routes}
          buses={buses}
          onClose={() => setShowCreateModal(false)}
          onSuccess={() => {
            setShowCreateModal(false);
            fetchData();
          }}
        />
      )}
    </div>
  );
}
