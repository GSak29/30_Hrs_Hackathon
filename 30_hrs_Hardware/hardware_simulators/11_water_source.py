import firebase_admin
from firebase_admin import credentials, firestore
import time
import random

# Authentication
cred_path = r"d:\30_hrs_hardwar\Crop_care\services\crop-care-10fe6-firebase-adminsdk-fbsvc-8cd1dfe6df.json"
if not firebase_admin._apps:
    cred = credentials.Certificate(cred_path)
    firebase_admin.initialize_app(cred, {
        'databaseURL': 'https://crop-care-10fe6-default-rtdb.firebaseio.com/'
    })

db_fs = firestore.client()

def main():
    print("=== 11. Water Source Reservoir Simulator ===")
    
    try:
        while True:
            level_input = input("\nEnter new Water Level Percentage (0-100), or 'q' to quit: ")
            
            if level_input.lower() == 'q':
                break
                
            try:
                current_level = float(level_input)
                if current_level < 0 or current_level > 100:
                    print("[ERROR] Please enter a percentage between 0 and 100.")
                    continue
            except ValueError:
                print("[ERROR] Invalid input. Please enter a valid number.")
                continue
                
            status = 'Idle'
            if current_level > 50:
                status = 'Healthy'
            elif current_level > 20:
                status = 'Low Warning'
            else:
                status = 'Critical Empty'
                
            # Log to Firestore
            db_fs.collection('waterSource').document('sensor').set({
                'levelPercentage': current_level,
                'status': status,
                'timestamp': int(time.time() * 1000)
            })
            
            print(f"[SUCCESS] Updated Water Source to {current_level}% [{status}]")

    except KeyboardInterrupt:
        print("\n[STOPPED] Water Simulation Terminated by User.")
    except Exception as e:
        print(f"\n[ERROR] {e}")

if __name__ == "__main__":
    main()
