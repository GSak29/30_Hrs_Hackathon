import firebase_admin
from firebase_admin import credentials, firestore
import time
from datetime import datetime

# Authentication
cred_path = r"d:\30_hrs_hardware\Crop_care\services\crop-care-10fe6-firebase-adminsdk-fbsvc-8cd1dfe6df.json"
if not firebase_admin._apps:
    cred = credentials.Certificate(cred_path)
    firebase_admin.initialize_app(cred, {
        'databaseURL': 'https://crop-care-10fe6-default-rtdb.firebaseio.com/'
    })

db_fs = firestore.client()

def main():
    print("=== 9. Notifications (Firestore) ===")
    try:
        title = input("Enter notification title: ")
        message = input("Enter notification message: ")
        status_inp = False
        is_read = False
        payload = {
            'title': title,
            'message': message,
            'read': is_read,
            'isRead': is_read, # UI compatible mapping
            'timestamp': int(time.time() * 1000),
            'date': datetime.now().strftime('%m/%d/%Y'),
            'time': datetime.now().strftime('%I:%M %p')
        }
        
        # Write to notifications collection explicitly
        db_fs.collection('notifications').add(payload)
        
        # Mirror to user UI collections so it can actually be seen on the website settings page
        users_snap = db_fs.collection('users').get()
        for user in users_snap:
            db_fs.collection('users').document(user.id).collection('notifications').add(payload)
            
        print(f"\n[SUCCESS] Sent Notification -> '{title}' (Read: {is_read})")
    except Exception as e:
        print(f"\n[ERROR] {e}")

if __name__ == "__main__":
    main()
