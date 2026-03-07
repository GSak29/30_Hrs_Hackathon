import { useState, useRef, useEffect } from 'react';
import { Download, Image as ImageIcon } from 'lucide-react';
import { BarChart, Bar, XAxis, YAxis, CartesianGrid, Tooltip, Legend, ResponsiveContainer } from 'recharts';
import * as XLSX from 'xlsx';
import { toPng } from 'html-to-image';
import { rtdb, db } from '../lib/firebase';
import { ref, onValue } from 'firebase/database';
import { collection, query, getDocs, orderBy, limit } from 'firebase/firestore';

export default function Analytics() {
    const [timeframe, setTimeframe] = useState<'day' | 'week' | 'month' | 'year'>('day');
    const [dayData, setDayData] = useState<any[]>([]);
    const [historicalData, setHistoricalData] = useState<any[]>([]);

    const chartRef = useRef<HTMLDivElement>(null);

    // Initialize daily 2-hour interval data (00:00 to 22:00)
    useEffect(() => {
        const initialDay = Array.from({ length: 12 }, (_, i) => {
            const hour = i * 2;
            return {
                name: `${hour.toString().padStart(2, '0')}:00`,
                waterUsed: 0,
                powerConsumed: 0
            };
        });
        setDayData(initialDay);
    }, []);

    // Listen to Realtime Database for 'day' view
    useEffect(() => {
        if (timeframe !== 'day') return;

        // Listen to water flow usage
        const waterRef = ref(rtdb, 'liveData/zone1/waterFlow/totalUsage');
        const unsubWater = onValue(waterRef, (snapshot) => {
            const val = snapshot.val() || 0;
            updateDayData('waterUsed', val);
        });

        // Listen to motor power (Assuming power might be captured globally; fallback to typical payload if needed)
        const powerRef = ref(rtdb, 'liveData/zone1/power/consumed');
        const unsubPower = onValue(powerRef, (snapshot) => {
            const val = snapshot.val() || 0;
            updateDayData('powerConsumed', val);
        });

        return () => {
            unsubWater();
            unsubPower();
        };
    }, [timeframe]);

    const updateDayData = (key: 'waterUsed' | 'powerConsumed', value: number) => {
        setDayData(prev => {
            const currentHour = new Date().getHours();
            const blockIndex = Math.floor(currentHour / 2);

            const newData = [...prev];
            newData[blockIndex] = {
                ...newData[blockIndex],
                [key]: value
            };
            return newData;
        });
    };

    // Fetch historical data for week/month/year from Firestore
    useEffect(() => {
        if (timeframe === 'day') return;

        const fetchData = async () => {
            try {
                let collectionName = '';
                let fetchLimit = 0;
                let dateKey = '';

                if (timeframe === 'week') {
                    collectionName = 'analytics_daily';
                    fetchLimit = 7;
                    dateKey = 'date';
                } else if (timeframe === 'month') {
                    collectionName = 'analytics_daily';
                    fetchLimit = 30;
                    dateKey = 'date';
                } else if (timeframe === 'year') {
                    collectionName = 'analytics_monthly';
                    fetchLimit = 12;
                    dateKey = 'month';
                }

                if (!collectionName) return;

                const q = query(
                    collection(db, collectionName),
                    orderBy(dateKey, 'desc'),
                    limit(fetchLimit)
                );

                const snapshot = await getDocs(q);

                // Format documents for Recharts
                const formattedDocs = snapshot.docs.map(doc => {
                    const data = doc.data();
                    return {
                        name: data[dateKey] || 'Unknown',
                        waterUsed: data.waterUsed || 0,
                        powerConsumed: data.powerConsumed || 0
                    };
                });

                // Sort chronologically
                const sortedArray = formattedDocs.sort((a, b) => a.name.localeCompare(b.name));

                if (sortedArray.length === 0) {
                    setHistoricalData([
                        { name: 'No History', waterUsed: 0, powerConsumed: 0 }
                    ]);
                } else {
                    setHistoricalData(sortedArray);
                }

            } catch (error) {
                console.error("Error fetching historical data:", error);
                setHistoricalData([{ name: 'Error', waterUsed: 0, powerConsumed: 0 }]);
            }
        };

        fetchData();
    }, [timeframe]);

    const currentChartData = timeframe === 'day' ? dayData : historicalData;

    // Handle Excel Download
    const downloadExcel = () => {
        const worksheet = XLSX.utils.json_to_sheet(currentChartData);
        const workbook = XLSX.utils.book_new();
        XLSX.utils.book_append_sheet(workbook, worksheet, "AnalyticsData");
        XLSX.writeFile(workbook, `FarmCare_Analytics_${timeframe}.xlsx`);
    };

    // Handle Chart Image Download
    const downloadChartImage = () => {
        if (chartRef.current === null) return;

        toPng(chartRef.current, { cacheBust: true, backgroundColor: '#ffffff' })
            .then((dataUrl) => {
                const link = document.createElement('a');
                link.download = `FarmCare_Chart_${timeframe}.png`;
                link.href = dataUrl;
                link.click();
            })
            .catch((err) => {
                console.error('Error generating chart image', err);
            });
    };

    const xAxisFormatter = (tickItem: string) => {
        if (!tickItem || tickItem === 'No History' || tickItem === 'Error') return tickItem;
        try {
            if (timeframe === 'year') {
                const [y, m] = tickItem.split('-');
                const date = new Date(parseInt(y), parseInt(m) - 1);
                return date.toLocaleString('default', { month: 'short' });
            } else if (timeframe === 'month') {
                const date = new Date(tickItem);
                return `${date.getDate()} ${date.toLocaleString('default', { month: 'short' })}`;
            } else if (timeframe === 'week') {
                const date = new Date(tickItem);
                return date.toLocaleString('default', { weekday: 'short' });
            }
            return tickItem; // Day format is HH:00
        } catch {
            return tickItem;
        }
    };

    const getSubtitle = () => {
        if (timeframe === 'day') return 'Showing real-time data for Today';
        if (historicalData.length === 0 || historicalData[0].name === 'No History' || historicalData[0].name === 'Error') return '';

        try {
            const formatStr = (ds: string) => {
                if (timeframe === 'year') {
                    const [y, m] = ds.split('-');
                    const d = new Date(parseInt(y), parseInt(m) - 1);
                    return d.toLocaleString('default', { month: 'long', year: 'numeric' });
                }
                const d = new Date(ds);
                return d.toLocaleString('default', { month: 'long', day: 'numeric', year: 'numeric' });
            };
            const first = formatStr(historicalData[0].name);
            const last = formatStr(historicalData[historicalData.length - 1].name);
            return `${first} — ${last}`;
        } catch {
            return '';
        }
    };

    return (
        <div className="animate-fade-in" style={{ paddingBottom: '3rem' }}>
            <header style={{ marginBottom: '2rem', display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', flexWrap: 'wrap', gap: '1rem' }}>
                <div>
                    <h1 className="text-gradient">Resource Analytics</h1>
                    <p className="text-secondary">Track Water and Power consumption across scalable timeframes</p>
                </div>

                {/* Action Buttons */}
                <div style={{ display: 'flex', gap: '1rem', flexWrap: 'wrap' }}>
                    <button onClick={downloadExcel} className="btn btn-primary" style={{ display: 'flex', alignItems: 'center', gap: '0.5rem' }}>
                        <Download size={18} />
                        Export Data (Excel)
                    </button>
                    <button onClick={downloadChartImage} className="btn btn-secondary" style={{ display: 'flex', alignItems: 'center', gap: '0.5rem' }}>
                        <ImageIcon size={18} />
                        Export Graph (PNG)
                    </button>
                </div>
            </header>

            {/* Timeframe Tabs */}
            <div style={{ display: 'flex', gap: '1rem', marginBottom: '2rem', borderBottom: '1px solid var(--color-border)' }}>
                {(['day', 'week', 'month', 'year'] as const).map((t) => (
                    <button
                        key={t}
                        onClick={() => setTimeframe(t)}
                        style={{
                            padding: '0.75rem 1.5rem',
                            background: 'none',
                            border: 'none',
                            borderBottom: timeframe === t ? '2px solid var(--color-primary-base)' : '2px solid transparent',
                            color: timeframe === t ? 'var(--color-primary-base)' : 'var(--color-text-secondary)',
                            fontWeight: timeframe === t ? 600 : 400,
                            textTransform: 'capitalize',
                            cursor: 'pointer',
                            fontSize: '1rem',
                            transition: 'all 0.2s ease'
                        }}>
                        {t}
                    </button>
                ))}
            </div>

            {/* Charts Container to be captured as Image */}
            <div ref={chartRef} style={{ padding: '1rem', background: 'var(--color-surface)', borderRadius: '16px' }}>
                <div style={{ marginBottom: '1.5rem', paddingLeft: '1rem' }}>
                    <h3 style={{ color: 'var(--color-text-primary)' }}>
                        Consumption Overview ({timeframe.charAt(0).toUpperCase() + timeframe.slice(1)})
                    </h3>
                    <p style={{ color: 'var(--color-text-secondary)', fontSize: '0.9rem', marginTop: '0.25rem' }}>
                        {getSubtitle()}
                    </p>
                </div>

                <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(400px, 1fr))', gap: '2rem' }}>

                    {/* Bar Chart - Water Usage */}
                    <div className="glass-panel" style={{ height: '400px', display: 'flex', flexDirection: 'column' }}>
                        <h4 style={{ marginBottom: '1rem', color: 'var(--color-text-secondary)' }}>Water Used (Liters)</h4>
                        <div style={{ flex: 1, minHeight: 0 }}>
                            <ResponsiveContainer width="100%" height="100%">
                                <BarChart data={currentChartData} margin={{ top: 10, right: 30, left: 0, bottom: 0 }}>
                                    <CartesianGrid strokeDasharray="3 3" stroke="rgba(148, 163, 184, 0.2)" />
                                    <XAxis dataKey="name" stroke="var(--color-text-secondary)" tickFormatter={xAxisFormatter} interval="preserveStartEnd" tick={{ fontSize: 12 }} />
                                    <YAxis stroke="var(--color-secondary-base)" />
                                    <Tooltip contentStyle={{ backgroundColor: 'var(--color-surface)', borderRadius: '8px', border: '1px solid var(--color-border)' }} cursor={{ fill: 'rgba(148, 163, 184, 0.1)' }} />
                                    <Legend wrapperStyle={{ paddingTop: '1rem' }} />
                                    <Bar dataKey="waterUsed" name="Water Used (L)" fill="var(--color-secondary-base)" radius={[4, 4, 0, 0]} />
                                </BarChart>
                            </ResponsiveContainer>
                        </div>
                    </div>

                    {/* Bar Chart - Power Consumption */}
                    <div className="glass-panel" style={{ height: '400px', display: 'flex', flexDirection: 'column' }}>
                        <h4 style={{ marginBottom: '1rem', color: 'var(--color-text-secondary)' }}>Motor Power Consumed (kWh)</h4>
                        <div style={{ flex: 1, minHeight: 0 }}>
                            <ResponsiveContainer width="100%" height="100%">
                                <BarChart data={currentChartData} margin={{ top: 10, right: 30, left: 0, bottom: 0 }}>
                                    <CartesianGrid strokeDasharray="3 3" stroke="rgba(148, 163, 184, 0.2)" />
                                    <XAxis dataKey="name" stroke="var(--color-text-secondary)" tickFormatter={xAxisFormatter} interval="preserveStartEnd" tick={{ fontSize: 12 }} />
                                    <YAxis stroke="var(--color-danger-base)" />
                                    <Tooltip contentStyle={{ backgroundColor: 'var(--color-surface)', borderRadius: '8px', border: '1px solid var(--color-border)' }} cursor={{ fill: 'rgba(148, 163, 184, 0.1)' }} />
                                    <Legend wrapperStyle={{ paddingTop: '1rem' }} />
                                    <Bar dataKey="powerConsumed" name="Power Consumed (kWh)" fill="var(--color-danger-base)" radius={[4, 4, 0, 0]} />
                                </BarChart>
                            </ResponsiveContainer>
                        </div>
                    </div>

                </div>
            </div>

        </div>
    );
}
