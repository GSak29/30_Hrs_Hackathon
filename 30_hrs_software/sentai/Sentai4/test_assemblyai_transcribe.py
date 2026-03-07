import requests
import time

def test_assemblyai_transcribe():
    url = "https://api.assemblyai.com/v2/upload"
    headers = {"authorization": "ea6292b62d554f7ea732d7b8ce02eebd"}
    
    with open("dummy.wav", "rb") as f:
        response = requests.post(url, headers=headers, data=f)
        
    audio_url = response.json()["upload_url"]
    
    json_data = {
        "audio_url": audio_url,
        "language_detection": True,
        "speech_models": ["universal-3-pro", "universal-2"]
    }
    
    transcript_resp = requests.post("https://api.assemblyai.com/v2/transcript", headers=headers, json=json_data)
    print("Transcript Resp:", transcript_resp.status_code, transcript_resp.text)

if __name__ == "__main__":
    test_assemblyai_transcribe()
