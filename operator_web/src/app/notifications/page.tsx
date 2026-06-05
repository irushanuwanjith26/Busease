'use client';
import { useState } from 'react';
import apiClient from '@/lib/api';
import { Bell, Send } from 'lucide-react';

export default function NotificationsPage() {
  const [title, setTitle] = useState('');
  const [message, setMessage] = useState('');
  const [status, setStatus] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);

  const handleSendNotification = async (e: React.FormEvent) => {
    e.preventDefault();
    try {
      setLoading(true);
      setStatus("Sending...");
      
      // Hit existing backend notification endpoint (multicast)
      const res = await apiClient.post('/notifications/send', {
        title,
        body: message,
        type: 'general',
        topic: 'passengers'
      });

      if (res.data.success) {
        setStatus("Notification sent successfully to passengers!");
        setTitle('');
        setMessage('');
      } else {
        setStatus("Failed to send: " + res.data.message);
      }
    } catch (error: any) {
      console.error('Failed to send push notification', error);
      setStatus("Error sending notification: " + error.message);
    } finally {
      setLoading(false);
    }
  };

  return (
    <div>
      <h1 className="text-3xl font-bold mb-6">Dispatch Push Notifications</h1>
      
      <div className="bg-white rounded-lg shadow p-8 max-w-2xl">
        <h2 className="text-xl font-semibold mb-2 flex items-center gap-2">
          <Bell className="w-5 h-5 text-gray-500" /> Broadcast Alert
        </h2>
        <p className="text-sm text-gray-500 mb-6">
          Send real-time alerts about delays, cancellations, or updates to all passenger mobile devices instantly.
        </p>

        <form onSubmit={handleSendNotification} className="space-y-5">
          <div>
            <label className="block text-sm font-medium mb-1">Notification Title</label>
            <input 
              type="text" 
              className="w-full p-3 border rounded-lg focus:ring-2 focus:ring-blue-500 outline-none" 
              placeholder="e.g., Schedule Delay - Route 100" 
              value={title} 
              onChange={e => setTitle(e.target.value)} 
              required 
            />
          </div>
          <div>
            <label className="block text-sm font-medium mb-1">Message Body</label>
            <textarea 
              className="w-full p-3 border rounded-lg min-h-32 focus:ring-2 focus:ring-blue-500 outline-none" 
              placeholder="Type out the exact details of the alert..." 
              value={message} 
              onChange={e => setMessage(e.target.value)} 
              required 
            />
          </div>

          {status && (
            <div className={`p-3 rounded ${status.includes('success') ? 'bg-green-100 text-green-700' : 'bg-red-100 text-red-700'}`}>
              {status}
            </div>
          )}

          <button 
            type="submit" 
            disabled={loading}
            className="bg-blue-600 text-white px-6 py-3 rounded-lg flex items-center gap-2 hover:bg-blue-700 disabled:opacity-50 transition"
          >
            <Send className="w-4 h-4" /> {loading ? "Broadcasting..." : "Send Alert Now"}
          </button>
        </form>
      </div>
    </div>
  );
}
