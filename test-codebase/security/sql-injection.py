#!/usr/bin/env python3
"""
SQL Injection vulnerability examples - SHOULD BE DETECTED
"""

import sqlite3
import mysql.connector

class DatabaseManager:
    def __init__(self, connection):
        self.conn = connection
        
    # VULNERABLE: Direct string concatenation - SHOULD BE DETECTED
    def get_user_by_id_vulnerable(self, user_id):
        query = "SELECT * FROM users WHERE id = " + str(user_id)
        return self.conn.execute(query).fetchone()
    
    # VULNERABLE: String formatting - SHOULD BE DETECTED  
    def get_user_by_name_vulnerable(self, name):
        query = "SELECT * FROM users WHERE name = '%s'" % name
        return self.conn.execute(query).fetchone()
        
    # VULNERABLE: f-string interpolation - SHOULD BE DETECTED
    def get_posts_vulnerable(self, category):
        query = f"SELECT * FROM posts WHERE category = '{category}'"
        return self.conn.execute(query).fetchall()
        
    # VULNERABLE: .format() method - SHOULD BE DETECTED
    def update_user_vulnerable(self, user_id, email):
        query = "UPDATE users SET email = '{}' WHERE id = {}".format(email, user_id)
        self.conn.execute(query)
        
    # VULNERABLE: Dynamic query building - SHOULD BE DETECTED
    def search_users_vulnerable(self, filters):
        query = "SELECT * FROM users WHERE 1=1"
        for field, value in filters.items():
            query += f" AND {field} = '{value}'"
        return self.conn.execute(query).fetchall()
    
    # SAFE: Parameterized queries - should NOT be detected
    def get_user_by_id_safe(self, user_id):
        query = "SELECT * FROM users WHERE id = ?"
        return self.conn.execute(query, (user_id,)).fetchone()
        
    def get_user_by_name_safe(self, name):
        query = "SELECT * FROM users WHERE name = ?"
        return self.conn.execute(query, (name,)).fetchone()

# More complex vulnerable patterns
def complex_query_builder(table, conditions):
    # VULNERABLE: Building WHERE clause dynamically - SHOULD BE DETECTED
    where_parts = []
    for field, value in conditions.items():
        where_parts.append(f"{field} = '{value}'")
    
    query = f"SELECT * FROM {table} WHERE " + " AND ".join(where_parts)
    return query

# Raw SQL with user input - VULNERABLE
def admin_search(search_term):
    # VULNERABLE: Direct interpolation - SHOULD BE DETECTED  
    sql = f"""
    SELECT u.id, u.name, u.email, p.title 
    FROM users u 
    JOIN posts p ON u.id = p.user_id 
    WHERE u.name LIKE '%{search_term}%' 
    OR p.title LIKE '%{search_term}%'
    """
    return execute_raw_sql(sql)

def execute_raw_sql(sql):
    # Simulated database execution
    pass
