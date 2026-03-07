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
    print("=== 2. Ambient Status (Realtime Database) ===")
    try:
        air_temp_input = input("Enter air temperature (°C): ")
        humidity_input = input("Enter humidity (%): ")
        lux_input = input("Enter lux (light intensity): ")
        
        air_temp = float(air_temp_input)
        humidity = int(humidity_input)
        lux = int(lux_input)
        
        # Write to Realtime Database
        ref = db.reference('liveData/zone1/sensors')
        ref.update({
            'airTemperature': air_temp,
            'humidity': humidity,
            'lightIntensity': lux
        })
        
        print(f"\n[SUCCESS] Wrote Ambient Status -> Air Temp: {air_temp}°C | Hum: {humidity}% | Lux: {lux}")
    except ValueError:
        print("\n[ERROR] Invalid input. Please enter numeric values.")
    except Exception as e:
        print(f"\n[ERROR] {e}")

if __name__ == "__main__":
    main()
