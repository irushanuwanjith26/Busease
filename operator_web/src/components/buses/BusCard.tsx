import { availableAmenities, Bus as BusType } from "@/app/buses/page";
import { Bus, Edit, Trash2 } from "lucide-react";

 
 export default function BusCard({ bus, onUpdate }: { bus: BusType; onUpdate: () => void }) {
  return (
    <div className="bg-white rounded-lg border border-gray-200 p-6 hover:shadow-md transition-shadow">
      <div className="flex items-start justify-between mb-4">
        <div className="flex items-center gap-3">
          <div className={`p-2 rounded-lg ${bus.isActive ? 'bg-green-100' : 'bg-red-100'}`}>
            <Bus className={`w-5 h-5 ${bus.isActive ? 'text-green-600' : 'text-red-600'}`} />
          </div>
          <div>
            <h3 className="font-semibold text-gray-900">{bus.busNumber}</h3>
            <p className="text-sm text-gray-500">{bus.busType}</p>
          </div>
        </div>
    
      </div>

      <div className="space-y-3">
        <div className="flex items-center justify-between text-sm">
          <span className="text-gray-600">Total Seats:</span>
          <span className="font-medium">{bus.totalSeats}</span>
        </div>
        
        <div className="flex items-center justify-between text-sm">
          <span className="text-gray-600">Status:</span>
          <span className={`px-2 py-1 rounded-full text-xs font-medium ${
            bus.isActive 
              ? 'bg-green-100 text-green-800' 
              : 'bg-red-100 text-red-800'
          }`}>
            {bus.isActive ? 'Active' : 'Inactive'}
          </span>
        </div>

        {bus.amenities && bus.amenities.length > 0 && (
          <div>
            <p className="text-sm text-gray-600 mb-2">Amenities:</p>
            <div className="flex flex-wrap gap-1">
              {bus.amenities.slice(0, 3).map((amenity) => {
                const amenityData = availableAmenities.find(a => a.name === amenity);
                return (
                  <div key={amenity} className="flex items-center gap-1 bg-blue-50 text-blue-700 px-2 py-1 rounded text-xs">
                    {amenityData && <amenityData.icon className="w-3 h-3" />}
                    {amenity}
                  </div>
                );
              })}
              {bus.amenities.length > 3 && (
                <span className="text-xs text-gray-500 px-2 py-1">
                  +{bus.amenities.length - 3} more
                </span>
              )}
            </div>
          </div>
        )}
      </div>
    </div>
  );
}