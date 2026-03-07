import firebase_admin
from firebase_admin import credentials, firestore
from datetime import datetime, timedelta
import random

# Initialize Firebase Admin
cred = credentials.Certificate("crop-care-10fe6-firebase-adminsdk-fbsvc-8cd1dfe6df.json")
firebase_admin.initialize_app(cred)
db = firestore.client()

def seed_database():
    print("Seeding new analytics hierarchy...")
    
    # Generate last 30 days of data
    start_date = datetime.now() - timedelta(days=30)
    
    for i in range(30):
        current = start_date + timedelta(days=i)
        
        date_str = current.strftime("%Y-%m-%d")
        month_str = current.strftime("%Y-%m")
        year_str = current.strftime("%Y")
        
        # Random daily data
        water_used = random.randint(100, 500)
        power_used = round(random.uniform(5.0, 15.0), 2)
        
        batch = db.batch()
        
        # 1. Daily
        daily_ref = db.collection('analytics_daily').document(date_str)
        batch.set(daily_ref, {
            'date': date_str,
            'waterUsed': water_used,
            'powerConsumed': power_used,
            'timestamp': firestore.SERVER_TIMESTAMP
        }, merge=True)
        
        # 2. Monthly Rollup
        monthly_ref = db.collection('analytics_monthly').document(month_str)
        batch.set(monthly_ref, {
            'month': month_str,
            'waterUsed': firestore.Increment(water_used),
            'powerConsumed': firestore.Increment(power_used)
        }, merge=True)
        
        # 3. Yearly Rollup
        yearly_ref = db.collection('analytics_yearly').document(year_str)
        batch.set(yearly_ref, {
            'year': year_str,
            'waterUsed': firestore.Increment(water_used),
            'powerConsumed': firestore.Increment(power_used)
        }, merge=True)
        
        batch.commit()
        print(f"Added generated data for {date_str}: Water: {water_used}L, Power: {power_used}kWh")

if __name__ == "__main__":
    seed_database()
    print("Seeding complete.")
