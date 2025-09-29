#!/usr/bin/env python3
"""
Insecure protocols and hardcoded URLs - SHOULD BE DETECTED
"""

import requests
import urllib.request
from typing import Dict, List

class APIClient:
    def __init__(self):
        # SHOULD BE DETECTED: Insecure HTTP URLs
        self.base_url = "http://api.example.com"
        self.backup_url = "http://backup.api.com/v1"
        self.ftp_server = "ftp://files.company.com/uploads"
        
        # SHOULD BE DETECTED: Hardcoded production URLs
        self.production_api = "https://prod-api.mycompany.com/v1"
        self.staging_api = "https://staging-api.mycompany.com/v1"
        self.analytics_endpoint = "https://analytics.company.io/track"
        
        # Configuration that should be externalized
        self.endpoints = {
            "users": "https://users-service.company.net/api/v2",
            "payments": "https://payments.stripe.com/api/v1",  
            "notifications": "https://notifications.company.org/send"
        }
    
    # SHOULD BE DETECTED: HTTP requests to insecure endpoints
    def fetch_user_data_insecure(self, user_id: str) -> Dict:
        url = f"http://userservice.internal.com/users/{user_id}"
        response = requests.get(url)
        return response.json()
    
    # SHOULD BE DETECTED: FTP operations  
    def download_file_insecure(self, filename: str) -> bytes:
        ftp_url = f"ftp://fileserver.company.com/files/{filename}"
        with urllib.request.urlopen(ftp_url) as response:
            return response.read()
    
    # SHOULD BE DETECTED: Mixed secure/insecure URLs
    def sync_data(self) -> None:
        secure_source = "https://secure-api.company.com/data"
        insecure_target = "http://internal-cache.company.com/update"
        
        data = requests.get(secure_source).json()
        requests.post(insecure_target, json=data)
    
    # SHOULD BE DETECTED: Hardcoded URLs in configuration
    def load_config(self) -> Dict:
        return {
            "database": {
                "primary": "postgres://user:pass@db1.company.com:5432/prod",
                "replica": "postgres://user:pass@db2.company.com:5432/prod"
            },
            "redis": {
                "cache": "redis://cache1.company.com:6379/0",
                "sessions": "redis://sessions.company.com:6379/1"  
            },
            "external_apis": {
                "weather": "https://api.openweathermap.org/data/2.5",
                "maps": "https://maps.googleapis.com/maps/api/geocode",
                "payment": "https://api.stripe.com/v1"
            }
        }
    
    # SHOULD BE DETECTED: Error handling missing
    def fetch_without_error_handling(self, url: str) -> Dict:
        # Missing .catch() or try/except for error handling
        response = requests.get(url)
        return response.json()
    
    def post_data_no_error_handling(self, data: Dict) -> bool:
        requests.post("https://api.example.com/data", json=data)
        return True
    
    # SHOULD BE DETECTED: More hardcoded URLs in different contexts
    def webhook_urls(self) -> List[str]:
        return [
            "https://hooks.slack.com/services/T123/B456/xyz789",
            "https://discord.com/api/webhooks/123/token",  
            "https://api.github.com/repos/owner/repo/hooks",
            "https://app.datadoghq.com/api/v1/events"
        ]
    
    def third_party_integrations(self) -> Dict:
        # All these URLs should be configurable
        return {
            "crm": "https://api.salesforce.com/services/data/v50.0",
            "email": "https://api.sendgrid.com/v3/mail/send",
            "analytics": "https://www.google-analytics.com/collect",
            "cdn": "https://cdn.jsdelivr.net/npm/package@1.0.0",
            "monitoring": "https://api.newrelic.com/v2/applications"
        }
    
    # SAFE EXAMPLES: Proper configuration (should NOT be detected)
    
    def __init_safe__(self):
        # Environment-based configuration - should NOT be detected  
        import os
        self.base_url = os.getenv('API_BASE_URL', 'https://localhost:8000')
        self.database_url = os.getenv('DATABASE_URL')
        self.redis_url = os.getenv('REDIS_URL')
    
    def fetch_with_proper_error_handling(self, url: str) -> Dict:
        try:
            response = requests.get(url, timeout=30)
            response.raise_for_status()
            return response.json()
        except requests.exceptions.RequestException as e:
            print(f"Request failed: {e}")
            return {}
    
    async def async_fetch_with_error_handling(self, url: str) -> Dict:
        import aiohttp
        
        try:
            async with aiohttp.ClientSession() as session:
                async with session.get(url) as response:
                    return await response.json()
        except aiohttp.ClientError as e:
            print(f"Request failed: {e}")
            return {}

# Configuration file patterns - SHOULD BE DETECTED
HARDCODED_CONFIG = {
    "services": {
        "user_service": "https://users.prod.company.com",
        "order_service": "https://orders.prod.company.com", 
        "inventory": "https://inventory.company.net/api"
    },
    "external": {
        "payment_gateway": "https://api.stripe.com/v1",
        "email_service": "https://api.mailgun.net/v3",
        "sms_service": "https://api.twilio.com/2010-04-01"
    }
}

# More patterns in different formats
DATABASE_URLS = [
    "http://old-database.company.com:3306",  # Insecure + hardcoded  
    "https://new-database.company.com:5432", # Hardcoded but secure
    "ftp://backup-db.company.com/dumps"      # Insecure FTP
]

if __name__ == "__main__":
    client = APIClient()
    print("Testing insecure configurations...")
