#!/usr/bin/env python3
"""
Performance issues: Nested loops and N+1 queries - SHOULD BE DETECTED
"""

import time
from typing import List, Dict, Any

class PerformanceProblems:
    def __init__(self):
        self.data = []
        self.cache = {}
    
    # SHOULD BE DETECTED: Triple nested loops (O(n³) complexity)
    def triple_nested_nightmare(self, data: List[List[List[int]]]) -> int:
        total = 0
        for i in range(len(data)):
            for j in range(len(data[i])):
                for k in range(len(data[i][j])):
                    total += data[i][j][k]
        return total
    
    # SHOULD BE DETECTED: Quadruple nested loops (O(n⁴) complexity)  
    def quadruple_nested_disaster(self, matrix: List[List[List[List[int]]]]) -> int:
        result = 0
        for a in range(len(matrix)):
            for b in range(len(matrix[a])):
                for c in range(len(matrix[a][b])):
                    for d in range(len(matrix[a][b][c])):
                        result += matrix[a][b][c][d]
        return result
    
    # SHOULD BE DETECTED: N+1 query pattern in loop
    def load_user_posts_n_plus_one(self, user_ids: List[int]) -> List[Dict]:
        results = []
        for user_id in user_ids:
            # This simulates a database query in a loop - N+1 problem
            user_data = self.database_query(f"SELECT * FROM users WHERE id = {user_id}")
            posts = self.database_query(f"SELECT * FROM posts WHERE user_id = {user_id}")
            results.append({
                'user': user_data,
                'posts': posts
            })
        return results
    
    # SHOULD BE DETECTED: Another N+1 pattern with different syntax
    def get_order_details_n_plus_one(self, orders: List[Dict]) -> List[Dict]:
        detailed_orders = []
        for order in orders:
            # Query in loop - N+1 problem
            order_items = self.fetch_data(f"SELECT * FROM order_items WHERE order_id = {order['id']}")
            customer = self.get_record(f"SELECT * FROM customers WHERE id = {order['customer_id']}")
            detailed_orders.append({
                **order,
                'items': order_items,
                'customer': customer
            })
        return detailed_orders
    
    # SHOULD BE DETECTED: Nested loops with database calls
    def complex_reporting_disaster(self, categories: List[str], time_periods: List[str]) -> Dict:
        report = {}
        for category in categories:
            report[category] = {}
            for period in time_periods:
                # Triple nested with database query - disaster for performance
                for region in self.get_regions():
                    sales_data = self.query(f"SELECT SUM(amount) FROM sales WHERE category='{category}' AND period='{period}' AND region='{region}'")
                    report[category][period] = report[category].get(period, 0) + sales_data
        return report
    
    # SHOULD BE DETECTED: Inefficient string concatenation in loop
    def inefficient_string_building(self, items: List[str]) -> str:
        result = ""
        for item in items:
            for char in item:
                for i in range(10):  # Triple nested with string concat
                    result += char
        return result
    
    # SHOULD BE DETECTED: Nested loops with expensive operations
    def expensive_nested_processing(self, data_matrix: List[List[int]]) -> List[List[int]]:
        processed = []
        for row in data_matrix:
            processed_row = []
            for value in row:
                # Expensive operation in nested loops
                for i in range(value):
                    processed_row.append(self.expensive_calculation(value * i))
            processed.append(processed_row)
        return processed
    
    # SAFE EXAMPLES: Better approaches (should NOT be detected)
    
    def optimized_user_posts(self, user_ids: List[int]) -> List[Dict]:
        # Single query instead of N+1
        all_users = self.database_query(f"SELECT * FROM users WHERE id IN ({','.join(map(str, user_ids))})")
        all_posts = self.database_query(f"SELECT * FROM posts WHERE user_id IN ({','.join(map(str, user_ids))})")
        
        # Process in memory instead of nested loops
        return self.combine_data(all_users, all_posts)
    
    def single_loop_processing(self, data: List[int]) -> int:
        # Single loop - should NOT be detected
        total = 0
        for item in data:
            total += item
        return total
    
    def double_loop_reasonable(self, matrix: List[List[int]]) -> int:
        # Double loop is reasonable for matrix operations - should NOT be detected  
        total = 0
        for row in matrix:
            for value in row:
                total += value
        return total
    
    # Helper methods (simulated)
    def database_query(self, sql: str) -> Dict:
        time.sleep(0.001)  # Simulate database latency
        return {"result": "data"}
    
    def fetch_data(self, sql: str) -> List[Dict]:
        time.sleep(0.001)
        return [{"id": 1, "data": "example"}]
    
    def get_record(self, sql: str) -> Dict:
        time.sleep(0.001)
        return {"id": 1, "name": "example"}
    
    def query(self, sql: str) -> int:
        time.sleep(0.001)
        return 100
    
    def get_regions(self) -> List[str]:
        return ["north", "south", "east", "west"]
    
    def expensive_calculation(self, value: int) -> int:
        # Simulate expensive operation
        time.sleep(0.0001)
        return value ** 2
    
    def combine_data(self, users: List[Dict], posts: List[Dict]) -> List[Dict]:
        # Efficient data combination
        return [{"user": u, "posts": p} for u, p in zip(users, posts)]

# Example usage
if __name__ == "__main__":
    perf = PerformanceProblems()
    
    # These would cause performance issues
    test_data = [[[1, 2], [3, 4]], [[5, 6], [7, 8]]]
    result = perf.triple_nested_nightmare(test_data)
    print(f"Result: {result}")
