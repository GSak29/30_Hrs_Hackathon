import firebase_admin
from firebase_admin import credentials, db
import sys

# Initialize Firebase Admin SDK
try:
    cred = credentials.Certificate(r"d:\30_hrs_hardwar\Crop_care\services\crop-care-10fe6-firebase-adminsdk-fbsvc-8cd1dfe6df.json")
    # Make sure to replace with your actual database URL if not the default
    firebase_admin.initialize_app(cred, {
        'databaseURL': 'https://crop-care-10fe6-default-rtdb.firebaseio.com/'
    })
    print("[+] Successfully authenticated with Firebase!")
except Exception as e:
    print(f"[-] Authentication Failed: {e}")
    print("Ensure you have 'crop-care-10fe6-firebase-adminsdk-fbsvc-8cd1dfe6df.json' in this folder.")
    sys.exit(1)

def prompt_float(message):
    while True:
        try:
            val = input(message).strip()
            if not val:
                return 0.0
            return float(val)
        except ValueError:
            print("Please enter a valid number.")

def update_resource_usage():
    print("\n--- Live Resource Usage Simulator ---")
    print("This script pushes real-time physical resource consumption to your dashboard.")
    print("These values represent what is currently being mapped into your 2-hour 'Day' block on the Analytics page.\n")

    try:
        water_used = prompt_float("Enter current Water Used (Liters): ")
        power_used = prompt_float("Enter current Motor Power Consumed (kWh): ")

        # Reference the specific Realtime Database nodes the React Analytics component listens to
        ref_water = db.reference('liveData/zone1/waterFlow/totalUsage')
        ref_power = db.reference('liveData/zone1/power/consumed')

        # Push the values straight to RTDB
        ref_water.set(water_used)
        ref_power.set(power_used)

        print(f"\n[SUCCESS] Emitted Live Telemetry:")
        print(f"  -> Water Flow: {water_used} Liters")
        print(f"  -> Motor Power: {power_used} kWh")
        print("Your Analytics 'Day' chart should dynamically react to this data immediately.\n")

    except Exception as e:
        print(f"\n[-] Failed to update Realtime Database: {e}")

if __name__ == "__main__":
    while True:
        update_resource_usage()
        cont = input("Send another update? (y/n): ").strip().lower()
        if cont != 'y':
            break
    print("Exiting Simulator.")
