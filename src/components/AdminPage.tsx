import React, { useState, useEffect } from 'react';
import { AdminLogin } from './AdminLogin';
import { AdminPortal } from './AdminPortal';
import { dataService } from '../services/dataService';

export const AdminPage: React.FC = () => {
  // null = still checking the saved session
  const [isAuthenticated, setIsAuthenticated] = useState<boolean | null>(null);

  useEffect(() => {
    let active = true;
    dataService.isAdmin().then((ok) => {
      if (active) setIsAuthenticated(ok);
    });
    return () => {
      active = false;
    };
  }, []);

  const handleLogout = async () => {
    await dataService.signOut();
    setIsAuthenticated(false);
  };

  // Expose logout handler globally so AdminPortal can call it
  useEffect(() => {
    (window as any).__biocomAdminLogout = handleLogout;
    return () => {
      delete (window as any).__biocomAdminLogout;
    };
  }, []);

  if (isAuthenticated === null) {
    return (
      <div className="min-h-screen bg-slate-950 flex items-center justify-center text-sm text-slate-400">
        Checking access…
      </div>
    );
  }

  if (!isAuthenticated) {
    return <AdminLogin onSuccess={() => setIsAuthenticated(true)} />;
  }

  return <AdminPortal />;
};
