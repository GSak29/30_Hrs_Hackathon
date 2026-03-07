import imaplib
import email
import requests
import time
import os
from dotenv import load_dotenv

# Load credentials from .env
load_dotenv()
EMAIL_USER = os.getenv("USER_USER")
EMAIL_PASS = os.getenv("USER_PASS")
FLASK_URL = "http://127.0.0.1:5000/process_email"

def get_email_body(msg):
    """Helper to extract the text body from an email message."""
    if msg.is_multipart():
        for part in msg.walk():
            content_type = part.get_content_type()
            content_disposition = str(part.get("Content-Disposition"))
            if content_type == "text/plain" and "attachment" not in content_disposition:
                return part.get_payload(decode=True).decode()
    else:
        return msg.get_payload(decode=True).decode()
    return ""

def poll_inbox():
    print(f"🕵️ Super Inbox Listener starting for {EMAIL_USER}...")
    try:
        mail = imaplib.IMAP4_SSL("imap.gmail.com")
        mail.login(EMAIL_USER, EMAIL_PASS)
        print("✅ Login successful.")
        
        while True:
            mail.select("inbox")
            # Search for unread messages
            status, messages = mail.search(None, "UNSEEN")
            
            if status == "OK":
                mail_ids = messages[0].split()
                for m_id in mail_ids:
                    print(f"📧 New email detected (ID: {m_id.decode()})...")
                    status, data = mail.fetch(m_id, "(RFC822)")
                    
                    for response_part in data:
                        if isinstance(response_part, tuple):
                            msg = email.message_from_bytes(response_part[1])
                            subject = msg["subject"]
                            sender = email.utils.parseaddr(msg["from"])[1]
                            body = get_email_body(msg)
                            
                            print(f"   From: {sender}")
                            print(f"   Subject: {subject}")
                            
                            # 📥 Forward to Flask App for AI processing
                            payload = {
                                "sender": sender,
                                "message": body if body.strip() else subject # fallback to subject
                            }
                            
                            try:
                                resp = requests.post(FLASK_URL, json=payload, timeout=10)
                                if resp.ok:
                                    print(f"   ✅ Successfully processed by AI and replied to sender.")
                                else:
                                    print(f"   ❌ Error from Flask app: {resp.text}")
                            except Exception as e:
                                print(f"   ❌ Failed to connect to Flask at {FLASK_URL}: {e}")
                                
            # Poll every 10 seconds
            time.sleep(10)
            
    except Exception as e:
        print(f"🚨 IMAP Error: {e}")
        time.sleep(20) # wait before retrying on login failure or network issues
        poll_inbox()

if __name__ == "__main__":
    poll_inbox()
