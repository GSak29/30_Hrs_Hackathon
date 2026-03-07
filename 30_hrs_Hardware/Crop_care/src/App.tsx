import { useState } from 'react';
import { BrowserRouter as Router, Routes, Route, Navigate } from 'react-router-dom';
import { AuthProvider, useAuth } from './context/AuthContext';
import { PrivateRoute } from './components/PrivateRoute';
import Navigation from './components/Navigation';
import Login from './pages/Login';
import Dashboard from './pages/Dashboard';
import Analytics from './pages/Analytics';
import MotorControl from './pages/MotorControl';
import Settings from './pages/Settings';
import NotificationDetail from './pages/NotificationDetail';
import { Menu } from 'lucide-react';
import './index.css';

const AppLayout = ({ children }: { children: React.ReactNode }) => {
  const { currentUser, loading } = useAuth();
  const [isNavOpen, setIsNavOpen] = useState(false);

  if (loading) {
    return (
      <div className="app-container" style={{ alignItems: 'center', justifyContent: 'center' }}>
        <h2 className="text-gradient">Initializing System...</h2>
      </div>
    );
  }

  return (
    <div className="app-container">
      {currentUser && (
        <Navigation isOpen={isNavOpen} onClose={() => setIsNavOpen(false)} />
      )}
      <div className="main-wrapper">
        {currentUser && (
          <header className="mobile-header">
            <button className="burger-btn" onClick={() => setIsNavOpen(true)}>
              <Menu size={26} />
            </button>
            <h1 className="header-title">FarmCare</h1>
          </header>
        )}
        <main className="main-content">
          {children}
        </main>
      </div>
    </div>
  );
};

function App() {
  return (
    <AuthProvider>
      <Router>
        <AppLayout>
          <Routes>
            <Route path="/login" element={<Login />} />

            {/* Protected Routes */}
            <Route path="/" element={
              <PrivateRoute>
                <Dashboard />
              </PrivateRoute>
            } />
            <Route path="/analytics" element={
              <PrivateRoute>
                <Analytics />
              </PrivateRoute>
            } />
            <Route path="/motor" element={
              <PrivateRoute>
                <MotorControl />
              </PrivateRoute>
            } />
            <Route path="/settings" element={
              <PrivateRoute>
                <Settings />
              </PrivateRoute>
            } />
            <Route path="/notification/:id" element={
              <PrivateRoute>
                <NotificationDetail />
              </PrivateRoute>
            } />

            <Route path="*" element={<Navigate to="/" replace />} />
          </Routes>
        </AppLayout>
      </Router>
    </AuthProvider>
  );
}

export default App;
