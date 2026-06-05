'use client';
import { useEffect, useState } from 'react';
import Link from 'next/link';
import { usePathname, useRouter } from 'next/navigation';
import {
  BarChart3,
  Bus,
  Calendar,
  CreditCard,
  Route,
  Users,
  Bell,
  Settings,
  LogOut,
  Menu,
  X,
  Home,
  MapPin,
  Ticket,
  TrendingUp
} from 'lucide-react';
import Cookies from 'js-cookie';
import Image from 'next/image';
import { auth, db } from '@/lib/firebase';
import { onAuthStateChanged, signOut } from 'firebase/auth';
import { doc, getDoc } from 'firebase/firestore';

const menuItems = [
  {
    icon: Home,
    label: 'Dashboard',
    href: '/',
  },
  {
    icon: Bus,
    label: 'Buses',
    href: '/buses',
  },
  {
    icon: MapPin,
    label: 'Routes ',
    href: '/routes',
  },
  {
    icon: Calendar,
    label: 'Schedules',
    href: '/schedules',
  },
  {
    icon: Ticket,
    label: 'Bookings',
    href: '/bookings',
  },
  {
    icon: CreditCard,
    label: 'Payments',
    href: '/payments',
  },
  {
    icon: Bell,
    label: 'Notifications',
    href: '/notifications',
  },
];

interface SidebarProps {
  children?: React.ReactNode;
}

export default function Sidebar({ children }: SidebarProps) {
  const [isCollapsed, setIsCollapsed] = useState(false);
  const [isMobileOpen, setIsMobileOpen] = useState(false);
  const [isVerifying, setIsVerifying] = useState(true);
  const pathname = usePathname();
  const router = useRouter();

  useEffect(() => {
    const unsubscribe = onAuthStateChanged(auth, async (user) => {
      // Don't run auth check on login page
      if (pathname === '/login') {
        setIsVerifying(false);
        return;
      }

      if (!user) {
        router.push('/login');
        setIsVerifying(false);
        return;
      }

      try {
        const userDoc = await getDoc(doc(db, 'users', user.uid));
        const userData = userDoc.data();

        if (!userDoc.exists() || userData?.role !== 'operator') {
          await signOut(auth);
          Cookies.remove('token');
          router.push('/login');
          return;
        }
      } catch (error) {
        console.error("Error verifying user role:", error);
        // On error, better to be safe and sign out
        await signOut(auth);
        Cookies.remove('token');
        router.push('/login');
      } finally {
        setIsVerifying(false);
      }
    });

    return () => unsubscribe();
  }, [pathname, router]);

  // Hide sidebar on login page
  if (pathname === '/login') {
    return <div className="min-h-screen">{children}</div>;
  }

  // Show loading state while verifying auth/role
  if (isVerifying) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-gray-50">
        <div className="flex flex-col items-center gap-4">
          <div className="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600"></div>
          <p className="text-gray-500 font-medium">Verifying access...</p>
        </div>
      </div>
    );
  }

  const handleLogout = async () => {
    try {
      await signOut(auth);
      Cookies.remove('token');
      router.push('/login');
    } catch (error) {
      console.error("Logout error:", error);
      // Fallback
      Cookies.remove('token');
      router.push('/login');
    }
  };

  const SidebarContent = () => (
    <div className="flex flex-col h-full">
      {/* Logo */}
      <div className="flex items-center gap-3 px-6 py-4 border-b border-gray-200">
        <div className="flex items-center justify-center w-8 h-8 bg-blue-600 rounded-lg">

        </div>
        {!isCollapsed && (
          <div>
            <h1 className="text-xl font-bold text-gray-900">BusEase</h1>
            <p className="text-xs text-gray-500">Operator Portal</p>
          </div>
        )}
      </div>

      {/* Navigation */}
      <nav className="flex-1 px-4 py-6 space-y-2 overflow-y-auto">
        {menuItems.map((item) => {
          const isActive = pathname === item.href || (pathname.startsWith(item.href) && item.href !== '/');
          const Icon = item.icon;

          return (
            <Link
              key={item.href}
              href={item.href}
              onClick={() => setIsMobileOpen(false)}
              className={`
                flex items-center gap-3 px-3 py-3 rounded-lg transition-all duration-200 group
                ${isActive
                  ? 'bg-blue-50 text-blue-700 shadow-sm border border-blue-200'
                  : 'text-gray-600 hover:bg-gray-50 hover:text-gray-900'
                }
              `}
            >
              <Icon className={`w-5 h-5 shrink-0 ${isActive ? 'text-blue-600' : ''}`} />
              {!isCollapsed && (
                <div className="flex-1 min-w-0">
                  <p className="font-medium truncate">{item.label}</p>
                </div>
              )}
              {!isCollapsed && isActive && (
                <div className="w-2 h-2 bg-blue-600 rounded-full"></div>
              )}
            </Link>
          );
        })}
      </nav>

      {/* Bottom Actions */}
      <div className="px-4 py-4 border-t border-gray-200 space-y-2">
        <button
          onClick={handleLogout}
          className="flex items-center gap-3 px-3 py-2 w-full text-red-600 rounded-lg hover:bg-red-50 transition-colors"
        >
          <LogOut className="w-5 h-5" />
          {!isCollapsed && <span>Logout</span>}
        </button>
      </div>
    </div>
  );

  // If no children provided, just return the sidebar (backward compatibility)
  if (!children) {
    return (
      <div className="flex h-screen bg-gray-50">
        <div
          className={`
            hidden md:flex flex-col bg-white border-r border-gray-200 transition-all duration-300
            ${isCollapsed ? 'w-20' : 'w-72'}
          `}
        >
          <SidebarContent />
        </div>
      </div>
    );
  }

  return (
    <div className="flex h-screen bg-gray-50">
      {/* Desktop Sidebar */}
      <div
        className={`
          hidden md:flex flex-col bg-white border-r border-gray-200 transition-all duration-300
          ${isCollapsed ? 'w-20' : 'w-72'}
        `}
      >
        <SidebarContent />
      </div>

      {/* Mobile Sidebar Overlay */}
      {isMobileOpen && (
        <div className="fixed inset-0 bg-black/50  z-50 md:hidden">
          <div className="fixed inset-y-0 left-0 w-72 bg-white">
            <SidebarContent />
          </div>
        </div>
      )}

      {/* Main Content */}
      <div className="flex-1 flex flex-col min-h-0">
        {/* Top Bar */}
        <header className="flex items-center justify-between px-6 py-4 bg-white border-b border-gray-200">
          <div className="flex items-center gap-4">
            {/* Mobile Menu Button */}
            <button
              onClick={() => setIsMobileOpen(true)}
              className="p-2 text-gray-500 rounded-lg hover:bg-gray-100 md:hidden"
            >
              <Menu className="w-5 h-5" />
            </button>

            {/* Desktop Collapse Button */}
            <button
              onClick={() => setIsCollapsed(!isCollapsed)}
              className="hidden md:flex p-2 text-gray-500 rounded-lg hover:bg-gray-100"
            >
              {isCollapsed ? <Menu className="w-5 h-5" /> : <X className="w-5 h-5" />}
            </button>

            {/* Page Title */}
            <div>
              <h2 className="text-lg font-semibold text-gray-900">
                {menuItems.find(item => item.href === pathname)?.label || 'Dashboard'}
              </h2>

            </div>
          </div>

          {/* User Profile */}
          <div className="flex items-center gap-3">

            <button className="p-2 text-gray-400 hover:text-gray-600">
              <Bell className="w-5 h-5" />
            </button>
          </div>
        </header>

        {/* Page Content */}
        <main className="flex-1 overflow-auto">
          <div className="px-6 py-6">
            {children}
          </div>
        </main>
      </div>

      {/* Mobile Close Button */}
      {isMobileOpen && (
        <button
          onClick={() => setIsMobileOpen(false)}
          className="fixed top-4 right-4 z-50 p-2 bg-white rounded-lg shadow-lg md:hidden"
        >
          <X className="w-5 h-5" />
        </button>
      )}
    </div>
  );
}
