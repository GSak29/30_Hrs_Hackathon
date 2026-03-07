import os
from groq import Groq
from dotenv import load_dotenv

load_dotenv()
GROQ_API_KEY = os.getenv("GROQ_API_KEY")

def generate_chatbot_response(user_message):
    try:
        groq_client = Groq(api_key=GROQ_API_KEY)

        # Check if the message is a complaint/issue
        check_res = groq_client.chat.completions.create(
            model="llama-3.3-70b-versatile",
            messages=[
                {"role": "system", "content": "Is the following message a complaint, bug report or account issue requiring a support ticket? Reply with only YES or NO."},
                {"role": "user", "content": user_message}
            ],
            temperature=0.0
        )
        is_complaint = "YES" in check_res.choices[0].message.content.upper()

        system_prompt = (
            "You are a helpful customer support assistant for a digital service platform. "
            "You help users resolve issues like payment failure, login problems, "
            "account issues, subscription problems, and technical errors. "
            "Always give clear and helpful answers. Talk comfortably directly to the user."
        )

        response = groq_client.chat.completions.create(
            model="llama-3.3-70b-versatile",
            messages=[
                {"role": "system", "content": system_prompt},
                {"role": "user", "content": user_message}
            ],
            temperature=0.7
        )
        
        reply = response.choices[0].message.content.strip()
        return reply, is_complaint

    except Exception as e:
        print(f"Chatbot Error: {e}")
        return "I'm sorry, I'm having trouble connecting right now.", False
