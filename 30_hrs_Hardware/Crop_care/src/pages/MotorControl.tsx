import { useState, useEffect } from 'react';
import { Power, Gauge, Droplets } from 'lucide-react';
import { ref, onValue, set } from 'firebase/database';
import { rtdb } from '../lib/firebase';

export default function MotorControl() {
    const [motorState, setMotorState] = useState({
        mode: 'Awaiting', // Auto or Manual
        manualFlowLevel: 'Idle', // Low, Medium, High
        status: 'OFF' // ON or OFF, derived from backend logs in full integration, mocked for now unless in auto.
    });

    const [pendingFlowLevel, setPendingFlowLevel] = useState<string | null>(null);
    const effectiveFlowLevel = pendingFlowLevel || motorState.manualFlowLevel;

    useEffect(() => {
        // Listen to RTDB for the current control state
        const controlRef = ref(rtdb, 'control');
        const unsubscribe = onValue(controlRef, (snapshot) => {
            const data = snapshot.val();
            if (data) {
                setMotorState(prev => ({
                    ...prev,
                    mode: data.motorMode || 'Awaiting',
                    manualFlowLevel: data.manualFlowLevel || 'Idle'
                }));
            }
        });

        // Also listen to live motor status if available
        const liveStatusRef = ref(rtdb, 'liveData/zone1/motor/status');
        const unsubStatus = onValue(liveStatusRef, (snapshot) => {
            const status = snapshot.val();
            if (status) {
                setMotorState(prev => ({ ...prev, status }));
            }
        });

        return () => {
            unsubscribe();
            unsubStatus();
        };
    }, []);

    const toggleMode = () => {
        const newMode = motorState.mode === 'Auto' ? 'Manual' : 'Auto';
        set(ref(rtdb, 'control/motorMode'), newMode);
        // Force status to update cleanly for UI, full backend handles hardware state
        if (newMode === 'Auto') {
            // Let backend decide
        } else {
            // Default to OFF when switching to manual initially for safety? No user says control flow directly.
        }
    };

    const handleFlowClick = (level: string) => {
        if (motorState.mode !== 'Manual') return;
        setPendingFlowLevel(level);
    };

    const confirmFlowLevel = () => {
        if (!pendingFlowLevel || motorState.mode !== 'Manual') return;
        set(ref(rtdb, 'control/manualFlowLevel'), pendingFlowLevel);
        set(ref(rtdb, 'liveData/zone1/motor/status'), 'ON');
        setPendingFlowLevel(null);
    };

    const cancelFlowLevel = () => {
        setPendingFlowLevel(null);
    };

    const toggleManualPower = () => {
        if (motorState.mode !== 'Manual') return;
        const nextStatus = motorState.status === 'ON' ? 'OFF' : 'ON';
        set(ref(rtdb, 'liveData/zone1/motor/status'), nextStatus);
    }

    return (
        <div className="animate-fade-in" style={{ paddingBottom: '3rem' }}>
            <header style={{ marginBottom: '2rem' }}>
                <h1 className="text-gradient">Motor & Flow Control</h1>
                <p className="text-secondary">Precision management of hardware irrigation systems</p>
            </header>

            {/* Main Motor Status Panel */}
            <div className="glass-panel" style={{ marginBottom: '2rem', border: motorState.status === 'ON' ? '1px solid var(--color-primary-base)' : '' }}>
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '1rem' }}>

                    <div style={{ display: 'flex', alignItems: 'center', gap: '1.5rem' }}>
                        <div style={{
                            padding: '1.25rem',
                            background: motorState.status === 'ON' ? 'rgba(14, 165, 233, 0.15)' : 'rgba(148, 163, 184, 0.15)',
                            borderRadius: '50%',
                            transition: 'all 0.3s ease'
                        }}>
                            <Power size={36} color={motorState.status === 'ON' ? 'var(--color-primary-base)' : 'var(--color-text-muted)'} />
                        </div>
                        <div>
                            <h2 style={{ fontSize: '1.5rem', marginBottom: '0.25rem' }}>Main Irrigation Pump</h2>
                            <div className="text-secondary" style={{ fontSize: '1.1rem' }}>
                                Status: <strong style={{ color: motorState.status === 'ON' ? 'var(--color-primary-base)' : 'var(--color-text-secondary)' }}>{motorState.status}</strong>
                                <span style={{ margin: '0 0.5rem' }}>|</span>
                                Mode: <strong>{motorState.mode}</strong>
                            </div>
                        </div>
                    </div>

                    <div style={{ display: 'flex', gap: '1rem', alignItems: 'center' }}>
                        {motorState.mode === 'Manual' && (
                            <button
                                onClick={toggleManualPower}
                                className={`btn ${motorState.status === 'ON' ? 'btn-secondary' : 'btn-primary'}`}
                                style={{ padding: '0.75rem 1.5rem', fontWeight: 600 }}
                            >
                                Turn {motorState.status === 'ON' ? 'OFF' : 'ON'}
                            </button>
                        )}

                        {/* Mode Switcher */}
                        <div style={{ background: 'rgba(15, 23, 42, 0.05)', borderRadius: '12px', padding: '0.5rem', display: 'flex', gap: '0.25rem' }}>
                            <button
                                onClick={toggleMode}
                                style={{
                                    padding: '0.5rem 1.25rem', border: 'none', borderRadius: '8px', cursor: 'pointer', fontWeight: 600, transition: 'all 0.2s',
                                    background: motorState.mode === 'Auto' ? 'var(--color-primary-base)' : 'transparent',
                                    color: motorState.mode === 'Auto' ? 'white' : 'var(--color-text-secondary)'
                                }}
                            >
                                Auto
                            </button>
                            <button
                                onClick={toggleMode}
                                style={{
                                    padding: '0.5rem 1.25rem', border: 'none', borderRadius: '8px', cursor: 'pointer', fontWeight: 600, transition: 'all 0.2s',
                                    background: motorState.mode === 'Manual' ? 'var(--color-warning-base)' : 'transparent',
                                    color: motorState.mode === 'Manual' ? 'white' : 'var(--color-text-secondary)'
                                }}
                            >
                                Manual
                            </button>
                        </div>
                    </div>
                </div>
            </div>

            {/* Manual Flow Control Settings */}
            <div style={{
                display: 'flex',
                justifyContent: 'space-between',
                alignItems: 'center',
                marginBottom: '1rem',
                opacity: motorState.mode === 'Auto' ? 0.5 : 1,
                flexWrap: 'wrap',
                gap: '1rem'
            }}>
                <h3 style={{ display: 'flex', alignItems: 'center', gap: '0.5rem', margin: 0 }}>
                    <Gauge size={22} className="text-primary" /> Intelligent Valve Control
                </h3>
                {pendingFlowLevel && pendingFlowLevel !== motorState.manualFlowLevel && (
                    <div style={{ display: 'flex', gap: '0.75rem', animation: 'fadeIn 0.2s ease' }}>
                        <button onClick={cancelFlowLevel} className="btn" style={{ padding: '0.5rem 1rem', background: 'transparent', border: '1px solid var(--color-border)', borderRadius: '8px', cursor: 'pointer', color: 'var(--color-text-secondary)' }}>
                            Cancel
                        </button>
                        <button onClick={confirmFlowLevel} className="btn btn-primary" style={{ padding: '0.5rem 1rem', fontWeight: 600 }}>
                            Confirm & Apply
                        </button>
                    </div>
                )}
            </div>

            <div style={{
                display: 'grid',
                gridTemplateColumns: 'repeat(auto-fit, minmax(280px, 1fr))',
                gap: '1.5rem',
                opacity: motorState.mode === 'Auto' ? 0.5 : 1,
                pointerEvents: motorState.mode === 'Auto' ? 'none' : 'auto',
                transition: 'opacity 0.3s ease'
            }}>
                <div
                    onClick={() => handleFlowClick('1')}
                    className="glass-panel"
                    style={{
                        cursor: 'pointer',
                        border: effectiveFlowLevel === '1' ? '2px solid var(--color-primary-base)' : '2px solid transparent',
                        transform: effectiveFlowLevel === '1' ? 'translateY(-4px)' : 'none',
                        transition: 'all 0.2s',
                        boxShadow: effectiveFlowLevel === '1' ? '0 10px 25px -5px rgba(14, 165, 233, 0.2)' : 'none'
                    }}
                >
                    <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '1rem' }}>
                        <h4 style={{ fontSize: '1.25rem', color: 'var(--color-text-primary)' }}>Valve 1</h4>
                        <Droplets size={24} color={effectiveFlowLevel === '1' ? 'var(--color-primary-base)' : 'var(--color-text-muted)'} />
                    </div>
                    <p className="text-secondary" style={{ fontSize: '0.9rem' }}>
                        Primary Valve Control. Activate main irrigation channel for zone 1.
                    </p>
                </div>

                <div
                    onClick={() => handleFlowClick('2')}
                    className="glass-panel"
                    style={{
                        cursor: 'pointer',
                        border: effectiveFlowLevel === '2' ? '2px solid var(--color-warning-base)' : '2px solid transparent',
                        transform: effectiveFlowLevel === '2' ? 'translateY(-4px)' : 'none',
                        transition: 'all 0.2s',
                        boxShadow: effectiveFlowLevel === '2' ? '0 10px 25px -5px rgba(245, 158, 11, 0.2)' : 'none'
                    }}
                >
                    <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '1rem' }}>
                        <h4 style={{ fontSize: '1.25rem', color: 'var(--color-text-primary)' }}>Valve 2</h4>
                        <Gauge size={24} color={effectiveFlowLevel === '2' ? 'var(--color-warning-base)' : 'var(--color-text-muted)'} />
                    </div>
                    <p className="text-secondary" style={{ fontSize: '0.9rem' }}>
                        Secondary Valve Control. Activate auxiliary irrigation channel for precise delivery.
                    </p>
                </div>
            </div>

            {motorState.mode === 'Auto' && (
                <div style={{ marginTop: '2rem', padding: '1rem', background: 'rgba(15, 23, 42, 0.05)', borderRadius: '12px', textAlign: 'center', color: 'var(--color-text-secondary)' }}>
                    System is currently in <strong>Auto Mode</strong>. Hardware intelligence determines motor status and flow speed based on live sensor telemetry and weather forecasts automatically. Switch to Manual Mode to override.
                </div>
            )}
        </div>
    );
}
