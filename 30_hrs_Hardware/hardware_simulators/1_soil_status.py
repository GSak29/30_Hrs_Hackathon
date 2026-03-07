import firebase_admin
from firebase_admin import credentials, db

# Authentication
cred_path = r"d:\30_hrs_hardwar\Crop_care\services\crop-care-10fe6-firebase-adminsdk-fbsvc-8cd1dfe6df.json"
if not firebase_admin._apps:
    cred = credentials.Certificate(cred_path)
    firebase_admin.initialize_app(cred, {
        'databaseURL': 'https://crop-care-10fe6-default-rtdb.firebaseio.com/'
    })

def main():
    print("=== 1. Soil Status (Realtime Database) ===")
    try:
        temp_input = input("Enter temperature (°C): ")
        moist_input = input("Enter moisture (%): ")
        
        temp = float(temp_input)
        moist = int(moist_input)
        
        # Write to Realtime Database
        ref_temp = db.reference('liveData/zone1/sensors/temperature')
        ref_moist = db.reference('liveData/zone1/sensors/moisture')
        
        ref_temp.set(temp)
        ref_moist.set(moist)
        
        print(f"\n[SUCCESS] Wrote Soil Status -> Temp: {temp}°C | Moisture: {moist}%")
    except ValueError:
        print("\n[ERROR] Invalid input. Please enter numeric values.")
    except Exception as e:
        print(f"\n[ERROR] {e}")

if __name__ == "__main__":
    main()
