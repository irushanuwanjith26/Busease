import { AddBusFormData, availableAmenities } from "@/app/buses/page";
import apiClient from "@/lib/api";
import { X } from "lucide-react";
import { useState } from "react";
const busTypes = ['AC', 'Non-AC', 'Semi-Luxury', 'Luxury'];

export default function AddBusModal({ onClose, onSuccess }: { onClose: () => void; onSuccess: () => void }) {
  const [formData, setFormData] = useState<AddBusFormData>({
    busNumber: '',
    totalSeats: 40,
    busType: 'Non-AC',
    amenities: []
  });
  const [loading, setLoading] = useState(false);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    try {
      setLoading(true);
      
      // Auto-generate basic seat layout since operator UI doesn't provide it
      const rows = Math.ceil(formData.totalSeats / 4);
      const cols = 4;
      const seats = [];
      const colLabels = ['A', 'B', 'C', 'D'];
      
      let seatsCount = 0;
      for (let r = 1; r <= rows; r++) {
        for (let c = 0; c < cols; c++) {
          if (seatsCount >= formData.totalSeats) break;
          seats.push({
            seatNumber: `${r}${colLabels[c]}`,
            status: 'available',
            position: colLabels[c],
            type: 'regular',
            column: c + 1,
            row: r,
            isAvailable: true
          });
          seatsCount++;
        }
      }

      const payload = {
        ...formData,
        seatLayout: {
          totalRows: rows,
          totalColumns: cols,
          seats: seats,
          aisles: [{ afterColumn: 2 }]
        }
      };

      const res = await apiClient.post('/operators/buses', payload);
      if (res.data.success) {
        onSuccess();
      }
    } catch (error) {
      console.error('Failed to add bus:', error);
    } finally {
      setLoading(false);
    }
  };

  const toggleAmenity = (amenity: string) => {
    setFormData(prev => ({
      ...prev,
      amenities: prev.amenities.includes(amenity)
        ? prev.amenities.filter(a => a !== amenity)
        : [...prev.amenities, amenity]
    }));
  };

  return (
    <div className="fixed inset-0 bg-black/50 flex items-center justify-center z-50">
      <div className="bg-white rounded-lg p-6 w-full max-w-2xl max-h-[90vh] overflow-y-auto">
        <div className="flex items-center justify-between mb-6">
          <h2 className="text-xl font-bold text-gray-900">Add New Bus</h2>
          <button
            onClick={onClose}
            className="p-2 text-gray-400 hover:text-gray-600"
          >
            <X className="w-5 h-5" />
          </button>
        </div>

        <form onSubmit={handleSubmit} className="space-y-6">
          <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-2">
                Bus Number
              </label>
              <input
                type="text"
                required
                value={formData.busNumber}
                onChange={(e) => setFormData(prev => ({ ...prev, busNumber: e.target.value }))}
                className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500 focus:border-blue-500"
                placeholder="e.g., NB-1234"
              />
            </div>

            <div>
              <label className="block text-sm font-medium text-gray-700 mb-2">
                Total Seats
              </label>
              <input
                type="number"
                required
                min="20"
                max="60"
                value={formData.totalSeats}
                onChange={(e) => setFormData(prev => ({ ...prev, totalSeats: parseInt(e.target.value) }))}
                className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500 focus:border-blue-500"
              />
            </div>
          </div>

          <div>
            <label className="block text-sm font-medium text-gray-700 mb-2">
              Bus Type
            </label>
            <select
              value={formData.busType}
              onChange={(e) => setFormData(prev => ({ ...prev, busType: e.target.value }))}
              className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500 focus:border-blue-500"
            >
              {busTypes.map(type => (
                <option key={type} value={type}>{type}</option>
              ))}
            </select>
          </div>

          <div>
            <label className="block text-sm font-medium text-gray-700 mb-3">
              Amenities
            </label>
            <div className="grid grid-cols-2 md:grid-cols-4 gap-3">
              {availableAmenities.map(({ name, icon: Icon }) => (
                <label
                  key={name}
                  className={`flex items-center gap-2 p-3 rounded-lg border cursor-pointer transition-colors ${
                    formData.amenities.includes(name)
                      ? 'bg-blue-50 border-blue-300 text-blue-700'
                      : 'bg-gray-50 border-gray-200 hover:bg-gray-100'
                  }`}
                >
                  <input
                    type="checkbox"
                    checked={formData.amenities.includes(name)}
                    onChange={() => toggleAmenity(name)}
                    className="sr-only"
                  />
                  <Icon className="w-4 h-4" />
                  <span className="text-sm font-medium">{name}</span>
                </label>
              ))}
            </div>
          </div>

          <div className="flex items-center justify-end gap-3 pt-4 border-t">
            <button
              type="button"
              onClick={onClose}
              className="px-4 py-2 text-gray-600 hover:text-gray-800"
            >
              Cancel
            </button>
            <button
              type="submit"
              disabled={loading}
              className="flex items-center gap-2 bg-blue-600 text-white px-6 py-2 rounded-lg hover:bg-blue-700 disabled:opacity-50"
            >
              {loading && <div className="animate-spin rounded-full h-4 w-4 border-b-2 border-white"  />}
              Add Bus
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}