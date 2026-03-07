import { NavLink } from 'react-router-dom';
import { LayoutDashboard, BarChart3, Droplet, Settings, X, Sprout } from 'lucide-react';
import './Navigation.css';

interface NavigationProps {
    isOpen: boolean;
    onClose: () => void;
}

export default function Navigation({ isOpen, onClose }: NavigationProps) {
    const navItems = [
        { path: '/', icon: <LayoutDashboard size={24} />, label: 'Dashboard' },
        { path: '/analytics', icon: <BarChart3 size={24} />, label: 'Analytics' },
        { path: '/motor', icon: <Droplet size={24} />, label: 'Motor' },
        { path: '/settings', icon: <Settings size={24} />, label: 'Settings' }
    ];

    return (
        <>
            <div className={`overlay ${isOpen ? 'show' : ''}`} onClick={onClose} />
            <nav className={`sidebar glass-panel ${isOpen ? 'open' : ''}`}>
                <div className="nav-header">
                    <div className="brand-container">
                        <Sprout className="logo-icon" size={28} />
                        <span className="logo-text">FarmCare</span>
                    </div>
                    <button className="close-btn" onClick={onClose}>
                        <X size={24} />
                    </button>
                </div>
                <div className="nav-links">
                    {navItems.map((item) => (
                        <NavLink
                            key={item.path}
                            to={item.path}
                            className={({ isActive }) => `nav-item ${isActive ? 'active' : ''}`}
                            onClick={onClose}
                        >
                            <div className="nav-icon">{item.icon}</div>
                            <span className="nav-label">{item.label}</span>
                        </NavLink>
                    ))}
                </div>
            </nav>
        </>
    );
}
