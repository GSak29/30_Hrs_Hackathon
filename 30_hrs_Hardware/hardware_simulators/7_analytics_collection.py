import firebase_admin
from firebase_admin import credentials, firestore
import time
from datetime import datetime

# Authentication
cred_path = r"d:\30_hrs_hardwar\Crop_care\services\crop-care-10fe6-firebase-adminsdk-fbsvc-8cd1dfe6df.json"
if not firebase_admin._apps:
    cred = credentials.Certificate(cred_path)
    firebase_admin.initialize_app(cred, {
        'databaseURL': 'https://crop-care-10fe6-default-rtdb.firebaseio.com/'
    })

db_fs = firestore.client()

def main():
    print("=== 7. Analytics Collection (Firestore) ===")
    try:
        soil_moisture_inp = input("Enter soil moisture (%): ")
        water_used_inp = input("Enter water used (Liters): ")
        temperature_inp = input("Enter temperature (°C): ")
        power_consumed_inp = input("Enter power consumed (kWh): ")
        power_cost_inp = input("Enter power cost (₹): ")
        water_cost_inp = input("Enter water cost (₹): ")
        
        soil_moisture = int(soil_moisture_inp)
        water_used = float(water_used_inp)
        temperature = float(temperature_inp)
        power_consumed = float(power_consumed_inp)
        power_cost = float(power_cost_inp)
        water_cost = float(water_cost_inp)
        
        now = datetime.now()
        today_str = now.strftime('%Y-%m-%d')
        
        payload = {
            'soil_moisture': soil_moisture,
            'water_used': water_used,
            'temperature': temperature,
            'power_consumed': power_consumed,
            'power_cost': power_cost,
            'water_cost': water_cost,
            'date': today_str,
            'timestamp': int(time.time() * 1000)
        }
        
        db_fs.collection('analytics').add(payload)
        
        print(f"\n[SUCCESS] Wrote Analytics record for {today_str}.")
    except ValueError:
        print("\n[ERROR] Invalid input. Please enter numeric values.")
    except Exception as e:
        print(f"\n[ERROR] {e}")

if __name__ == "__main__":
    main()
