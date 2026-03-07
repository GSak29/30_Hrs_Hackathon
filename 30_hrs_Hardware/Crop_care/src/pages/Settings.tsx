import { useState, useEffect } from 'react';
import { User, LogOut, Bell, ChevronRight, ChevronDown, CheckCircle2, X, Trash2 } from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { auth, db } from '../lib/firebase';
import { signOut } from 'firebase/auth';
import { useNavigate } from 'react-router-dom';
import { collection, query, orderBy, onSnapshot, doc, updateDoc, writeBatch } from 'firebase/firestore';

export default function Settings() {
    const { currentUser } = useAuth();
    const navigate = useNavigate();
    const [notifications, setNotifications] = useState<any[]>([]);
    const [activeTab, setActiveTab] = useState<'unread' | 'read'>('unread');
    const [expandedId, setExpandedId] = useState<string | null>(null);
    const [selectedIds, setSelectedIds] = useState<Set<string>>(new Set());

    useEffect(() => {
        if (!currentUser) return;

        // Listen to global Firestore notifications collection
        const q = query(
            collection(db, 'notifications'),
            orderBy('timestamp', 'desc')
        );

        const unsubscribe = onSnapshot(q, (snapshot) => {
            const notifs: any[] = [];
            snapshot.forEach((doc) => {
                notifs.push({ id: doc.id, ...doc.data() });
            });
            setNotifications(notifs);
        });

        return () => unsubscribe();
    }, [currentUser]);

    const handleLogout = async () => {
        try {
            await signOut(auth);
            navigate('/login');
        } catch (error) {
            console.error('Error signing out', error);
        }
    };

    const markAsRead = async (e: React.MouseEvent, notifId: string) => {
        e.stopPropagation(); // prevent collapsing the card
        if (!currentUser) return;
        try {
            const notifRef = doc(db, 'notifications', notifId);
            await updateDoc(notifRef, {
                isRead: true,
                read: true
            });
            setExpandedId(null);
        } catch (error) {
            console.error('Error marking as read:', error);
        }
    };

    const toggleExpand = (id: string) => {
        setExpandedId(expandedId === id ? null : id);
    };

    const toggleSelection = (e: React.MouseEvent | React.ChangeEvent<HTMLInputElement>, id: string) => {
        e.stopPropagation();
        const newSelected = new Set(selectedIds);
        if (newSelected.has(id)) {
            newSelected.delete(id);
        } else {
            newSelected.add(id);
        }
        setSelectedIds(newSelected);
    };

    const toggleSelectAll = () => {
        if (selectedIds.size === filteredNotifications.length) {
            setSelectedIds(new Set());
        } else {
            setSelectedIds(new Set(filteredNotifications.map(n => n.id)));
        }
    };

    const deleteSelected = async () => {
        if (selectedIds.size === 0 || !currentUser) return;

        try {
            const batch = writeBatch(db);
            selectedIds.forEach(id => {
                const notifRef = doc(db, 'notifications', id);
                batch.delete(notifRef);
            });
            await batch.commit();
            setSelectedIds(new Set());
            setExpandedId(null);
        } catch (error) {
            console.error('Error deleting notifications:', error);
        }
    };

    const filteredNotifications = notifications.filter(n =>
        activeTab === 'unread' ? !n.isRead : n.isRead
    );

    return (
        <div className="animate-fade-in" style={{ paddingBottom: '3rem' }}>
            <header style={{ marginBottom: '2rem' }}>
                <h1 className="text-gradient">Settings & History</h1>
                <p className="text-secondary">Manage your farm account and system alerts</p>
            </header>

            {/* Profile Section */}
            <div className="glass-panel" style={{ marginBottom: '2rem', display: 'flex', alignItems: 'center', gap: '1rem' }}>
                <div style={{ padding: '1rem', background: 'rgba(59, 130, 246, 0.1)', borderRadius: '50%' }}>
                    <User size={32} color="var(--color-secondary-base)" />
                </div>
                <div style={{ flex: 1 }}>
                    <h2 style={{ fontSize: '1.25rem' }}>Farmer Profile</h2>
                    <div className="text-secondary">{currentUser?.email || 'farmer@example.com'}</div>
                </div>
                <button onClick={handleLogout} className="btn btn-secondary" style={{ padding: '0.5rem', borderRadius: '50%' }}>
                    <LogOut size={20} className="text-danger" />
                </button>
            </div>

            {/* Notification History */}
            <h3 style={{ marginBottom: '1rem', display: 'flex', alignItems: 'center', gap: '0.5rem' }}>
                <Bell size={20} className="text-primary" /> Hardware Notification History
            </h3>

            {/* Tabs */}
            <div style={{ display: 'flex', gap: '1rem', marginBottom: '1.5rem', borderBottom: '1px solid var(--color-border)', justifyContent: 'space-between', alignItems: 'flex-end' }}>
                <div style={{ display: 'flex', gap: '1rem' }}>
                    <button
                        onClick={() => { setActiveTab('unread'); setExpandedId(null); setSelectedIds(new Set()); }}
                        style={{
                            padding: '0.5rem 1rem',
                            background: 'none',
                            border: 'none',
                            borderBottom: activeTab === 'unread' ? '2px solid var(--color-primary-base)' : '2px solid transparent',
                            color: activeTab === 'unread' ? 'var(--color-primary-base)' : 'var(--color-text-secondary)',
                            fontWeight: activeTab === 'unread' ? 600 : 400,
                            cursor: 'pointer'
                        }}>
                        Unread ({notifications.filter(n => !n.isRead).length})
                    </button>
                    <button
                        onClick={() => { setActiveTab('read'); setExpandedId(null); setSelectedIds(new Set()); }}
                        style={{
                            padding: '0.5rem 1rem',
                            background: 'none',
                            border: 'none',
                            borderBottom: activeTab === 'read' ? '2px solid var(--color-primary-base)' : '2px solid transparent',
                            color: activeTab === 'read' ? 'var(--color-primary-base)' : 'var(--color-text-secondary)',
                            fontWeight: activeTab === 'read' ? 600 : 400,
                            cursor: 'pointer'
                        }}>
                        Read ({notifications.filter(n => n.isRead).length})
                    </button>
                </div>
                {activeTab === 'read' && filteredNotifications.length > 0 && (
                    <div style={{ display: 'flex', gap: '1rem', paddingBottom: '0.5rem' }}>
                        <label onClick={(e) => e.stopPropagation()} style={{ display: 'flex', alignItems: 'center', gap: '0.5rem', cursor: 'pointer', color: 'var(--color-text-secondary)', fontSize: '0.9rem' }}>
                            <input
                                type="checkbox"
                                checked={selectedIds.size === filteredNotifications.length && filteredNotifications.length > 0}
                                onChange={toggleSelectAll}
                                style={{ width: '1.1rem', height: '1.1rem', cursor: 'pointer' }}
                            />
                            Select All
                        </label>
                        <button
                            onClick={deleteSelected}
                            disabled={selectedIds.size === 0}
                            className="btn"
                            style={{
                                padding: '0.25rem 0.75rem',
                                display: 'flex',
                                alignItems: 'center',
                                gap: '0.5rem',
                                opacity: selectedIds.size === 0 ? 0.5 : 1,
                                color: 'var(--color-danger-base)',
                                background: 'rgba(239, 68, 68, 0.1)',
                                border: '1px solid rgba(239, 68, 68, 0.2)',
                                borderRadius: '8px',
                                fontSize: '0.9rem',
                                cursor: selectedIds.size === 0 ? 'not-allowed' : 'pointer',
                                transition: 'all 0.2s ease'
                            }}
                        >
                            <Trash2 size={16} /> Delete
                        </button>
                    </div>
                )}
            </div>

            <div style={{ display: 'flex', flexDirection: 'column', gap: '1rem' }}>
                {filteredNotifications.length === 0 ? (
                    <div className="glass-panel text-center text-secondary py-8">
                        No {activeTab} notifications.
                    </div>
                ) : (
                    filteredNotifications.map((notif) => {
                        const isExpanded = expandedId === notif.id;
                        return (
                            <div
                                key={notif.id}
                                className="glass-panel"
                                style={{
                                    display: 'flex',
                                    flexDirection: 'column',
                                    padding: '1.25rem 1.5rem',
                                    cursor: 'pointer',
                                    borderLeft: notif.isRead ? '4px solid var(--color-border)' : '4px solid var(--color-primary-base)',
                                    background: notif.isRead ? 'var(--color-surface)' : 'rgba(14, 165, 233, 0.05)',
                                    transition: 'all 0.2s ease'
                                }}
                                onClick={() => toggleExpand(notif.id)}
                            >
                                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', gap: '1rem' }}>
                                    {activeTab === 'read' && (
                                        <div
                                            onClick={(e) => e.stopPropagation()}
                                            style={{ display: 'flex', alignItems: 'center', paddingTop: '0.2rem' }}
                                        >
                                            <input
                                                type="checkbox"
                                                checked={selectedIds.has(notif.id)}
                                                onChange={(e) => toggleSelection(e, notif.id)}
                                                style={{ width: '1.2rem', height: '1.2rem', cursor: 'pointer' }}
                                            />
                                        </div>
                                    )}
                                    <div style={{ flex: 1 }}>
                                        <div style={{ display: 'flex', alignItems: 'center', gap: '0.75rem', marginBottom: '0.5rem' }}>
                                            <span style={{
                                                fontSize: '0.75rem',
                                                fontWeight: 600,
                                                padding: '0.2rem 0.5rem',
                                                borderRadius: '4px',
                                                background: notif.isRead ? 'rgba(148, 163, 184, 0.1)' : 'rgba(14, 165, 233, 0.1)',
                                                color: notif.isRead ? 'var(--color-text-muted)' : 'var(--color-primary-base)'
                                            }}>
                                                {notif.isRead ? 'Read' : 'New'}
                                            </span>
                                            <strong style={{ color: 'var(--color-text-primary)' }}>{notif.title}</strong>
                                            <span className="text-secondary" style={{ fontSize: '0.85rem', marginLeft: 'auto' }}>
                                                {notif.date} at {notif.time}
                                            </span>
                                        </div>
                                        <div style={{
                                            fontSize: '1.05rem',
                                            color: 'var(--color-text-secondary)',
                                            whiteSpace: isExpanded ? 'normal' : 'nowrap',
                                            overflow: 'hidden',
                                            textOverflow: isExpanded ? 'clip' : 'ellipsis',
                                            paddingRight: '1rem'
                                        }}>
                                            {notif.message}
                                        </div>
                                    </div>
                                    <div style={{ paddingLeft: '0.5rem', paddingTop: '0.25rem' }}>
                                        {isExpanded ? <ChevronDown size={20} className="text-muted" /> : <ChevronRight size={20} className="text-muted" />}
                                    </div>
                                </div>

                                {/* Expanded Content Actions */}
                                {isExpanded && (
                                    <div style={{
                                        marginTop: '1.5rem',
                                        paddingTop: '1rem',
                                        borderTop: '1px solid var(--color-border)',
                                        display: 'flex',
                                        gap: '1rem',
                                        justifyContent: 'flex-end'
                                    }}>
                                        <button
                                            onClick={(e) => { e.stopPropagation(); toggleExpand(notif.id); }}
                                            className="btn btn-secondary"
                                            style={{ display: 'flex', alignItems: 'center', gap: '0.5rem', padding: '0.5rem 1rem' }}
                                        >
                                            <X size={16} /> Close
                                        </button>

                                        {!notif.isRead && (
                                            <button
                                                onClick={(e) => markAsRead(e, notif.id)}
                                                className="btn btn-primary"
                                                style={{ display: 'flex', alignItems: 'center', gap: '0.5rem', padding: '0.5rem 1rem' }}
                                            >
                                                <CheckCircle2 size={16} /> Mark as Read
                                            </button>
                                        )}
                                    </div>
                                )}
                            </div>
                        );
                    })
                )}
            </div>
        </div>
    );
}
