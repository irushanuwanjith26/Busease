'use client';
import { useEffect, useState } from 'react';
import apiClient from '@/lib/api';
import { Plus, Edit2, Trash2 } from 'lucide-react';
import AddRouteModal from '@/components/routes/AddRouteModal';

interface Route {
  routeId: string;
  routeName: string;
  origin: string;
  destination: string;
  distance: number;
}

export default function RoutesPage() {
  const [routes, setRoutes] = useState<Route[]>([]);
  const [loading, setLoading] = useState(true);
  const [showAddModal, setShowAddModal] = useState(false);

  useEffect(() => {
    fetchRoutes();
  }, []);

  const fetchRoutes = async () => {
    try {
      setLoading(true);
      const res = await apiClient.get('/routes');
      if (res.data.success) {
        setRoutes(res.data.data);
      }
    } catch (error) {
      console.error('Failed to fetch routes', error);
    } finally {
      setLoading(false);
    }
  };

  return (
    <div>
      <div className="flex justify-between items-center mb-6">
        <h1 className="text-3xl font-bold">Manage Routes</h1>
        <button 
          onClick={() => setShowAddModal(true)}
          className="bg-blue-600 text-white px-4 py-2 rounded-lg flex items-center gap-2 hover:bg-blue-700 transition-colors"
        >
          <Plus className="w-5 h-5" /> Add Route
        </button>
      </div>

      <div className="bg-white rounded-lg shadow overflow-hidden">
        {loading ? (
          <div className="p-8 text-center text-gray-500">Loading routes...</div>
        ) : routes.length === 0 ? (
          <div className="p-8 text-center text-gray-500">No routes found.</div>
        ) : (
          <table className="w-full text-left">
            <thead className="bg-gray-50 border-b">
              <tr>
                <th className="p-4 font-medium text-gray-600">Route Name</th>
                <th className="p-4 font-medium text-gray-600">Origin</th>
                <th className="p-4 font-medium text-gray-600">Destination</th>
                <th className="p-4 font-medium text-gray-600">Distance (km)</th>
              </tr>
            </thead>
            <tbody>
              {routes.map((route) => (
                <tr key={route.routeId} className="border-b hover:bg-gray-50">
                  <td className="p-4">{route.routeName}</td>
                  <td className="p-4">{route.origin}</td>
                  <td className="p-4">{route.destination}</td>
                  <td className="p-4">{route.distance}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>

      {showAddModal && (
        <AddRouteModal 
          onClose={() => setShowAddModal(false)}
          onSuccess={() => {
            setShowAddModal(false);
            fetchRoutes();
          }}
        />
      )}
    </div>
  );
}
