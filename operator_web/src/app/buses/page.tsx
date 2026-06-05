'use client';
import { useState, useEffect } from 'react';
import apiClient from '@/lib/api';
import { Plus, Search, Bus, Wifi, Battery, BookOpen, Lightbulb, Droplets, Cookie, Tv, RefreshCw, Edit, Trash2, X } from 'lucide-react';
import AddBusModal from '@/components/buses/AddBusModel';
import BusCard from '@/components/buses/BusCard';

export interface Bus {
  busId: string;
  busNumber: string;
  totalSeats: number;
  busType: string;
  amenities: string[];
  isActive: boolean;
  operatorId: string;
}

export interface AddBusFormData {
  busNumber: string;
  totalSeats: number;
  busType: string;
  amenities: string[];
}

export const availableAmenities = [
  { name: 'WiFi', icon: Wifi },
  { name: 'Charging Points', icon: Battery },
  { name: 'Reading Lights', icon: Lightbulb },
  { name: 'Reclining Seats', icon: BookOpen },
  { name: 'Water Bottle', icon: Droplets },
  { name: 'Snacks', icon: Cookie },
  { name: 'Entertainment System', icon: Tv },
];

export default function BusesPage() {
  const [buses, setBuses] = useState<Bus[]>([]);
  const [loading, setLoading] = useState(true);
  const [searchQuery, setSearchQuery] = useState('');
  const [showAddModal, setShowAddModal] = useState(false);
  const [refreshing, setRefreshing] = useState(false);

  useEffect(() => {
    fetchBuses();
  }, []);

  const fetchBuses = async () => {
    try {
      setLoading(true);
      const res = await apiClient.get('/operators/buses');
      if (res.data.success) {
        setBuses(res.data.data);
      }
    } catch (error) {
      console.error('Failed to fetch buses:', error);
    } finally {
      setLoading(false);
    }
  };

  const handleRefresh = async () => {
    setRefreshing(true);
    await fetchBuses();
    setRefreshing(false);
  };

  const filteredBuses = buses.filter(bus => 
    bus.busNumber.toLowerCase().includes(searchQuery.toLowerCase()) ||
    bus.busType.toLowerCase().includes(searchQuery.toLowerCase())
  );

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
          <h1 className="text-2xl font-bold text-gray-900">Bus Management</h1>
          <p className="text-gray-600 mt-1">{buses.length} Buses Registered</p>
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
            onClick={() => setShowAddModal(true)}
            className="flex items-center gap-2 bg-blue-600 text-white px-4 py-2 rounded-lg hover:bg-blue-700 transition-colors"
          >
            <Plus className="w-4 h-4" />
            Add New Bus
          </button>
        </div>
      </div>

      {/* Search */}
      <div className="relative">
        <Search className="absolute left-3 top-1/2 transform -translate-y-1/2 text-gray-400 w-4 h-4" />
        <input
          type="text"
          placeholder="Search buses by number or type..."
          value={searchQuery}
          onChange={(e) => setSearchQuery(e.target.value)}
          className="w-full pl-10 pr-4 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500 focus:border-blue-500"
        />
      </div>

      {/* Bus Grid */}
      {filteredBuses.length === 0 ? (
        <div className="text-center py-16">
          <Bus className="mx-auto h-16 w-16 text-gray-400 mb-4" />
          <h3 className="text-lg font-medium text-gray-900 mb-2">
            {buses.length === 0 ? 'No buses registered' : 'No buses found'}
          </h3>
          <p className="text-gray-500 mb-6">
            {buses.length === 0 ? 'Add your first bus to get started' : 'Try adjusting your search terms'}
          </p>
          {buses.length === 0 && (
            <button
              onClick={() => setShowAddModal(true)}
              className="bg-blue-600 text-white px-4 py-2 rounded-lg hover:bg-blue-700"
            >
              Add Bus
            </button>
          )}
        </div>
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
          {filteredBuses.map((bus) => (
            <BusCard key={bus.busId} bus={bus} onUpdate={fetchBuses} />
          ))}
        </div>
      )}

      {/* Add Bus Modal */}
      {showAddModal && (
        <AddBusModal
          onClose={() => setShowAddModal(false)}
          onSuccess={() => {
            setShowAddModal(false);
            fetchBuses();
          }}
        />
      )}
    </div>
  );
}
