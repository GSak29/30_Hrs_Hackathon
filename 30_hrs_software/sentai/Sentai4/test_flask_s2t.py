import requests

url = "http://localhost:5000/speech-to-text"
with open("dummy.wav", "rb") as f:
    files = {"audio": ("test.wav", f, "audio/wav")}
    r = requests.post(url, files=files)
print(r.status_code, r.text)
