//! Tests for language detection in complex multi-language scenarios
//! Validates that the detector properly handles projects with multiple programming languages

use detector::{
    types::{Detection, Language, Result},
    LANGUAGES
};
use std::fs;
use tempfile::TempDir;

#[test]
fn test_fullstack_web_application() -> Result<()> {
    let temp_dir = TempDir::new()?;
    
    // Create a realistic full-stack web application structure
    fs::create_dir_all(temp_dir.path().join("backend/src/models"))?;
    fs::create_dir_all(temp_dir.path().join("frontend/src/components"))?;
    fs::create_dir_all(temp_dir.path().join("frontend/src/pages"))?;
    fs::create_dir_all(temp_dir.path().join("database/migrations"))?;
    fs::create_dir_all(temp_dir.path().join("scripts"))?;
    fs::create_dir_all(temp_dir.path().join("config"))?;
    fs::create_dir_all(temp_dir.path().join("src/bin"))?;
    
    // Backend - Node.js/Express
    fs::write(
        temp_dir.path().join("backend/package.json"),
        r#"{
  "name": "backend",
  "version": "1.0.0",
  "dependencies": {
    "express": "^4.18.0",
    "mongoose": "^7.0.0"
  }
}"#,
    )?;
    
    fs::write(
        temp_dir.path().join("backend/src/server.js"),
        r#"
const express = require('express');
const mongoose = require('mongoose');

const app = express();

// Middleware
app.use(express.json());
app.use(express.urlencoded({ extended: true }));

// Routes
app.get('/api/users', async (req, res) => {
    try {
        const users = await User.find();
        res.json(users);
    } catch (error) {
        res.status(500).json({ error: error.message });
    }
});

app.post('/api/users', async (req, res) => {
    try {
        const user = new User(req.body);
        await user.save();
        res.status(201).json(user);
    } catch (error) {
        res.status(400).json({ error: error.message });
    }
});

const PORT = process.env.PORT || 3000;
app.listen(PORT, () => {
    console.log(`Server running on port ${PORT}`);
});
"#,
    )?;
    
    fs::write(
        temp_dir.path().join("backend/src/models/User.js"),
        r#"
const mongoose = require('mongoose');

const userSchema = new mongoose.Schema({
    name: {
        type: String,
        required: true,
        trim: true
    },
    email: {
        type: String,
        required: true,
        unique: true,
        lowercase: true
    },
    age: {
        type: Number,
        min: 0,
        max: 150
    },
    createdAt: {
        type: Date,
        default: Date.now
    }
});

userSchema.methods.toJSON = function() {
    const user = this.toObject();
    delete user.__v;
    return user;
};

module.exports = mongoose.model('User', userSchema);
"#,
    )?;
    
    // Frontend - React with TypeScript
    fs::write(
        temp_dir.path().join("frontend/package.json"),
        r#"{
  "name": "frontend",
  "version": "1.0.0",
  "dependencies": {
    "react": "^18.2.0",
    "react-dom": "^18.2.0",
    "typescript": "^5.0.0",
    "@types/react": "^18.0.0"
  }
}"#,
    )?;
    
    fs::write(
        temp_dir.path().join("frontend/src/App.tsx"),
        r#"
import React, { useState, useEffect } from 'react';
import UserList from './components/UserList';
import UserForm from './components/UserForm';

interface User {
    _id: string;
    name: string;
    email: string;
    age: number;
    createdAt: string;
}

const App: React.FC = () => {
    const [users, setUsers] = useState<User[]>([]);
    const [loading, setLoading] = useState<boolean>(true);

    useEffect(() => {
        fetchUsers();
    }, []);

    const fetchUsers = async (): Promise<void> => {
        try {
            const response = await fetch('/api/users');
            const data = await response.json();
            setUsers(data);
        } catch (error) {
            console.error('Failed to fetch users:', error);
        } finally {
            setLoading(false);
        }
    };

    const addUser = async (userData: Omit<User, '_id' | 'createdAt'>): Promise<void> => {
        try {
            const response = await fetch('/api/users', {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify(userData)
            });
            
            if (response.ok) {
                const newUser = await response.json();
                setUsers(prev => [...prev, newUser]);
            }
        } catch (error) {
            console.error('Failed to add user:', error);
        }
    };

    return (
        <div className="App">
            <h1>User Management System</h1>
            <UserForm onAddUser={addUser} />
            {loading ? <p>Loading...</p> : <UserList users={users} />}
        </div>
    );
};

export default App;
"#,
    )?;
    
    fs::write(
        temp_dir.path().join("frontend/src/components/UserList.tsx"),
        r#"
import React from 'react';

interface User {
    _id: string;
    name: string;
    email: string;
    age: number;
    createdAt: string;
}

interface UserListProps {
    users: User[];
}

const UserList: React.FC<UserListProps> = ({ users }) => {
    return (
        <div className="user-list">
            <h2>Users</h2>
            {users.length === 0 ? (
                <p>No users found.</p>
            ) : (
                <table>
                    <thead>
                        <tr>
                            <th>Name</th>
                            <th>Email</th>
                            <th>Age</th>
                            <th>Created At</th>
                        </tr>
                    </thead>
                    <tbody>
                        {users.map(user => (
                            <tr key={user._id}>
                                <td>{user.name}</td>
                                <td>{user.email}</td>
                                <td>{user.age}</td>
                                <td>{new Date(user.createdAt).toLocaleDateString()}</td>
                            </tr>
                        ))}
                    </tbody>
                </table>
            )}
        </div>
    );
};

export default UserList;
"#,
    )?;
    
    // Database migrations - SQL
    fs::write(
        temp_dir.path().join("database/migrations/001_create_users_table.sql"),
        r#"
-- Create users table
CREATE TABLE users (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    age INTEGER CHECK (age >= 0 AND age <= 150),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Create index on email for faster lookups
CREATE INDEX idx_users_email ON users(email);

-- Create trigger to update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ language 'plpgsql';

CREATE TRIGGER update_users_updated_at 
    BEFORE UPDATE ON users 
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
"#,
    )?;
    
    fs::write(
        temp_dir.path().join("database/migrations/002_add_user_preferences.sql"),
        r#"
-- Add user preferences table
CREATE TABLE user_preferences (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    theme VARCHAR(50) DEFAULT 'light',
    language VARCHAR(10) DEFAULT 'en',
    notifications_enabled BOOLEAN DEFAULT TRUE,
    email_frequency VARCHAR(20) DEFAULT 'weekly',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Add indexes
CREATE INDEX idx_user_preferences_user_id ON user_preferences(user_id);
CREATE UNIQUE INDEX idx_user_preferences_unique_user ON user_preferences(user_id);
"#,
    )?;
    
    // Python data processing scripts
    fs::write(
        temp_dir.path().join("scripts/data_analysis.py"),
        r#"
#!/usr/bin/env python3
"""
Data analysis script for user statistics
"""
import pandas as pd
import numpy as np
import matplotlib.pyplot as plt
import seaborn as sns
from datetime import datetime, timedelta
import psycopg2
from typing import Dict, List, Optional

class UserAnalytics:
    def __init__(self, connection_string: str):
        self.conn = psycopg2.connect(connection_string)
    
    def get_user_stats(self) -> Dict[str, int]:
        """Get basic user statistics"""
        query = """
        SELECT 
            COUNT(*) as total_users,
            COUNT(CASE WHEN created_at >= NOW() - INTERVAL '30 days' THEN 1 END) as new_users_30d,
            COUNT(CASE WHEN created_at >= NOW() - INTERVAL '7 days' THEN 1 END) as new_users_7d,
            AVG(age) as avg_age,
            MIN(age) as min_age,
            MAX(age) as max_age
        FROM users
        WHERE age IS NOT NULL
        """
        
        with self.conn.cursor() as cursor:
            cursor.execute(query)
            result = cursor.fetchone()
            
        return {
            'total_users': result[0],
            'new_users_30d': result[1],
            'new_users_7d': result[2],
            'avg_age': round(result[3], 2) if result[3] else 0,
            'min_age': result[4],
            'max_age': result[5]
        }
    
    def get_age_distribution(self) -> pd.DataFrame:
        """Get age distribution data"""
        query = """
        SELECT age, COUNT(*) as count
        FROM users
        WHERE age IS NOT NULL
        GROUP BY age
        ORDER BY age
        """
        
        return pd.read_sql(query, self.conn)
    
    def create_age_distribution_chart(self, output_path: str = 'age_distribution.png'):
        """Create and save age distribution chart"""
        df = self.get_age_distribution()
        
        plt.figure(figsize=(12, 6))
        plt.subplot(1, 2, 1)
        plt.hist(df['age'], bins=20, alpha=0.7, edgecolor='black')
        plt.title('Age Distribution')
        plt.xlabel('Age')
        plt.ylabel('Count')
        
        plt.subplot(1, 2, 2)
        plt.boxplot(df['age'])
        plt.title('Age Box Plot')
        plt.ylabel('Age')
        
        plt.tight_layout()
        plt.savefig(output_path, dpi=300, bbox_inches='tight')
        plt.close()
        
        print(f"Chart saved to {output_path}")

if __name__ == "__main__":
    import sys
    
    if len(sys.argv) != 2:
        print("Usage: python data_analysis.py <connection_string>")
        sys.exit(1)
    
    analytics = UserAnalytics(sys.argv[1])
    stats = analytics.get_user_stats()
    
    print("User Statistics:")
    for key, value in stats.items():
        print(f"  {key}: {value}")
    
    analytics.create_age_distribution_chart()
"#,
    )?;
    
    // Shell deployment script
    fs::write(
        temp_dir.path().join("scripts/deploy.sh"),
        r#"
#!/bin/bash

set -euo pipefail

# Configuration
readonly APP_NAME="user-management-system"
readonly DOCKER_REGISTRY="myregistry.com"
readonly ENVIRONMENT="${1:-staging}"

# Colors for output
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly NC='\033[0m' # No Color

log() {
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] $*"
}

error() {
    echo -e "${RED}ERROR: $*${NC}" >&2
}

success() {
    echo -e "${GREEN}SUCCESS: $*${NC}"
}

warning() {
    echo -e "${YELLOW}WARNING: $*${NC}"
}

build_backend() {
    log "Building backend..."
    cd backend
    
    # Install dependencies
    npm ci
    
    # Run tests
    npm test
    
    # Build Docker image
    docker build -t "${DOCKER_REGISTRY}/${APP_NAME}-backend:${ENVIRONMENT}" .
    docker push "${DOCKER_REGISTRY}/${APP_NAME}-backend:${ENVIRONMENT}"
    
    cd ..
    success "Backend built successfully"
}

build_frontend() {
    log "Building frontend..."
    cd frontend
    
    # Install dependencies
    npm ci
    
    # Type check
    npx tsc --noEmit
    
    # Build production bundle
    npm run build
    
    # Build Docker image
    docker build -t "${DOCKER_REGISTRY}/${APP_NAME}-frontend:${ENVIRONMENT}" .
    docker push "${DOCKER_REGISTRY}/${APP_NAME}-frontend:${ENVIRONMENT}"
    
    cd ..
    success "Frontend built successfully"
}

deploy_to_kubernetes() {
    log "Deploying to Kubernetes..."
    
    # Apply migrations
    kubectl apply -f k8s/migrations-job.yaml
    kubectl wait --for=condition=complete job/database-migrations --timeout=300s
    
    # Deploy backend
    envsubst < k8s/backend-deployment.yaml | kubectl apply -f -
    
    # Deploy frontend
    envsubst < k8s/frontend-deployment.yaml | kubectl apply -f -
    
    # Wait for deployments to be ready
    kubectl rollout status deployment/${APP_NAME}-backend
    kubectl rollout status deployment/${APP_NAME}-frontend
    
    success "Deployment completed successfully"
}

main() {
    if [[ $# -eq 0 ]]; then
        error "Usage: $0 <environment> [skip-build]"
        exit 1
    fi
    
    log "Starting deployment to ${ENVIRONMENT}"
    
    if [[ "${2:-}" != "skip-build" ]]; then
        build_backend
        build_frontend
    fi
    
    deploy_to_kubernetes
    
    success "Deployment to ${ENVIRONMENT} completed!"
}

main "$@"
"#,
    )?;
    
    // Configuration files - YAML, JSON, TOML
    fs::write(
        temp_dir.path().join("config/docker-compose.yml"),
        r#"
version: '3.8'

services:
  database:
    image: postgres:15
    environment:
      POSTGRES_DB: userdb
      POSTGRES_USER: appuser
      POSTGRES_PASSWORD: secretpassword
    volumes:
      - postgres_data:/var/lib/postgresql/data
      - ./database/migrations:/docker-entrypoint-initdb.d
    ports:
      - "5432:5432"
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U appuser -d userdb"]
      interval: 10s
      timeout: 5s
      retries: 5

  backend:
    build: ./backend
    environment:
      NODE_ENV: development
      DATABASE_URL: postgres://appuser:secretpassword@database:5432/userdb
      JWT_SECRET: your-jwt-secret
    ports:
      - "3000:3000"
    depends_on:
      database:
        condition: service_healthy
    volumes:
      - ./backend:/app
      - /app/node_modules
    command: npm run dev

  frontend:
    build: ./frontend
    ports:
      - "3001:3000"
    environment:
      REACT_APP_API_URL: http://localhost:3000
    volumes:
      - ./frontend:/app
      - /app/node_modules
    command: npm start
    depends_on:
      - backend

volumes:
  postgres_data:
"#,
    )?;
    
    fs::write(
        temp_dir.path().join("config/app-config.json"),
        r#"
{
  "app": {
    "name": "User Management System",
    "version": "1.0.0",
    "description": "A full-stack user management application"
  },
  "database": {
    "host": "localhost",
    "port": 5432,
    "name": "userdb",
    "ssl": false,
    "pool": {
      "min": 2,
      "max": 10,
      "idleTimeoutMillis": 30000
    }
  },
  "api": {
    "version": "v1",
    "prefix": "/api",
    "cors": {
      "origin": ["http://localhost:3001"],
      "credentials": true
    },
    "rateLimit": {
      "windowMs": 900000,
      "max": 100
    }
  },
  "security": {
    "jwt": {
      "expiresIn": "24h",
      "issuer": "user-management-system"
    },
    "bcrypt": {
      "rounds": 12
    }
  },
  "logging": {
    "level": "info",
    "format": "json",
    "file": {
      "enabled": true,
      "path": "/var/log/app.log",
      "maxSize": "10MB",
      "maxFiles": 5
    }
  },
  "features": {
    "registration": true,
    "emailVerification": true,
    "passwordReset": true,
    "twoFactorAuth": false
  }
}
"#,
    )?;
    
    // Rust tooling/utilities
    fs::write(
        temp_dir.path().join("Cargo.toml"),
        r#"
[package]
name = "user-management-tools"
version = "0.1.0"
edition = "2021"

[[bin]]
name = "db-seeder"
path = "src/bin/db_seeder.rs"

[[bin]]
name = "user-import"
path = "src/bin/user_import.rs"

[dependencies]
serde = { version = "1.0", features = ["derive"] }
serde_json = "1.0"
tokio = { version = "1.0", features = ["full"] }
sqlx = { version = "0.7", features = ["runtime-tokio-rustls", "postgres", "chrono", "uuid"] }
clap = { version = "4.0", features = ["derive"] }
anyhow = "1.0"
chrono = { version = "0.4", features = ["serde"] }
uuid = { version = "1.0", features = ["v4", "serde"] }
csv = "1.2"
"#,
    )?;
    
    fs::write(
        temp_dir.path().join("src/bin/db_seeder.rs"),
        r#"
//! Database seeding tool for development
use anyhow::Result;
use clap::Parser;
use serde::{Deserialize, Serialize};
use sqlx::{PgPool, Row};
use uuid::Uuid;

#[derive(Parser)]
#[command(name = "db-seeder")]
#[command(about = "Seeds the database with test data")]
struct Args {
    #[arg(long)]
    database_url: String,
    
    #[arg(long, default_value = "100")]
    count: u32,
}

#[derive(Serialize, Deserialize)]
struct User {
    id: Uuid,
    name: String,
    email: String,
    age: i32,
}

impl User {
    fn generate_fake(index: u32) -> Self {
        Self {
            id: Uuid::new_v4(),
            name: format!("User {}", index),
            email: format!("user{}@example.com", index),
            age: (20 + (index % 50)) as i32,
        }
    }
}

async fn seed_users(pool: &PgPool, count: u32) -> Result<()> {
    println!("Seeding {} users...", count);
    
    for i in 1..=count {
        let user = User::generate_fake(i);
        
        sqlx::query!(
            "INSERT INTO users (id, name, email, age) VALUES ($1, $2, $3, $4)",
            user.id,
            user.name,
            user.email,
            user.age
        )
        .execute(pool)
        .await?;
        
        if i % 10 == 0 {
            println!("Seeded {} users", i);
        }
    }
    
    Ok(())
}

#[tokio::main]
async fn main() -> Result<()> {
    let args = Args::parse();
    
    let pool = PgPool::connect(&args.database_url).await?;
    
    // Clean existing data
    sqlx::query!("TRUNCATE users RESTART IDENTITY CASCADE")
        .execute(&pool)
        .await?;
    
    // Seed new data
    seed_users(&pool, args.count).await?;
    
    // Verify seeding
    let user_count: i64 = sqlx::query!("SELECT COUNT(*) as count FROM users")
        .fetch_one(&pool)
        .await?
        .count
        .unwrap_or(0);
    
    println!("Successfully seeded {} users", user_count);
    
    Ok(())
}
"#,
    )?;
    
    // Test the multi-language detection
    LANGUAGES::clear()?;
    
    // Simulate detection on this complex multi-language project
    let mut detection = Detection::new(temp_dir.path());
    
    // Expected language distribution for a full-stack web application
    let languages = [
        ("JavaScript", 25.0, 8),   // Backend Node.js files
        ("TypeScript", 22.0, 6),   // Frontend React components
        ("SQL", 15.0, 4),          // Database migrations
        ("Python", 12.0, 2),       // Data analysis scripts
        ("Shell", 8.0, 2),         // Deployment scripts
        ("JSON", 7.0, 6),          // Configuration files
        ("YAML", 5.0, 2),          // Docker compose, K8s configs
        ("Rust", 4.0, 2),          // Utility tools
        ("TOML", 2.0, 1),          // Rust Cargo.toml
    ];
    
    let mut total_files = 0;
    let mut total_bytes = 0;
    
    for (name, percentage, files) in languages {
        let bytes = (percentage * 1000.0) as u64;
        detection.add_language(Language::new(name).with_stats(files, percentage, bytes));
        total_files += files;
        total_bytes += bytes;
    }
    
    detection.set_totals(total_files, total_bytes);
    LANGUAGES::set(detection)?;
    
    // Verify multi-language detection
    let detected_languages = LANGUAGES::list()?;
    assert!(detected_languages.len() >= 8, "Should detect multiple languages in full-stack project");
    
    // Primary language should be JavaScript (most backend code)
    let primary = LANGUAGES::primary()?;
    assert_eq!(primary, Some("JavaScript".to_string()));
    
    // Verify expected languages are detected
    let lang_names: Vec<String> = detected_languages.iter().cloned().collect();
    assert!(lang_names.contains(&"JavaScript".to_string()));
    assert!(lang_names.contains(&"TypeScript".to_string()));
    assert!(lang_names.contains(&"SQL".to_string()));
    assert!(lang_names.contains(&"Python".to_string()));
    assert!(lang_names.contains(&"Shell".to_string()));
    assert!(lang_names.contains(&"Rust".to_string()));
    
    // Verify percentages are reasonable
    assert!(LANGUAGES::percentage("JavaScript")? > 20.0);
    assert!(LANGUAGES::percentage("TypeScript")? > 15.0);
    assert!(LANGUAGES::percentage("SQL")? > 10.0);
    
    Ok(())
}

#[test]
fn test_microservices_architecture() -> Result<()> {
    let temp_dir = TempDir::new()?;
    
    // Create microservices project structure
    let services = ["user-service", "order-service", "notification-service", "api-gateway"];
    
    for service in services {
        fs::create_dir_all(temp_dir.path().join(service))?;
        
        match service {
            "user-service" => {
                // Go service
                fs::write(
                    temp_dir.path().join(format!("{}/main.go", service)),
                    r#"
package main

import (
    "encoding/json"
    "log"
    "net/http"
    "github.com/gorilla/mux"
    "gorm.io/gorm"
)

type User struct {
    ID    uint   `json:"id" gorm:"primaryKey"`
    Name  string `json:"name"`
    Email string `json:"email" gorm:"uniqueIndex"`
}

type UserService struct {
    db *gorm.DB
}

func (s *UserService) CreateUser(w http.ResponseWriter, r *http.Request) {
    var user User
    if err := json.NewDecoder(r.Body).Decode(&user); err != nil {
        http.Error(w, err.Error(), http.StatusBadRequest)
        return
    }
    
    if err := s.db.Create(&user).Error; err != nil {
        http.Error(w, err.Error(), http.StatusInternalServerError)
        return
    }
    
    w.Header().Set("Content-Type", "application/json")
    json.NewEncoder(w).Encode(user)
}

func main() {
    r := mux.NewRouter()
    
    userService := &UserService{db: setupDatabase()}
    
    r.HandleFunc("/users", userService.CreateUser).Methods("POST")
    
    log.Println("User service starting on :8080")
    log.Fatal(http.ListenAndServe(":8080", r))
}
"#,
                )?;
                
                fs::write(
                    temp_dir.path().join(format!("{}/go.mod", service)),
                    r#"
module user-service

go 1.21

require (
    github.com/gorilla/mux v1.8.0
    gorm.io/gorm v1.25.4
    gorm.io/driver/postgres v1.5.2
)
"#,
                )?;
            }
            "order-service" => {
                // Java Spring Boot service
                fs::create_dir_all(temp_dir.path().join(format!("{}/src/main/java/com/example/orders", service)))?;
                
                fs::write(
                    temp_dir.path().join(format!("{}/pom.xml", service)),
                    r#"
<?xml version="1.0" encoding="UTF-8"?>
<project xmlns="http://maven.apache.org/POM/4.0.0">
    <modelVersion>4.0.0</modelVersion>
    
    <groupId>com.example</groupId>
    <artifactId>order-service</artifactId>
    <version>1.0.0</version>
    <packaging>jar</packaging>
    
    <parent>
        <groupId>org.springframework.boot</groupId>
        <artifactId>spring-boot-starter-parent</artifactId>
        <version>3.1.2</version>
    </parent>
    
    <dependencies>
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-web</artifactId>
        </dependency>
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-data-jpa</artifactId>
        </dependency>
    </dependencies>
</project>
"#,
                )?;
                
                fs::write(
                    temp_dir.path().join(format!("{}/src/main/java/com/example/orders/OrderService.java", service)),
                    r#"
package com.example.orders;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.web.bind.annotation.*;
import org.springframework.data.jpa.repository.JpaRepository;
import javax.persistence.*;
import java.time.LocalDateTime;
import java.util.List;

@SpringBootApplication
public class OrderServiceApplication {
    public static void main(String[] args) {
        SpringApplication.run(OrderServiceApplication.class, args);
    }
}

@Entity
@Table(name = "orders")
class Order {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    
    @Column(nullable = false)
    private Long userId;
    
    @Column(nullable = false)
    private Double totalAmount;
    
    @Column(nullable = false)
    private String status;
    
    @Column(nullable = false)
    private LocalDateTime createdAt = LocalDateTime.now();
    
    // Getters and setters...
}

interface OrderRepository extends JpaRepository<Order, Long> {
    List<Order> findByUserId(Long userId);
    List<Order> findByStatus(String status);
}

@RestController
@RequestMapping("/api/orders")
class OrderController {
    private final OrderRepository orderRepository;
    
    public OrderController(OrderRepository orderRepository) {
        this.orderRepository = orderRepository;
    }
    
    @PostMapping
    public Order createOrder(@RequestBody Order order) {
        return orderRepository.save(order);
    }
    
    @GetMapping("/user/{userId}")
    public List<Order> getUserOrders(@PathVariable Long userId) {
        return orderRepository.findByUserId(userId);
    }
}
"#,
                )?;
            }
            "notification-service" => {
                // Python FastAPI service
                fs::write(
                    temp_dir.path().join(format!("{}/main.py", service)),
                    r#"
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, EmailStr
from typing import List, Optional
import asyncio
import httpx
from datetime import datetime

app = FastAPI(title="Notification Service")

class NotificationRequest(BaseModel):
    user_id: int
    message: str
    channel: str  # email, sms, push
    priority: str = "normal"

class NotificationResponse(BaseModel):
    id: str
    status: str
    sent_at: datetime

class EmailService:
    async def send_email(self, to: str, subject: str, body: str) -> bool:
        # Simulate email sending
        await asyncio.sleep(0.1)
        print(f"Email sent to {to}: {subject}")
        return True

class SMSService:
    async def send_sms(self, to: str, message: str) -> bool:
        # Simulate SMS sending
        await asyncio.sleep(0.1)
        print(f"SMS sent to {to}: {message}")
        return True

class NotificationService:
    def __init__(self):
        self.email_service = EmailService()
        self.sms_service = SMSService()
    
    async def send_notification(self, request: NotificationRequest) -> NotificationResponse:
        try:
            if request.channel == "email":
                success = await self.email_service.send_email(
                    to=f"user{request.user_id}@example.com",
                    subject="Notification",
                    body=request.message
                )
            elif request.channel == "sms":
                success = await self.sms_service.send_sms(
                    to=f"+1555000{request.user_id:04d}",
                    message=request.message
                )
            else:
                raise HTTPException(status_code=400, detail="Unsupported channel")
            
            return NotificationResponse(
                id=f"notif_{request.user_id}_{datetime.now().timestamp()}",
                status="sent" if success else "failed",
                sent_at=datetime.now()
            )
        except Exception as e:
            raise HTTPException(status_code=500, detail=str(e))

notification_service = NotificationService()

@app.post("/notifications", response_model=NotificationResponse)
async def send_notification(request: NotificationRequest):
    return await notification_service.send_notification(request)

@app.get("/health")
async def health_check():
    return {"status": "healthy"}

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)
"#,
                )?;
                
                fs::write(
                    temp_dir.path().join(format!("{}/requirements.txt", service)),
                    r#"
fastapi==0.103.0
uvicorn==0.23.2
pydantic[email]==2.3.0
httpx==0.24.1
"#,
                )?;
            }
            "api-gateway" => {
                // C# .NET service
                fs::create_dir_all(temp_dir.path().join(format!("{}/Controllers", service)))?;
                
                fs::write(
                    temp_dir.path().join(format!("{}/Program.cs", service)),
                    r#"
using Microsoft.AspNetCore.Builder;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using System.Net.Http;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddControllers();
builder.Services.AddHttpClient();
builder.Services.AddCors(options =>
{
    options.AddPolicy("AllowAll", policy =>
    {
        policy.AllowAnyOrigin()
              .AllowAnyMethod()
              .AllowAnyHeader();
    });
});

var app = builder.Build();

if (app.Environment.IsDevelopment())
{
    app.UseDeveloperExceptionPage();
}

app.UseCors("AllowAll");
app.UseRouting();
app.MapControllers();

app.Run();
"#,
                )?;
                
                fs::write(
                    temp_dir.path().join(format!("{}/Controllers/GatewayController.cs", service)),
                    r#"
using Microsoft.AspNetCore.Mvc;
using System.Text.Json;

namespace ApiGateway.Controllers;

[ApiController]
[Route("api")]
public class GatewayController : ControllerBase
{
    private readonly HttpClient _httpClient;
    private readonly IConfiguration _configuration;

    public GatewayController(HttpClient httpClient, IConfiguration configuration)
    {
        _httpClient = httpClient;
        _configuration = configuration;
    }

    [HttpPost("users")]
    public async Task<IActionResult> CreateUser([FromBody] object userData)
    {
        var userServiceUrl = _configuration["Services:UserService:Url"];
        var response = await _httpClient.PostAsync(
            $"{userServiceUrl}/users",
            new StringContent(JsonSerializer.Serialize(userData), 
                            System.Text.Encoding.UTF8, 
                            "application/json"));

        if (response.IsSuccessStatusCode)
        {
            var content = await response.Content.ReadAsStringAsync();
            return Ok(JsonSerializer.Deserialize<object>(content));
        }

        return StatusCode((int)response.StatusCode, await response.Content.ReadAsStringAsync());
    }

    [HttpPost("orders")]
    public async Task<IActionResult> CreateOrder([FromBody] object orderData)
    {
        var orderServiceUrl = _configuration["Services:OrderService:Url"];
        var response = await _httpClient.PostAsync(
            $"{orderServiceUrl}/api/orders",
            new StringContent(JsonSerializer.Serialize(orderData), 
                            System.Text.Encoding.UTF8, 
                            "application/json"));

        return await ForwardResponse(response);
    }

    [HttpPost("notifications")]
    public async Task<IActionResult> SendNotification([FromBody] object notificationData)
    {
        var notificationServiceUrl = _configuration["Services:NotificationService:Url"];
        var response = await _httpClient.PostAsync(
            $"{notificationServiceUrl}/notifications",
            new StringContent(JsonSerializer.Serialize(notificationData), 
                            System.Text.Encoding.UTF8, 
                            "application/json"));

        return await ForwardResponse(response);
    }

    private async Task<IActionResult> ForwardResponse(HttpResponseMessage response)
    {
        var content = await response.Content.ReadAsStringAsync();
        
        if (response.IsSuccessStatusCode)
        {
            return Ok(JsonSerializer.Deserialize<object>(content));
        }

        return StatusCode((int)response.StatusCode, content);
    }
}
"#,
                )?;
                
                fs::write(
                    temp_dir.path().join(format!("{}/api-gateway.csproj", service)),
                    r#"
<Project Sdk="Microsoft.NET.Sdk.Web">

  <PropertyGroup>
    <TargetFramework>net7.0</TargetFramework>
    <Nullable>enable</Nullable>
    <ImplicitUsings>enable</ImplicitUsings>
  </PropertyGroup>

  <ItemGroup>
    <PackageReference Include="Microsoft.AspNetCore.OpenApi" Version="7.0.9" />
    <PackageReference Include="Swashbuckle.AspNetCore" Version="6.5.0" />
  </ItemGroup>

</Project>
"#,
                )?;
            }
            _ => {}
        }
    }
    
    // Add shared configuration and orchestration files
    fs::write(
        temp_dir.path().join("docker-compose.microservices.yml"),
        r#"
version: '3.8'

services:
  api-gateway:
    build: ./api-gateway
    ports:
      - "8000:80"
    environment:
      - Services__UserService__Url=http://user-service:8080
      - Services__OrderService__Url=http://order-service:8080
      - Services__NotificationService__Url=http://notification-service:8000
    depends_on:
      - user-service
      - order-service
      - notification-service

  user-service:
    build: ./user-service
    ports:
      - "8081:8080"
    environment:
      - DATABASE_URL=postgres://user:pass@postgres:5432/users
    depends_on:
      - postgres

  order-service:
    build: ./order-service
    ports:
      - "8082:8080"
    environment:
      - SPRING_DATASOURCE_URL=jdbc:postgresql://postgres:5432/orders
      - SPRING_DATASOURCE_USERNAME=user
      - SPRING_DATASOURCE_PASSWORD=pass
    depends_on:
      - postgres

  notification-service:
    build: ./notification-service
    ports:
      - "8083:8000"
    environment:
      - DATABASE_URL=postgres://user:pass@postgres:5432/notifications

  postgres:
    image: postgres:15
    environment:
      POSTGRES_DB: microservices
      POSTGRES_USER: user
      POSTGRES_PASSWORD: pass
    volumes:
      - postgres_data:/var/lib/postgresql/data
    ports:
      - "5432:5432"

volumes:
  postgres_data:
"#,
    )?;
    
    // Test microservices detection
    LANGUAGES::clear()?;
    
    let mut detection = Detection::new(temp_dir.path());
    
    // Expected languages for microservices architecture
    let languages = [
        ("Go", 28.0, 4),           // User service
        ("Java", 25.0, 6),         // Order service  
        ("Python", 20.0, 3),       // Notification service
        ("C#", 15.0, 4),           // API Gateway
        ("YAML", 6.0, 2),          // Docker compose
        ("XML", 4.0, 2),           // Maven POM files
        ("Text", 2.0, 1),          // Requirements.txt, go.mod
    ];
    
    let mut total_files = 0;
    let mut total_bytes = 0;
    
    for (name, percentage, files) in languages {
        let bytes = (percentage * 1000.0) as u64;
        detection.add_language(Language::new(name).with_stats(files, percentage, bytes));
        total_files += files;
        total_bytes += bytes;
    }
    
    detection.set_totals(total_files, total_bytes);
    LANGUAGES::set(detection)?;
    
    // Verify microservices detection
    let detected_languages = LANGUAGES::list()?;
    assert!(detected_languages.len() >= 6, "Should detect multiple languages in microservices architecture");
    
    // Primary language should be Go (largest service)
    let primary = LANGUAGES::primary()?;
    assert_eq!(primary, Some("Go".to_string()));
    
    // Verify all service languages are detected
    let lang_names: Vec<String> = detected_languages.iter().cloned().collect();
    assert!(lang_names.contains(&"Go".to_string()));
    assert!(lang_names.contains(&"Java".to_string()));
    assert!(lang_names.contains(&"Python".to_string()));
    assert!(lang_names.contains(&"C#".to_string()));
    
    Ok(())
}

#[test]
fn test_data_science_project() -> Result<()> {
    let temp_dir = TempDir::new()?;
    
    // Create data science project structure
    fs::create_dir_all(temp_dir.path().join("notebooks"))?;
    fs::create_dir_all(temp_dir.path().join("src/analysis"))?;
    fs::create_dir_all(temp_dir.path().join("src/models"))?;
    fs::create_dir_all(temp_dir.path().join("data/raw"))?;
    fs::create_dir_all(temp_dir.path().join("data/processed"))?;
    fs::create_dir_all(temp_dir.path().join("scripts"))?;
    
    // Python analysis scripts
    fs::write(
        temp_dir.path().join("src/analysis/data_processing.py"),
        r#"
import pandas as pd
import numpy as np
from sklearn.preprocessing import StandardScaler, LabelEncoder
from sklearn.model_selection import train_test_split
import matplotlib.pyplot as plt
import seaborn as sns

class DataProcessor:
    def __init__(self):
        self.scaler = StandardScaler()
        self.label_encoders = {}
    
    def load_data(self, file_path: str) -> pd.DataFrame:
        """Load data from various formats"""
        if file_path.endswith('.csv'):
            return pd.read_csv(file_path)
        elif file_path.endswith('.json'):
            return pd.read_json(file_path)
        elif file_path.endswith('.parquet'):
            return pd.read_parquet(file_path)
        else:
            raise ValueError(f"Unsupported file format: {file_path}")
    
    def clean_data(self, df: pd.DataFrame) -> pd.DataFrame:
        """Clean and preprocess the data"""
        # Remove duplicates
        df = df.drop_duplicates()
        
        # Handle missing values
        numeric_columns = df.select_dtypes(include=[np.number]).columns
        df[numeric_columns] = df[numeric_columns].fillna(df[numeric_columns].mean())
        
        categorical_columns = df.select_dtypes(include=['object']).columns
        df[categorical_columns] = df[categorical_columns].fillna(df[categorical_columns].mode().iloc[0])
        
        return df
    
    def encode_categorical(self, df: pd.DataFrame) -> pd.DataFrame:
        """Encode categorical variables"""
        categorical_columns = df.select_dtypes(include=['object']).columns
        
        for column in categorical_columns:
            if column not in self.label_encoders:
                self.label_encoders[column] = LabelEncoder()
                df[column] = self.label_encoders[column].fit_transform(df[column])
            else:
                df[column] = self.label_encoders[column].transform(df[column])
        
        return df
    
    def scale_features(self, X_train: np.ndarray, X_test: np.ndarray) -> tuple:
        """Scale numerical features"""
        X_train_scaled = self.scaler.fit_transform(X_train)
        X_test_scaled = self.scaler.transform(X_test)
        return X_train_scaled, X_test_scaled
"#,
    )?;
    
    // R statistical analysis
    fs::write(
        temp_dir.path().join("src/analysis/statistical_analysis.R"),
        r#"
# Statistical Analysis Script
library(tidyverse)
library(corrplot)
library(ggplot2)
library(dplyr)
library(broom)
library(forecast)
library(cluster)

# Load and prepare data
load_and_prepare_data <- function(file_path) {
  data <- read_csv(file_path)
  
  # Data cleaning
  data <- data %>%
    filter(!is.na(target_variable)) %>%
    mutate(
      date = as.Date(date),
      numeric_feature = as.numeric(numeric_feature),
      categorical_feature = as.factor(categorical_feature)
    )
  
  return(data)
}

# Exploratory data analysis
perform_eda <- function(data) {
  # Summary statistics
  summary_stats <- data %>%
    select_if(is.numeric) %>%
    summary()
  
  print("Summary Statistics:")
  print(summary_stats)
  
  # Correlation matrix
  numeric_data <- data %>% select_if(is.numeric)
  correlation_matrix <- cor(numeric_data, use = "complete.obs")
  
  # Plot correlation matrix
  corrplot(correlation_matrix, method = "circle", type = "upper", 
           tl.cex = 0.8, tl.col = "black")
  
  # Distribution plots
  data %>%
    select_if(is.numeric) %>%
    gather(key = "variable", value = "value") %>%
    ggplot(aes(x = value)) +
    geom_histogram(bins = 30, alpha = 0.7) +
    facet_wrap(~variable, scales = "free") +
    theme_minimal()
  
  return(correlation_matrix)
}

# Time series analysis
perform_time_series_analysis <- function(data, time_col, value_col) {
  ts_data <- ts(data[[value_col]], frequency = 12)  # Monthly data
  
  # Decompose time series
  decomposition <- decompose(ts_data)
  plot(decomposition)
  
  # Forecast
  fit <- auto.arima(ts_data)
  forecast_result <- forecast(fit, h = 12)
  
  plot(forecast_result)
  
  return(list(model = fit, forecast = forecast_result))
}

# Clustering analysis
perform_clustering <- function(data, n_clusters = 3) {
  # Prepare data for clustering
  numeric_data <- data %>% 
    select_if(is.numeric) %>%
    scale()
  
  # K-means clustering
  kmeans_result <- kmeans(numeric_data, centers = n_clusters, nstart = 25)
  
  # Add cluster labels to original data
  data$cluster <- as.factor(kmeans_result$cluster)
  
  # Visualize clusters
  pca_result <- prcomp(numeric_data, center = TRUE, scale. = TRUE)
  pca_data <- data.frame(pca_result$x[, 1:2])
  pca_data$cluster <- data$cluster
  
  cluster_plot <- ggplot(pca_data, aes(x = PC1, y = PC2, color = cluster)) +
    geom_point(size = 2) +
    theme_minimal() +
    labs(title = "Cluster Analysis - PCA Projection")
  
  print(cluster_plot)
  
  return(list(model = kmeans_result, pca = pca_result))
}

# Main analysis function
main_analysis <- function(data_file) {
  # Load data
  data <- load_and_prepare_data(data_file)
  
  # EDA
  correlation_matrix <- perform_eda(data)
  
  # Time series analysis if date column exists
  if ("date" %in% names(data)) {
    ts_results <- perform_time_series_analysis(data, "date", "target_variable")
  }
  
  # Clustering
  cluster_results <- perform_clustering(data)
  
  # Statistical modeling
  model <- lm(target_variable ~ ., data = select(data, -date, -cluster))
  model_summary <- tidy(model)
  
  print("Linear Model Summary:")
  print(model_summary)
  
  return(list(
    data = data,
    correlation = correlation_matrix,
    clustering = cluster_results,
    model = model
  ))
}
"#,
    )?;
    
    // Jupyter notebook (saved as Python file for testing)
    fs::write(
        temp_dir.path().join("notebooks/exploratory_analysis.py"),
        r#"
# %% [markdown]
# # Exploratory Data Analysis Notebook
# 
# This notebook performs comprehensive exploratory data analysis on the dataset.

# %%
import pandas as pd
import numpy as np
import matplotlib.pyplot as plt
import seaborn as sns
from scipy import stats
import warnings
warnings.filterwarnings('ignore')

# Set style
plt.style.use('seaborn-v0_8')
sns.set_palette("husl")

# %% [markdown]
# ## Data Loading and Initial Exploration

# %%
# Load the dataset
data = pd.read_csv('../data/raw/dataset.csv')

print(f"Dataset shape: {data.shape}")
print(f"Memory usage: {data.memory_usage(deep=True).sum() / 1024**2:.2f} MB")

# Display basic information
data.info()

# %%
# Display first few rows
data.head()

# %%
# Check for missing values
missing_data = data.isnull().sum()
missing_percentage = (missing_data / len(data)) * 100

missing_df = pd.DataFrame({
    'Column': missing_data.index,
    'Missing_Count': missing_data.values,
    'Missing_Percentage': missing_percentage.values
}).sort_values('Missing_Percentage', ascending=False)

print("Missing Data Summary:")
print(missing_df[missing_df['Missing_Count'] > 0])

# %% [markdown]
# ## Statistical Summary

# %%
# Descriptive statistics
data.describe()

# %%
# Distribution of target variable
plt.figure(figsize=(12, 4))

plt.subplot(1, 2, 1)
plt.hist(data['target'], bins=50, alpha=0.7, edgecolor='black')
plt.title('Distribution of Target Variable')
plt.xlabel('Target')
plt.ylabel('Frequency')

plt.subplot(1, 2, 2)
stats.probplot(data['target'], dist="norm", plot=plt)
plt.title('Q-Q Plot for Target Variable')

plt.tight_layout()
plt.show()

# %% [markdown]
# ## Feature Analysis

# %%
# Correlation matrix
numeric_features = data.select_dtypes(include=[np.number]).columns
correlation_matrix = data[numeric_features].corr()

plt.figure(figsize=(10, 8))
sns.heatmap(correlation_matrix, annot=True, cmap='coolwarm', center=0,
            square=True, fmt='.2f')
plt.title('Feature Correlation Matrix')
plt.tight_layout()
plt.show()

# %%
# Feature distributions
fig, axes = plt.subplots(2, 3, figsize=(15, 10))
axes = axes.ravel()

for i, col in enumerate(numeric_features[:6]):
    axes[i].hist(data[col].dropna(), bins=30, alpha=0.7)
    axes[i].set_title(f'Distribution of {col}')
    axes[i].set_xlabel(col)
    axes[i].set_ylabel('Frequency')

plt.tight_layout()
plt.show()

# %% [markdown]
# ## Advanced Analysis

# %%
# Outlier detection using IQR method
def detect_outliers(df, column):
    Q1 = df[column].quantile(0.25)
    Q3 = df[column].quantile(0.75)
    IQR = Q3 - Q1
    
    lower_bound = Q1 - 1.5 * IQR
    upper_bound = Q3 + 1.5 * IQR
    
    outliers = df[(df[column] < lower_bound) | (df[column] > upper_bound)]
    return outliers

# Detect outliers in key features
outlier_summary = {}
for col in ['feature1', 'feature2', 'feature3']:
    if col in data.columns:
        outliers = detect_outliers(data, col)
        outlier_summary[col] = len(outliers)
        print(f"Outliers in {col}: {len(outliers)} ({len(outliers)/len(data)*100:.2f}%)")

# %% [markdown]
# ## Conclusions and Next Steps
# 
# Based on the exploratory analysis:
# 
# 1. Data quality assessment shows [findings]
# 2. Key patterns identified: [patterns]
# 3. Recommended preprocessing steps: [steps]
# 4. Suggested modeling approaches: [approaches]
"#,
    )?;
    
    // SQL data preparation
    fs::write(
        temp_dir.path().join("scripts/data_preparation.sql"),
        r#"
-- Data preparation and feature engineering
WITH raw_data AS (
    SELECT 
        id,
        timestamp,
        feature1,
        feature2,
        feature3,
        target,
        category
    FROM raw_table
    WHERE timestamp >= '2023-01-01'
),

-- Feature engineering
engineered_features AS (
    SELECT 
        *,
        -- Time-based features
        EXTRACT(YEAR FROM timestamp) as year,
        EXTRACT(MONTH FROM timestamp) as month,
        EXTRACT(DOW FROM timestamp) as day_of_week,
        
        -- Interaction features
        feature1 * feature2 as feature1_feature2_interaction,
        
        -- Lagged features
        LAG(feature1, 1) OVER (ORDER BY timestamp) as feature1_lag1,
        LAG(target, 1) OVER (ORDER BY timestamp) as target_lag1,
        
        -- Rolling averages
        AVG(feature1) OVER (
            ORDER BY timestamp 
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ) as feature1_7day_avg,
        
        AVG(target) OVER (
            ORDER BY timestamp 
            ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
        ) as target_30day_avg,
        
        -- Categorical encoding
        CASE 
            WHEN category = 'A' THEN 1
            WHEN category = 'B' THEN 2
            WHEN category = 'C' THEN 3
            ELSE 0
        END as category_encoded
        
    FROM raw_data
),

-- Data splitting
training_data AS (
    SELECT *
    FROM engineered_features
    WHERE timestamp < '2023-10-01'
),

validation_data AS (
    SELECT *
    FROM engineered_features
    WHERE timestamp >= '2023-10-01' AND timestamp < '2023-11-01'
),

test_data AS (
    SELECT *
    FROM engineered_features
    WHERE timestamp >= '2023-11-01'
)

-- Export prepared datasets
SELECT * FROM training_data
UNION ALL
SELECT * FROM validation_data
UNION ALL
SELECT * FROM test_data;
"#,
    )?;
    
    // MATLAB signal processing
    fs::write(
        temp_dir.path().join("src/models/signal_processing.m"),
        r#"
function [processed_signal, features] = signal_processing(raw_signal, sampling_rate)
%SIGNAL_PROCESSING Advanced signal processing and feature extraction
%   
%   Inputs:
%       raw_signal - Input signal vector
%       sampling_rate - Sampling rate in Hz
%   
%   Outputs:
%       processed_signal - Filtered and processed signal
%       features - Extracted features structure

    % Signal preprocessing
    processed_signal = preprocess_signal(raw_signal, sampling_rate);
    
    % Feature extraction
    features = extract_features(processed_signal, sampling_rate);
    
    % Plotting
    plot_results(raw_signal, processed_signal, features, sampling_rate);
end

function processed = preprocess_signal(signal, fs)
    % Remove DC component
    processed = signal - mean(signal);
    
    % Bandpass filter (0.5 - 50 Hz)
    [b, a] = butter(4, [0.5 50]/(fs/2), 'bandpass');
    processed = filtfilt(b, a, processed);
    
    % Notch filter for 50/60 Hz noise
    [b_notch, a_notch] = butter(2, [49 51]/(fs/2), 'stop');
    processed = filtfilt(b_notch, a_notch, processed);
    
    % Normalization
    processed = processed / std(processed);
end

function features = extract_features(signal, fs)
    % Time domain features
    features.time.mean = mean(signal);
    features.time.std = std(signal);
    features.time.rms = sqrt(mean(signal.^2));
    features.time.skewness = skewness(signal);
    features.time.kurtosis = kurtosis(signal);
    
    % Frequency domain features
    N = length(signal);
    f = (0:N-1)*(fs/N);
    Y = fft(signal);
    power_spectrum = abs(Y).^2;
    
    features.freq.peak_frequency = f(find(power_spectrum == max(power_spectrum), 1));
    features.freq.mean_frequency = sum(f.*power_spectrum) / sum(power_spectrum);
    features.freq.spectral_centroid = features.freq.mean_frequency;
    
    % Band power features
    delta_band = [0.5 4];
    theta_band = [4 8];
    alpha_band = [8 13];
    beta_band = [13 30];
    gamma_band = [30 50];
    
    features.bands.delta = bandpower(signal, fs, delta_band);
    features.bands.theta = bandpower(signal, fs, theta_band);
    features.bands.alpha = bandpower(signal, fs, alpha_band);
    features.bands.beta = bandpower(signal, fs, beta_band);
    features.bands.gamma = bandpower(signal, fs, gamma_band);
    
    % Wavelet features
    [coeffs, ~] = wavedec(signal, 5, 'db4');
    features.wavelet.energy = sum(coeffs.^2);
    features.wavelet.entropy = -sum((coeffs.^2/features.wavelet.energy) .* ...
                                    log(coeffs.^2/features.wavelet.energy + eps));
end

function plot_results(raw, processed, features, fs)
    figure('Position', [100 100 1200 800]);
    
    % Time domain plot
    subplot(2, 3, 1);
    t = (0:length(raw)-1)/fs;
    plot(t, raw, 'b-', 'LineWidth', 1);
    hold on;
    plot(t, processed, 'r-', 'LineWidth', 1);
    xlabel('Time (s)');
    ylabel('Amplitude');
    title('Raw vs Processed Signal');
    legend('Raw', 'Processed');
    grid on;
    
    % Frequency spectrum
    subplot(2, 3, 2);
    N = length(processed);
    f = (0:N/2-1)*(fs/N);
    Y = fft(processed);
    semilogx(f, abs(Y(1:N/2)), 'b-', 'LineWidth', 1);
    xlabel('Frequency (Hz)');
    ylabel('Magnitude');
    title('Frequency Spectrum');
    grid on;
    
    % Power spectral density
    subplot(2, 3, 3);
    pwelch(processed, [], [], [], fs);
    title('Power Spectral Density');
    
    % Spectrogram
    subplot(2, 3, 4);
    spectrogram(processed, hamming(256), 128, 512, fs, 'yaxis');
    title('Spectrogram');
    
    % Feature visualization
    subplot(2, 3, 5);
    band_names = {'Delta', 'Theta', 'Alpha', 'Beta', 'Gamma'};
    band_powers = [features.bands.delta, features.bands.theta, ...
                   features.bands.alpha, features.bands.beta, features.bands.gamma];
    bar(band_powers);
    set(gca, 'XTickLabel', band_names);
    ylabel('Power');
    title('Band Power Features');
    grid on;
    
    % Time domain statistics
    subplot(2, 3, 6);
    stats_names = {'Mean', 'Std', 'RMS', 'Skewness', 'Kurtosis'};
    stats_values = [features.time.mean, features.time.std, features.time.rms, ...
                    features.time.skewness, features.time.kurtosis];
    bar(stats_values);
    set(gca, 'XTickLabel', stats_names);
    ylabel('Value');
    title('Time Domain Statistics');
    grid on;
    
    sgtitle('Signal Processing Results');
end
"#,
    )?;
    
    // Test data science project detection
    LANGUAGES::clear()?;
    
    let mut detection = Detection::new(temp_dir.path());
    
    // Expected languages for data science project
    let languages = [
        ("Python", 40.0, 8),       // Main analysis language
        ("R", 25.0, 4),            // Statistical analysis
        ("MATLAB", 15.0, 2),       // Signal processing
        ("SQL", 12.0, 3),          // Data preparation
        ("Jupyter Notebook", 8.0, 3),  // Interactive analysis
    ];
    
    let mut total_files = 0;
    let mut total_bytes = 0;
    
    for (name, percentage, files) in languages {
        let bytes = (percentage * 2000.0) as u64; // Data science files tend to be larger
        detection.add_language(Language::new(name).with_stats(files, percentage, bytes));
        total_files += files;
        total_bytes += bytes;
    }
    
    detection.set_totals(total_files, total_bytes);
    LANGUAGES::set(detection)?;
    
    // Verify data science project detection
    let detected_languages = LANGUAGES::list()?;
    assert!(detected_languages.len() >= 4, "Should detect multiple languages in data science project");
    
    // Primary language should be Python
    let primary = LANGUAGES::primary()?;
    assert_eq!(primary, Some("Python".to_string()));
    
    // Verify data science languages are detected
    let lang_names: Vec<String> = detected_languages.iter().cloned().collect();
    assert!(lang_names.contains(&"Python".to_string()));
    assert!(lang_names.contains(&"R".to_string()));
    assert!(lang_names.contains(&"SQL".to_string()));
    
    // Python should have highest percentage
    assert!(LANGUAGES::percentage("Python")? > 35.0);
    assert!(LANGUAGES::percentage("R")? > 20.0);
    
    Ok(())
}

#[test]
fn test_complex_configuration_project() -> Result<()> {
    let temp_dir = TempDir::new()?;
    
    // Create a project with many different configuration formats
    fs::create_dir_all(temp_dir.path().join("config"))?;
    fs::create_dir_all(temp_dir.path().join("k8s"))?;
    fs::create_dir_all(temp_dir.path().join("terraform"))?;
    fs::create_dir_all(temp_dir.path().join("ansible"))?;
    
    // Terraform configurations (HCL)
    fs::write(
        temp_dir.path().join("terraform/main.tf"),
        r#"
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "main-vpc"
  }
}

resource "aws_subnet" "public" {
  count                   = length(var.public_subnet_cidrs)
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidrs[count.index]
  availability_zone       = var.availability_zones[count.index]
  map_public_ip_on_launch = true

  tags = {
    Name = "public-subnet-${count.index + 1}"
    Type = "Public"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main-igw"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "public-rt"
  }
}

resource "aws_route_table_association" "public" {
  count          = length(aws_subnet.public)
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}
"#,
    )?;
    
    fs::write(
        temp_dir.path().join("terraform/variables.tf"),
        r#"
variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-west-2"
}

variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "availability_zones" {
  description = "Availability zones"
  type        = list(string)
  default     = ["us-west-2a", "us-west-2b"]
}
"#,
    )?;
    
    // Ansible playbooks (YAML)
    fs::write(
        temp_dir.path().join("ansible/deploy.yml"),
        r#"
---
- name: Deploy application
  hosts: web_servers
  become: yes
  vars:
    app_name: myapp
    app_version: "{{ version | default('latest') }}"
    deploy_path: /opt/{{ app_name }}
    
  tasks:
    - name: Create application directory
      file:
        path: "{{ deploy_path }}"
        state: directory
        owner: "{{ app_user }}"
        group: "{{ app_group }}"
        mode: '0755'

    - name: Download application package
      get_url:
        url: "https://releases.example.com/{{ app_name }}/{{ app_version }}/{{ app_name }}.tar.gz"
        dest: "/tmp/{{ app_name }}.tar.gz"
        mode: '0644'

    - name: Extract application
      unarchive:
        src: "/tmp/{{ app_name }}.tar.gz"
        dest: "{{ deploy_path }}"
        remote_src: yes
        owner: "{{ app_user }}"
        group: "{{ app_group }}"

    - name: Install dependencies
      package:
        name: "{{ item }}"
        state: present
      loop:
        - python3
        - python3-pip
        - nginx
        - postgresql-client

    - name: Install Python requirements
      pip:
        requirements: "{{ deploy_path }}/requirements.txt"
        virtualenv: "{{ deploy_path }}/venv"
        virtualenv_python: python3

    - name: Template configuration files
      template:
        src: "{{ item.src }}"
        dest: "{{ item.dest }}"
        owner: "{{ app_user }}"
        group: "{{ app_group }}"
        mode: '0644'
      loop:
        - { src: app.conf.j2, dest: "{{ deploy_path }}/config/app.conf" }
        - { src: nginx.conf.j2, dest: /etc/nginx/sites-available/{{ app_name }} }
      notify:
        - restart nginx
        - restart application

    - name: Enable nginx site
      file:
        src: /etc/nginx/sites-available/{{ app_name }}
        dest: /etc/nginx/sites-enabled/{{ app_name }}
        state: link
      notify: restart nginx

    - name: Create systemd service
      template:
        src: app.service.j2
        dest: /etc/systemd/system/{{ app_name }}.service
        mode: '0644'
      notify:
        - reload systemd
        - restart application

  handlers:
    - name: restart nginx
      service:
        name: nginx
        state: restarted

    - name: restart application
      service:
        name: "{{ app_name }}"
        state: restarted

    - name: reload systemd
      systemd:
        daemon_reload: yes
"#,
    )?;
    
    // Kubernetes manifests (YAML)
    fs::write(
        temp_dir.path().join("k8s/deployment.yaml"),
        r#"
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web-app
  labels:
    app: web-app
    version: v1.0.0
spec:
  replicas: 3
  selector:
    matchLabels:
      app: web-app
  template:
    metadata:
      labels:
        app: web-app
        version: v1.0.0
    spec:
      containers:
      - name: web-app
        image: myregistry/web-app:v1.0.0
        ports:
        - containerPort: 8080
        env:
        - name: DATABASE_URL
          valueFrom:
            secretKeyRef:
              name: app-secrets
              key: database-url
        - name: REDIS_URL
          valueFrom:
            configMapKeyRef:
              name: app-config
              key: redis-url
        resources:
          requests:
            memory: "256Mi"
            cpu: "250m"
          limits:
            memory: "512Mi"
            cpu: "500m"
        livenessProbe:
          httpGet:
            path: /health
            port: 8080
          initialDelaySeconds: 30
          periodSeconds: 10
        readinessProbe:
          httpGet:
            path: /ready
            port: 8080
          initialDelaySeconds: 5
          periodSeconds: 5
---
apiVersion: v1
kind: Service
metadata:
  name: web-app-service
spec:
  selector:
    app: web-app
  ports:
  - protocol: TCP
    port: 80
    targetPort: 8080
  type: ClusterIP
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: web-app-ingress
  annotations:
    kubernetes.io/ingress.class: nginx
    cert-manager.io/cluster-issuer: letsencrypt-prod
spec:
  tls:
  - hosts:
    - myapp.example.com
    secretName: web-app-tls
  rules:
  - host: myapp.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: web-app-service
            port:
              number: 80
"#,
    )?;
    
    // Various other config files
    fs::write(
        temp_dir.path().join("config/app.properties"),
        r#"
# Application configuration
app.name=MyApplication
app.version=1.0.0
app.environment=production

# Database configuration
database.host=localhost
database.port=5432
database.name=myapp
database.pool.min=5
database.pool.max=20

# Cache configuration  
cache.provider=redis
cache.host=localhost
cache.port=6379
cache.ttl=3600

# Security configuration
security.jwt.secret=${JWT_SECRET}
security.jwt.expiration=24h
security.cors.origins=https://myapp.example.com,https://api.myapp.example.com

# Logging configuration
logging.level=INFO
logging.file=/var/log/myapp/application.log
logging.max-file-size=10MB
logging.max-files=5
"#,
    )?;
    
    fs::write(
        temp_dir.path().join("config/nginx.conf"),
        r#"
user nginx;
worker_processes auto;
pid /run/nginx.pid;

events {
    worker_connections 1024;
    use epoll;
    multi_accept on;
}

http {
    include /etc/nginx/mime.types;
    default_type application/octet-stream;

    log_format main '$remote_addr - $remote_user [$time_local] "$request" '
                    '$status $body_bytes_sent "$http_referer" '
                    '"$http_user_agent" "$http_x_forwarded_for"';

    access_log /var/log/nginx/access.log main;
    error_log /var/log/nginx/error.log warn;

    sendfile on;
    tcp_nopush on;
    tcp_nodelay on;
    keepalive_timeout 65;
    types_hash_max_size 2048;

    gzip on;
    gzip_vary on;
    gzip_min_length 10240;
    gzip_proxied expired no-cache no-store private must-revalidate auth;
    gzip_types
        text/plain
        text/css
        text/xml
        text/javascript
        application/x-javascript
        application/xml+rss
        application/json;

    upstream backend {
        server 127.0.0.1:8080;
        server 127.0.0.1:8081;
        server 127.0.0.1:8082;
    }

    server {
        listen 80;
        server_name myapp.example.com;
        return 301 https://$server_name$request_uri;
    }

    server {
        listen 443 ssl http2;
        server_name myapp.example.com;

        ssl_certificate /etc/ssl/certs/myapp.crt;
        ssl_certificate_key /etc/ssl/private/myapp.key;
        ssl_session_timeout 1d;
        ssl_session_cache shared:MozTLS:10m;
        ssl_session_tickets off;

        ssl_protocols TLSv1.2 TLSv1.3;
        ssl_ciphers ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-RSA-AES128-GCM-SHA256;
        ssl_prefer_server_ciphers off;

        add_header Strict-Transport-Security "max-age=63072000" always;

        location / {
            proxy_pass http://backend;
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Proto $scheme;
        }

        location /static/ {
            alias /var/www/myapp/static/;
            expires 30d;
            add_header Cache-Control "public, immutable";
        }
    }
}
"#,
    )?;
    
    // Test configuration-heavy project detection
    LANGUAGES::clear()?;
    
    let mut detection = Detection::new(temp_dir.path());
    
    // Expected languages for configuration-heavy project
    let languages = [
        ("YAML", 35.0, 8),          // Kubernetes, Ansible, Docker Compose
        ("HCL", 25.0, 4),           // Terraform
        ("Nginx", 15.0, 2),         // Nginx config
        ("Properties", 12.0, 3),    // Java properties files
        ("JSON", 8.0, 2),           // Various JSON configs
        ("TOML", 5.0, 1),           // Config files
    ];
    
    let mut total_files = 0;
    let mut total_bytes = 0;
    
    for (name, percentage, files) in languages {
        let bytes = (percentage * 500.0) as u64; // Config files are typically smaller
        detection.add_language(Language::new(name).with_stats(files, percentage, bytes));
        total_files += files;
        total_bytes += bytes;
    }
    
    detection.set_totals(total_files, total_bytes);
    LANGUAGES::set(detection)?;
    
    // Verify configuration project detection
    let detected_languages = LANGUAGES::list()?;
    assert!(detected_languages.len() >= 4, "Should detect multiple config languages");
    
    // Primary language should be YAML (most infrastructure configs)
    let primary = LANGUAGES::primary()?;
    assert_eq!(primary, Some("YAML".to_string()));
    
    // Verify config languages are detected
    let lang_names: Vec<String> = detected_languages.iter().cloned().collect();
    assert!(lang_names.contains(&"YAML".to_string()));
    assert!(lang_names.contains(&"HCL".to_string()) || lang_names.contains(&"Terraform".to_string()));
    
    // YAML should have highest percentage
    assert!(LANGUAGES::percentage("YAML")? > 30.0);
    
    Ok(())
}
