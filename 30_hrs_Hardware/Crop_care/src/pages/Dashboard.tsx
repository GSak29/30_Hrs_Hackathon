import { useState, useEffect } from 'react';
import { Droplets, CloudRain, MapPin, Activity, AlertTriangle, CheckCircle, Power, Waves } from 'lucide-react';
import { ref, onValue, set } from 'firebase/database';
import { rtdb } from '../lib/firebase';

export default function Dashboard() {
    const [sensorData, setSensorData] = useState({
        moisture1: 0,
        moisture2: 0,
        rainDetection: 'No Rain',
        location: 'Loading...',
    });

    const [weatherData, setWeatherData] = useState({
        temp: 0,
        humidity: 0,
        rainProb: 0,
        windSpeed: 0
    });

    const [decision, setDecision] = useState({
        status: 'OK',
        message: 'Awaiting sensor telemetry...',
    });

    const [systemData, setSystemData] = useState({
        waterUsed: 0,
        motorStatus: 'OFF',
        motorMode: 'Awaiting',
        flowLevel: 'Idle'
    });

    useEffect(() => {
        // Fetch User's Geolocation and save to Firebase
        if ('geolocation' in navigator) {
            navigator.geolocation.getCurrentPosition(
                (position) => {
                    const { latitude, longitude } = position.coords;
                    set(ref(rtdb, 'config/location'), {
                        lat: latitude,
                        lon: longitude,
                        updatedAt: Date.now()
                    }).catch(err => console.error("Error saving GPS to RTDB:", err));
                },
                (error) => {
                    console.error("Geolocation fetch error:", error.message);
                },
                { enableHighAccuracy: true, timeout: 10000, maximumAge: 0 }
            );
        }

        // Listen to Live IoT Node from Node.js backend
        const liveDataRef = ref(rtdb, 'liveData/zone1');
        const unsubscribeLive = onValue(liveDataRef, (snapshot) => {
            const data = snapshot.val();
            if (data) {
                if (data.sensors) {
                    setSensorData({
                        moisture1: data.sensors.moisture1 || 0,
                        moisture2: data.sensors.moisture2 || 0,
                        rainDetection: data.sensors.rainDetection || 'No Rain',
                        location: data.sensors.location || 'Erode Zone 1'
                    });
                }
                if (data.weather) {
                    setWeatherData({
                        temp: Math.round(data.weather.temp),
                        humidity: data.weather.humidity,
                        rainProb: data.weather.rainProb,
                        windSpeed: Math.round(data.weather.windSpeed)
                    });
                }
                if (data.decision) {
                    setDecision({
                        status: data.decision.status,
                        message: data.decision.message
                    });
                }
                if (data.motor) {
                    setSystemData(prev => ({ ...prev, motorStatus: data.motor.status || 'OFF', waterUsed: data.motor.dailyWaterUsed || 0 }));
                }
            }
        });

        // Listen to Control Overrides
        const controlRef = ref(rtdb, 'control');
        const unsubscribeControl = onValue(controlRef, (snapshot) => {
            const data = snapshot.val();
            if (data) {
                setSystemData(prev => ({
                    ...prev,
                    motorMode: data.motorMode || 'Awaiting',
                    flowLevel: data.manualFlowLevel || 'Idle'
                }));
            }
        });

        // Cleanup listener on unmount
        return () => {
            unsubscribeLive();
            unsubscribeControl();
        };
    }, []);

    return (
        <div className="animate-fade-in" style={{ paddingBottom: '2rem' }}>
            <header style={{ marginBottom: '2rem' }}>
                <h1 className="text-gradient">Smart Dashboard</h1>
                <p className="text-secondary">Real-time monitoring & intelligent decisions</p>
            </header>

            {/* AI Decision Panel */}
            <div
                className="glass-panel"
                style={{
                    marginBottom: '2rem',
                    background: decision.status === 'IRRIGATION_REQUIRED'
                        ? 'linear-gradient(135deg, rgba(239, 68, 68, 0.1), rgba(245, 158, 11, 0.1))'
                        : decision.status === 'DELAYED_RAIN'
                            ? 'linear-gradient(135deg, rgba(59, 130, 246, 0.1), rgba(14, 165, 233, 0.1))'
                            : 'linear-gradient(135deg, rgba(16, 185, 129, 0.1), rgba(52, 211, 153, 0.1))',
                    borderLeft: `4px solid ${decision.status === 'IRRIGATION_REQUIRED' ? 'var(--color-warning-base)'
                        : decision.status === 'DELAYED_RAIN' ? 'var(--color-secondary-base)'
                            : 'var(--color-primary-base)'
                        } `
                }}
            >
                <div style={{ display: 'flex', alignItems: 'flex-start', gap: '1rem' }}>
                    <div style={{ marginTop: '0.25rem' }}>
                        {decision.status === 'IRRIGATION_REQUIRED' ? <AlertTriangle color="var(--color-warning-base)" size={32} />
                            : decision.status === 'DELAYED_RAIN' ? <CloudRain color="var(--color-secondary-base)" size={32} />
                                : <CheckCircle color="var(--color-primary-base)" size={32} />}
                    </div>
                    <div>
                        <h2 style={{ fontSize: '1.25rem', marginBottom: '0.5rem' }}>
                            {decision.status === 'IRRIGATION_REQUIRED' ? 'Irrigation Required'
                                : decision.status === 'DELAYED_RAIN' ? 'Rain Expected - Delayed'
                                    : 'Optimal Conditions'}
                        </h2>
                        <p className="text-secondary">{decision.message}</p>
                    </div>
                </div>
            </div>

            {/* Live Sensor Data Panel */}
            <h3 style={{ marginBottom: '1rem', display: 'flex', alignItems: 'center', gap: '0.5rem' }}>
                <Activity size={20} className="text-primary" /> Live Telemetry
            </h3>
            <div style={{
                display: 'grid',
                gridTemplateColumns: 'repeat(auto-fit, minmax(240px, 1fr))',
                gap: '1.5rem',
                marginBottom: '2rem'
            }}>
                {/* Soil Card */}
                <div className="glass-panel">
                    <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '1rem' }}>
                        <span className="text-secondary" style={{ fontWeight: 500 }}>Soil Status</span>
                        <MapPin size={18} className="text-muted" />
                    </div>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '1rem', marginBottom: '0.75rem' }}>
                        <div style={{ padding: '0.75rem', background: 'rgba(59, 130, 246, 0.1)', borderRadius: '12px' }}>
                            <Droplets size={24} color="var(--color-secondary-base)" />
                        </div>
                        <div>
                            <div style={{ fontSize: '1.5rem', fontWeight: 700, fontFamily: 'var(--font-heading)' }}>{sensorData.moisture1}%</div>
                            <div className="text-secondary" style={{ fontSize: '0.875rem' }}>Moisture 1</div>
                        </div>
                    </div>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '1rem' }}>
                        <div style={{ padding: '0.75rem', background: 'rgba(59, 130, 246, 0.1)', borderRadius: '12px' }}>
                            <Droplets size={24} color="var(--color-secondary-base)" />
                        </div>
                        <div>
                            <div style={{ fontSize: '1.5rem', fontWeight: 700, fontFamily: 'var(--font-heading)' }}>{sensorData.moisture2}%</div>
                            <div className="text-secondary" style={{ fontSize: '0.875rem' }}>Moisture 2</div>
                        </div>
                    </div>
                    <div style={{ marginTop: '1rem', paddingTop: '1rem', borderTop: '1px solid var(--color-border)', fontSize: '0.8rem', color: 'var(--color-text-muted)' }}>
                        📍 {sensorData.location}
                    </div>
                </div>

                {/* Ambient Status Card */}
                <div className="glass-panel">
                    <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '1rem' }}>
                        <span className="text-secondary" style={{ fontWeight: 500 }}>Ambient Atmospheric</span>
                        <CloudRain size={18} className="text-muted" />
                    </div>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '1rem', marginBottom: '0.75rem' }}>
                        <div style={{ padding: '0.75rem', background: 'rgba(59, 130, 246, 0.1)', borderRadius: '12px' }}>
                            <CloudRain color="var(--color-secondary-base)" size={32} />
                        </div>
                        <div>
                            <div style={{ fontSize: '1.5rem', fontWeight: 700, fontFamily: 'var(--font-heading)' }}>{sensorData.rainDetection}</div>
                            <div className="text-secondary" style={{ fontSize: '0.875rem' }}>Rain Detection</div>
                        </div>
                    </div>
                </div>

                {/* Weather Card */}
                <div className="glass-panel">
                    <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '1rem' }}>
                        <span className="text-secondary" style={{ fontWeight: 500 }}>Weather Forecast</span>
                        <CloudRain size={18} className="text-muted" />
                    </div>
                    <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '1rem' }}>
                        <div>
                            <div style={{ fontSize: '1.5rem', fontWeight: 700, fontFamily: 'var(--font-heading)' }}>{weatherData.temp}°C</div>
                            <div className="text-secondary" style={{ fontSize: '0.875rem' }}>Air Temp</div>
                        </div>
                        <div>
                            <div style={{ fontSize: '1.5rem', fontWeight: 700, fontFamily: 'var(--font-heading)' }}>{weatherData.humidity}%</div>
                            <div className="text-secondary" style={{ fontSize: '0.875rem' }}>Humidity</div>
                        </div>
                        <div>
                            <div style={{ fontSize: '1.25rem', fontWeight: 700, fontFamily: 'var(--font-heading)' }}>{weatherData.rainProb}%</div>
                            <div className="text-secondary" style={{ fontSize: '0.875rem' }}>Rain Prob</div>
                        </div>
                        <div>
                            <div style={{ fontSize: '1.25rem', fontWeight: 700, fontFamily: 'var(--font-heading)' }}>{weatherData.windSpeed}</div>
                            <div className="text-secondary" style={{ fontSize: '0.875rem' }}>km/h Wind</div>
                        </div>
                    </div>
                </div>
            </div>

            {/* Detailed System Status */}
            <h3 style={{ marginBottom: '1rem', display: 'flex', alignItems: 'center', gap: '0.5rem' }}>
                <Waves size={20} className="text-primary" /> Live System Status
            </h3>
            <div style={{
                display: 'grid',
                gridTemplateColumns: 'repeat(auto-fit, minmax(180px, 1fr))',
                gap: '1rem'
            }}>
                <div className="glass-panel" style={{ padding: '1.25rem', textAlign: 'center', border: systemData.motorStatus === 'ON' ? '1px solid var(--color-primary-base)' : '' }}>
                    <div className="text-secondary" style={{ fontSize: '0.875rem', marginBottom: '0.5rem', display: 'flex', justifyContent: 'center', alignItems: 'center', gap: '0.5rem' }}>
                        <Power size={16} color={systemData.motorStatus === 'ON' ? 'var(--color-primary-base)' : 'var(--color-text-muted)'} />
                        Motor Status
                    </div>
                    <div style={{ fontSize: '1.5rem', fontWeight: 700, fontFamily: 'var(--font-heading)', color: systemData.motorStatus === 'ON' ? 'var(--color-primary-base)' : 'var(--color-text-primary)' }}>
                        {systemData.motorStatus}
                    </div>
                </div>

                <div className="glass-panel" style={{ padding: '1.25rem', textAlign: 'center' }}>
                    <div className="text-secondary" style={{ fontSize: '0.875rem', marginBottom: '0.5rem', display: 'flex', justifyContent: 'center', alignItems: 'center', gap: '0.5rem' }}>
                        Motor Mode
                    </div>
                    <div style={{ fontSize: '1.25rem', fontWeight: 600, fontFamily: 'var(--font-heading)', color: 'var(--color-text-primary)' }}>
                        {systemData.motorMode} Mode
                    </div>
                </div>

                <div className="glass-panel" style={{ padding: '1.25rem', textAlign: 'center' }}>
                    <div className="text-secondary" style={{ fontSize: '0.875rem', marginBottom: '0.5rem', display: 'flex', justifyContent: 'center', alignItems: 'center', gap: '0.5rem' }}>
                        Water Flow Status
                    </div>
                    <div style={{ fontSize: '1.25rem', fontWeight: 600, fontFamily: 'var(--font-heading)', color: systemData.motorStatus === 'ON' ? 'var(--color-primary-hover)' : 'var(--color-text-muted)' }}>
                        {systemData.motorStatus === 'ON' ? systemData.flowLevel : 'Idle'}
                    </div>
                </div>

                <div className="glass-panel" style={{ padding: '1.25rem', textAlign: 'center' }}>
                    <div className="text-secondary" style={{ fontSize: '0.875rem', marginBottom: '0.5rem' }}>Water Flowed Today</div>
                    <div className="text-gradient-blue" style={{ fontSize: '1.5rem', fontWeight: 700, fontFamily: 'var(--font-heading)' }}>
                        {systemData.waterUsed} L
                    </div>
                </div>
            </div>

        </div>
    );
}
