def generate_auto_reply(ticket_text):
    text = ticket_text.lower()
    
    if 'payment' in text:
        return "We detected a payment failure. Your refund will be processed within 24 hours. Our support team is reviewing the issue."
    elif 'login' in text:
        return "We detected a login issue. Please try resetting your password or clearing your browser cache. Support is actively reviewing."
    elif 'refund' in text:
        return "Your refund request has been received. Standard processing time is 3-5 business days."
    elif 'account' in text:
        return "We have received your account inquiry. Our security team will review and get back to you shortly."
    elif 'subscription' in text:
        return "Your subscription issue has been noted. We will check your billing details and update you."
    elif 'technical' in text or 'error' in text:
        return "A technical error was reported. Our engineering team has been notified to investigate the bug."
    else:
        return "Thank you for reaching out. Our support team will review your ticket and respond as soon as possible."
