def calculate_priority_score(ticket_text, sentiment):
    """
    Calculates a numeric risk score (0-100) and a priority level.
    Aligned with app.py rules:
    - Low: payment successful or positive sentiment.
    - High: subscription issues, payment denied, or negative sentiment.
    """
    score = 20  # base score
    text = ticket_text.lower()
    
    # 1. Sentiment Impact (Matches app.py logic)
    if sentiment and sentiment.upper() == 'NEGATIVE':
        score += 30
    elif sentiment and sentiment.upper() == 'POSITIVE':
        score -= 10
        
    # 2. Key Term Impacts (Matches app.py rules)
    # High Priority Terms
    high_priority_terms = ['subscription', 'denied', 'cancel', 'failed', 'error', 'urgent', 'immediately']
    if any(term in text for term in high_priority_terms):
        score += 40
        
    # Payment Terms
    payment_terms = ['payment', 'charge', 'billing']
    if any(term in text for term in payment_terms):
        score += 20
        
    # Success Terms (Reduces priority)
    success_terms = ['success', 'resolved', 'thank', 'fixed']
    if any(term in text for term in success_terms):
        score -= 30

    # 3. Final Level Determination
    # Cap score at 100 and floor at 0
    score = max(0, min(score, 100))
    
    # Force 'Low' if sentiment is positive and there are no critical high priority terms
    if sentiment and sentiment.upper() == 'POSITIVE' and not any(t in text for t in ['cancel', 'immediately', 'urgent']):
        level = "Low"
    elif score >= 85:
        level = "Critical"
    elif score >= 60:
        level = "High"
    elif score >= 35:
        level = "Medium"
    else:
        level = "Low"
        
    return score, level
