#!/usr/bin/env python3
"""
Normal-sized file for testing - Should be included in most size filters
Contains a mix of good and problematic code patterns.
"""

import os
import time
import json
from typing import List, Dict, Optional

class NormalSizeExample:
    """
    A typical class with mixed code quality issues
    """
    
    def __init__(self, config_file: str = None):
        self.data = []
        self.cache = {}
        
        # SHOULD BE DETECTED: Hardcoded credentials
        self.api_key = "ak_test_1234567890abcdef1234567890"
        self.db_password = "test_password_123"
        
        # Load configuration
        self.config = self._load_config(config_file)
        
    def _load_config(self, config_file: str) -> Dict:
        """Load configuration from file or use defaults"""
        
        if config_file and os.path.exists(config_file):
            try:
                with open(config_file, 'r') as f:
                    return json.load(f)
            except Exception as e:
                # SHOULD BE DETECTED: Empty catch with just comment
                # TODO: Handle this error properly
                pass
        
        return {
            "database_url": "postgres://user:pass@localhost/db",
            "redis_url": "redis://localhost:6379/0", 
            "debug": True
        }
    
    def process_data(self, items: List[Dict]) -> List[Dict]:
        """Process a list of data items"""
        
        results = []
        
        # TODO: This could be optimized with better algorithm
        for item in items:
            # FIXME: Validation is incomplete
            if not item.get('id'):
                continue
                
            processed = self._process_single_item(item)
            results.append(processed)
            
            # SHOULD BE DETECTED: Debug output
            print(f"Processed item {item['id']}: {processed}")
        
        return results
    
    def _process_single_item(self, item: Dict) -> Dict:
        """Process a single data item"""
        
        # HACK: Quick fix for missing fields
        if 'name' not in item:
            item['name'] = f"Item_{item.get('id', 'unknown')}"
            
        # Some actual processing
        processed = {
            'id': item['id'],
            'name': item['name'].upper(),
            'processed_at': time.time(),
            'hash': hash(str(item))
        }
        
        return processed
    
    def save_to_database(self, data: List[Dict]) -> bool:
        """Save data to database with potential SQL injection"""
        
        for item in data:
            # SHOULD BE DETECTED: SQL injection vulnerability
            query = f"INSERT INTO items (id, name) VALUES ({item['id']}, '{item['name']}')"
            self._execute_query(query)
            
        return True
    
    def search_items(self, search_term: str) -> List[Dict]:
        """Search items by term"""
        
        # SHOULD BE DETECTED: Another SQL injection
        sql = f"SELECT * FROM items WHERE name LIKE '%{search_term}%'"
        return self._execute_query(sql)
    
    def _execute_query(self, sql: str) -> List[Dict]:
        """Execute SQL query (simulated)"""
        
        # SHOULD BE DETECTED: Debug output  
        console.log(f"Executing query: {sql}")
        
        # Simulated database interaction
        time.sleep(0.001)
        return []
    
    def start_background_task(self):
        """Start a background processing task"""
        
        # SHOULD BE DETECTED: Memory leak pattern
        import threading
        
        def background_worker():
            while True:
                self.data.append({
                    'timestamp': time.time(),
                    'data': list(range(1000))  # Growing without bounds
                })
                time.sleep(1)
        
        thread = threading.Thread(target=background_worker)
        thread.daemon = True
        thread.start()
    
    def fetch_remote_data(self) -> Optional[Dict]:
        """Fetch data from remote API"""
        
        import requests
        
        # SHOULD BE DETECTED: Insecure HTTP
        url = "http://api.example.com/data"
        
        # SHOULD BE DETECTED: Missing error handling
        response = requests.get(url)
        return response.json()
    
    def generate_report(self) -> str:
        """Generate an HTML report"""
        
        items = self.search_items("test")
        
        # SHOULD BE DETECTED: XSS vulnerability
        html = "<html><body><h1>Report</h1>"
        for item in items:
            html += f"<p>Item: {item['name']}</p>"
        html += "</body></html>"
        
        return html
    
    def cleanup(self):
        """Cleanup resources"""
        
        # BUG: Cache is not actually cleared properly
        self.cache = None  # This doesn't clear the cache
        
        # XXX: This method doesn't do much useful cleanup
        pass

# Some global functions with issues

def global_debug_function(data):
    """Global function with debug code"""
    
    # SHOULD BE DETECTED: Global debug output
    print("Debug:", data)
    console.warn("Global warning message")

def insecure_global_config():
    """Global configuration with hardcoded values"""
    
    return {
        # SHOULD BE DETECTED: More hardcoded secrets
        "secret_key": "super_secret_key_abc123def456",
        "database": {
            "host": "prod-db.company.com",
            "password": "production_password_2023"
        },
        # SHOULD BE DETECTED: Insecure protocols
        "backup_ftp": "ftp://backup.company.com/files",
        "legacy_api": "http://old-api.company.com/v1"
    }

if __name__ == "__main__":
    # Example usage
    processor = NormalSizeExample()
    
    sample_data = [
        {"id": 1, "name": "Test Item 1"},
        {"id": 2, "name": "Test Item 2"}, 
        {"id": 3}  # Missing name field
    ]
    
    results = processor.process_data(sample_data)
    processor.save_to_database(results)
    
    print("Processing complete!")
