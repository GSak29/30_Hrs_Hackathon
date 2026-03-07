import { useEffect, useState } from 'react';
import { useParams, useNavigate } from 'react-router-dom';
import { ArrowLeft, Bell, Clock, CalendarDays } from 'lucide-react';
import { doc, getDoc, updateDoc } from 'firebase/firestore';
import { db } from '../lib/firebase';
import { useAuth } from '../context/AuthContext';

export default function NotificationDetail() {
    const { id } = useParams<{ id: string }>();
    const navigate = useNavigate();
    const { currentUser } = useAuth();
    const [notification, setNotification] = useState<any>(null);
    const [loading, setLoading] = useState(true);

    useEffect(() => {
        const fetchNotification = async () => {
            if (!currentUser || !id) return;
            try {
                const docRef = doc(db, 'users', currentUser.uid, 'notifications', id);
                const docSnap = await getDoc(docRef);

                if (docSnap.exists()) {
                    setNotification(docSnap.data());
                    // Mark as read upon viewing
                    if (!docSnap.data().isRead) {
                        await updateDoc(docRef, { isRead: true });
                    }
                } else {
                    console.log("No such notification!");
                }
            } catch (error) {
                console.error("Error fetching notification", error);
            } finally {
                setLoading(false);
            }
        };

        fetchNotification();
    }, [currentUser, id]);

    if (loading) {
        return <div className="animate-fade-in text-secondary">Loading notification details...</div>;
    }

    if (!notification) {
        return (
            <div className="animate-fade-in flex flex-col items-center">
                <h2 className="text-gradient">Notification Not Found</h2>
                <button onClick={() => navigate('/settings')} className="btn btn-secondary mt-4">Back to Settings</button>
            </div>
        );
    }

    return (
        <div className="animate-fade-in" style={{ paddingBottom: '3rem' }}>
            <button
                onClick={() => navigate('/settings')}
                className="btn btn-secondary"
                style={{ display: 'flex', alignItems: 'center', gap: '0.5rem', marginBottom: '2rem', padding: '0.5rem 1rem' }}
            >
                <ArrowLeft size={18} /> Back to History
            </button>

            <div className="glass-panel">
                <div style={{ display: 'flex', alignItems: 'center', gap: '1rem', marginBottom: '1.5rem', borderBottom: '1px solid var(--color-border)', paddingBottom: '1.5rem' }}>
                    <div style={{ padding: '1rem', background: 'rgba(14, 165, 233, 0.15)', borderRadius: '50%' }}>
                        <Bell size={32} color="var(--color-primary-base)" />
                    </div>
                    <div>
                        <h1 style={{ fontSize: '1.5rem', color: 'var(--color-text-primary)' }}>Hardware Alert</h1>
                        <div style={{ display: 'flex', gap: '1.5rem', marginTop: '0.5rem', color: 'var(--color-text-secondary)', fontSize: '0.9rem' }}>
                            <span style={{ display: 'flex', alignItems: 'center', gap: '0.25rem' }}><CalendarDays size={14} /> {notification.date}</span>
                            <span style={{ display: 'flex', alignItems: 'center', gap: '0.25rem' }}><Clock size={14} /> {notification.time}</span>
                        </div>
                    </div>
                </div>

                <div style={{ padding: '1rem 0' }}>
                    <p style={{ fontSize: '1.1rem', color: 'var(--color-text-primary)', lineHeight: 1.6 }}>
                        {notification.message}
                    </p>
                </div>

                {notification.metadata && (
                    <div style={{ marginTop: '2rem', padding: '1.5rem', background: 'rgba(15, 23, 42, 0.05)', borderRadius: '12px' }}>
                        <h3 style={{ marginBottom: '1rem', fontSize: '1rem', color: 'var(--color-text-secondary)' }}>Diagnostic Metadata</h3>
                        <pre style={{ fontSize: '0.85rem', color: 'var(--color-text-primary)', whiteSpace: 'pre-wrap' }}>
                            {JSON.stringify(notification.metadata, null, 2)}
                        </pre>
                    </div>
                )}
            </div>
        </div>
    );
}
