import os.path
from google.auth.transport.requests import Request
from google.oauth2.credentials import Credentials
from google_auth_oauthlib.flow import InstalledAppFlow
from googleapiclient.discovery import build

# We only need 'gmail.readonly' to watch the inbox
SCOPES = ['https://www.googleapis.com/auth/gmail.readonly']

def setup_watch():
    creds = None
    # The file token.json stores the user's access and refresh tokens
    if os.path.exists('token.json'):
        creds = Credentials.from_authorized_user_file('token.json', SCOPES)
    
    # If there are no (valid) credentials available, let the user log in.
    if not creds or not creds.valid:
        if creds and creds.expired and creds.refresh_token:
            creds.refresh(Request())
        else:
            flow = InstalledAppFlow.from_client_secrets_file('credentials.json', SCOPES)
            auth_url, _ = flow.authorization_url(prompt='consent')
            print(f"AUTH_URL_START {auth_url} AUTH_URL_END", flush=True)
            with open('manual_url.txt', 'w') as f:
                f.write(auth_url)
            creds = flow.run_local_server(port=0)
        with open('token.json', 'w') as token:
            token.write(creds.to_json())

    service = build('gmail', 'v1', credentials=creds)

    # UPDATED with the Project ID from credentials.json
    PROJECT_ID = "sentai-d36c8"
    topic_name = f'projects/{PROJECT_ID}/topics/gmail-notifications'

    request = {
        'labelIds': ['INBOX'],
        'topicName': topic_name
    }

    # Execute the watch request
    try:
        res = service.users().watch(userId='me', body=request).execute()
        print(f"Watch successfully established! Expiration: {res.get('expiration')}")
    except Exception as e:
        print(f"Error establishing watch: {e}")

if __name__ == '__main__':
    setup_watch()
