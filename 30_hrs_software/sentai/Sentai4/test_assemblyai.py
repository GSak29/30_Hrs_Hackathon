import requests

def test_assemblyai():
    url = "https://api.assemblyai.com/v2/upload"
    headers = {"authorization": "ea6292b62d554f7ea732d7b8ce02eebd"}
    
    # create dummy wav file
    with open("dummy.wav", "wb") as f:
        f.write(b"RIFF$   WAVEfmt \x10\x00\x00\x00\x01\x00\x01\x00D\xac\x00\x00\x88X\x01\x00\x02\x00\x10\x00data\x00\x00\x00\x00")
        
    with open("dummy.wav", "rb") as f:
        response = requests.post(url, headers=headers, data=f)
        
    print("Upload status:", response.status_code)
    print("Upload response:", response.text)

if __name__ == "__main__":
    test_assemblyai()
