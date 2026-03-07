require('dotenv').config();
const admin = require('firebase-admin');
const axios = require('axios');
const cron = require('node-cron');
const serviceAccount = require('./crop-care-10fe6-firebase-adminsdk-fbsvc-8cd1dfe6df.json');

// Initialize Firebase Admin DB and Firestore
admin.initializeApp({
    credential: admin.credential.cert(serviceAccount),
    databaseURL: `https://${serviceAccount.project_id}-default-rtdb.firebaseio.com`
});

const rtdb = admin.database();
const firestore = admin.firestore();

// API and Location Setup
const WEATHER_API_KEY = process.env.WEATHER_API || '057a4ae1107a08b889e7517cb64d6b9c';
let LOCATION = { lat: 11.3410, lon: 77.7172 };

// State
let currentMotorMode = 'Auto';
let currentFlowLevel = '1';
let motorStatus = 'OFF';
let waterFlowedToday = 0;
let powerConsumedToday = 0;

// Listen for dynamic location updates
rtdb.ref('config/location').on('value', (snapshot) => {
    const loc = snapshot.val();
    if (loc && loc.lat && loc.lon) {
        LOCATION = { lat: loc.lat, lon: loc.lon };
        console.log(`[+] Location updated: Lat ${LOCATION.lat}, Lon ${LOCATION.lon}`);
    }
});

// Listen for User Overrides from Dashboard
rtdb.ref('control').on('value', (snapshot) => {
    const data = snapshot.val();
    if (data) {
        if (data.motorMode) currentMotorMode = data.motorMode;
        if (data.manualFlowLevel) currentFlowLevel = data.manualFlowLevel;
        console.log(`[+] Control State Changed -> Mode: ${currentMotorMode} | Level: ${currentFlowLevel}`);
    }
});

// Listen for Direct Manual Motor Status Updates from UI
rtdb.ref('liveData/zone1/motor/status').on('value', (snapshot) => {
    if (currentMotorMode === 'Manual') {
        motorStatus = snapshot.val() || 'OFF';
    }
});

// Fetch Weather Data
const fetchWeatherData = async () => {
    try {
        const url = `https://api.openweathermap.org/data/2.5/weather?lat=${LOCATION.lat}&lon=${LOCATION.lon}&appid=${WEATHER_API_KEY}&units=metric`;
        const response = await axios.get(url);
        const data = response.data;

        let calculatedRainProb = 0;
        const mainCondition = data.weather[0].main.toLowerCase();

        if (mainCondition === 'rain' || mainCondition === 'drizzle' || mainCondition === 'thunderstorm') {
            calculatedRainProb = 100;
        } else if (data.rain && data.rain['1h']) {
            calculatedRainProb = data.rain['1h'] > 2.5 ? 100 : 70;
        } else if (data.clouds && data.clouds.all > 80) {
            calculatedRainProb = 30;
        } else {
            calculatedRainProb = 0;
        }

        return {
            temp: data.main.temp,
            humidity: data.main.humidity,
            windSpeed: data.wind.speed,
            rainProb: calculatedRainProb,
            description: data.weather[0].description
        };
    } catch (error) {
        console.error("Error fetching weather data:", error.message);
        return null;
    }
};

// Send Global Notification to all users
const sendHardwareNotification = async (message, metadata = {}) => {
    try {
        const payload = {
            notification: {
                title: 'ALERT',
                body: message
            },
            android: {
                priority: 'high',
                notification: {
                    channelId: 'high_importance_channel'
                }
            },
            topic: 'alerts'
        };
        await admin.messaging().send(payload);
        console.log(`[!] Push Notification Broadcasted: ${message}`);

        const usersSnap = await firestore.collection('users').get();
        const batch = firestore.batch();
        const now = new Date();
        const dateStr = now.toLocaleDateString();
        const timeStr = now.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });

        usersSnap.forEach((userDoc) => {
            const notifRef = firestore.collection('users').doc(userDoc.id).collection('notifications').doc();
            batch.set(notifRef, {
                message,
                timestamp: Date.now(),
                date: dateStr,
                time: timeStr,
                isRead: false,
                metadata
            });
        });

        await batch.commit();
        console.log(`[!] Notification sent: ${message}`);
    } catch (error) {
        console.error("Failed to send notification:", error);
    }
};

const processData = async () => {
    console.log(`[${new Date().toISOString()}] Running data cycle...`);

    const sensors = {
        moisture1: Math.floor(20 + Math.random() * 50),
        moisture2: Math.floor(20 + Math.random() * 50),
        rainDetection: Math.random() > 0.7 ? 'Rain Detected' : 'No Rain',
        location: `Lat: ${LOCATION.lat.toFixed(2)}, Lon: ${LOCATION.lon.toFixed(2)}`,
        timestamp: Date.now()
    };
    const weather = await fetchWeatherData();

    if (!weather) return;

    let decisionStatus = 'OK';
    let decisionMsg = 'Optimal Conditions';

    if (currentMotorMode === 'Auto') {
        const avgMoisture = (sensors.moisture1 + sensors.moisture2) / 2;
        if (avgMoisture < 30 && weather.rainProb < 40) {
            decisionStatus = 'IRRIGATION_REQUIRED';
            decisionMsg = 'Soil moisture below threshold. No rain expected. Triggering motor.';
            motorStatus = 'ON';
            await sendHardwareNotification("Irrigation activated automatically. Soil is dry and no rain is expected.", { moisture1: sensors.moisture1, moisture2: sensors.moisture2, temp: weather.temp });
        } else if (avgMoisture < 30 && weather.rainProb >= 40) {
            decisionStatus = 'DELAYED_RAIN';
            decisionMsg = 'Soil dry but rain is highly probable soon. Delaying.';
            motorStatus = 'OFF';
            await sendHardwareNotification("Irrigation delayed. Soil is dry but heavy clouds/rain detected nearby.", { rainProb: weather.rainProb });
        } else if (avgMoisture > 60) {
            decisionStatus = 'ALERT';
            decisionMsg = 'Oversaturation warning.';
            motorStatus = 'OFF';
        } else {
            motorStatus = 'OFF';
        }
    }

    // Accumulate water and power based on motor state
    if (motorStatus === 'ON') {
        waterFlowedToday += Math.floor(Math.random() * 10) + 15; // 15-25 liters per cycle
        powerConsumedToday += parseFloat((Math.random() * 0.5 + 0.3).toFixed(2)); // 0.3-0.8 kWh per cycle
    }

    const liveNode = {
        sensors,
        weather,
        decision: { status: decisionStatus, message: decisionMsg },
        motor: {
            status: motorStatus,
            dailyWaterUsed: waterFlowedToday
        },
        latestUpdate: Date.now()
    };

    try {
        await rtdb.ref('liveData/zone1').set(liveNode);
    } catch (err) {
        console.error("RTDB Write Error:", err);
    }
};

// Periodic cycle
cron.schedule('*/5 * * * *', processData);

// Daily End of Day Logging & Clean Aggregation Rollup - 11:59 PM
cron.schedule('59 23 * * *', async () => {
    console.log(`[+] Executing End-of-Day Aggregation Rollup...`);
    try {
        const now = new Date();
        const dateStr = now.toISOString().split('T')[0]; // YYYY-MM-DD
        const monthStr = dateStr.slice(0, 7);            // YYYY-MM
        const yearStr = dateStr.slice(0, 4);             // YYYY

        const batch = firestore.batch();
        const incrementWater = admin.firestore.FieldValue.increment(waterFlowedToday);
        const incrementPower = admin.firestore.FieldValue.increment(powerConsumedToday);

        // 1. Daily Analytics Collection
        const dailyRef = firestore.collection('analytics_daily').doc(dateStr);
        batch.set(dailyRef, {
            date: dateStr,
            waterUsed: waterFlowedToday,
            powerConsumed: powerConsumedToday,
            timestamp: admin.firestore.FieldValue.serverTimestamp()
        }, { merge: true });

        // 2. Monthly Analytics Rollup
        const monthlyRef = firestore.collection('analytics_monthly').doc(monthStr);
        batch.set(monthlyRef, {
            month: monthStr,
            waterUsed: incrementWater,
            powerConsumed: incrementPower,
            lastUpdated: admin.firestore.FieldValue.serverTimestamp()
        }, { merge: true });

        // 3. Yearly Analytics Rollup
        const yearlyRef = firestore.collection('analytics_yearly').doc(yearStr);
        batch.set(yearlyRef, {
            year: yearStr,
            waterUsed: incrementWater,
            powerConsumed: incrementPower,
            lastUpdated: admin.firestore.FieldValue.serverTimestamp()
        }, { merge: true });

        await batch.commit();
        console.log(`[+] Successfully rolled up ${waterFlowedToday}L and ${powerConsumedToday}kWh for ${dateStr}`);

        // Reset variables for the next 24 hours
        waterFlowedToday = 0;
        powerConsumedToday = 0;
    } catch (err) {
        console.error("End of day aggregation failed:", err);
    }
});

processData();
console.log("Service Started.");
