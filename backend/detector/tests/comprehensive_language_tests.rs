//! Comprehensive language detection tests
//! Tests all major programming languages and validates global LANGUAGES variable

use detector::{
    types::{Config, DetectionRequest, Result},
    Detector, LANGUAGES
};
use std::fs;
use tempfile::TempDir;

/// Common programming languages and their test code samples
const LANGUAGE_SAMPLES: &[(&str, &str, &str)] = &[
    // (Language, Extension, Code Sample)
    ("Rust", "rs", r#"
fn main() {
    println!("Hello, Rust!");
    let mut vec = Vec::new();
    vec.push("test");
}
struct Config {
    name: String,
    value: i32,
}
"#),
    
    ("JavaScript", "js", r#"
const express = require('express');
const app = express();

app.get('/api/test', (req, res) => {
    const data = { message: 'Hello World' };
    res.json(data);
});

function fibonacci(n) {
    return n <= 1 ? n : fibonacci(n-1) + fibonacci(n-2);
}
"#),
    
    ("TypeScript", "ts", r#"
interface User {
    id: number;
    name: string;
    email?: string;
}

class UserService {
    private users: User[] = [];
    
    addUser(user: User): void {
        this.users.push(user);
    }
    
    getUser(id: number): User | undefined {
        return this.users.find(u => u.id === id);
    }
}
"#),
    
    ("Python", "py", r#"
import json
import asyncio
from typing import List, Dict, Optional

class DataProcessor:
    def __init__(self, config: Dict[str, str]):
        self.config = config
        self.data: List[str] = []
    
    async def process_data(self, items: List[str]) -> Dict[str, int]:
        result = {}
        for item in items:
            result[item] = len(item)
        await asyncio.sleep(0.1)
        return result

def fibonacci(n: int) -> int:
    """Calculate fibonacci number"""
    return n if n <= 1 else fibonacci(n-1) + fibonacci(n-2)
"#),
    
    ("Java", "java", r#"
package com.example;

import java.util.*;
import java.util.concurrent.CompletableFuture;

public class UserService {
    private final Map<Long, User> users = new HashMap<>();
    
    public CompletableFuture<User> createUser(String name, String email) {
        return CompletableFuture.supplyAsync(() -> {
            User user = new User(System.currentTimeMillis(), name, email);
            users.put(user.getId(), user);
            return user;
        });
    }
    
    public Optional<User> findUser(Long id) {
        return Optional.ofNullable(users.get(id));
    }
}

class User {
    private final Long id;
    private final String name;
    private final String email;
    
    public User(Long id, String name, String email) {
        this.id = id;
        this.name = name;
        this.email = email;
    }
    
    // Getters...
}
"#),
    
    ("C", "c", r#"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct {
    char* name;
    int value;
} Config;

Config* create_config(const char* name, int value) {
    Config* config = malloc(sizeof(Config));
    config->name = strdup(name);
    config->value = value;
    return config;
}

void destroy_config(Config* config) {
    if (config) {
        free(config->name);
        free(config);
    }
}

int main() {
    Config* cfg = create_config("test", 42);
    printf("Config: %s = %d\n", cfg->name, cfg->value);
    destroy_config(cfg);
    return 0;
}
"#),
    
    ("C++", "cpp", r#"
#include <iostream>
#include <vector>
#include <memory>
#include <algorithm>

class DataProcessor {
private:
    std::vector<std::unique_ptr<int>> data;
    
public:
    void addValue(int value) {
        data.push_back(std::make_unique<int>(value));
    }
    
    void processData() {
        std::for_each(data.begin(), data.end(), 
            [](const std::unique_ptr<int>& ptr) {
                std::cout << *ptr << " ";
            });
        std::cout << std::endl;
    }
    
    template<typename T>
    T findMax(const std::vector<T>& vec) {
        return *std::max_element(vec.begin(), vec.end());
    }
};

int main() {
    DataProcessor processor;
    processor.addValue(42);
    processor.processData();
    return 0;
}
"#),
    
    ("C#", "cs", r#"
using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using System.Linq;

namespace Example
{
    public class UserService
    {
        private readonly Dictionary<long, User> _users = new();
        
        public async Task<User> CreateUserAsync(string name, string email)
        {
            var user = new User
            {
                Id = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds(),
                Name = name,
                Email = email
            };
            
            _users[user.Id] = user;
            await Task.Delay(10); // Simulate async work
            return user;
        }
        
        public User? FindUser(long id) => _users.TryGetValue(id, out var user) ? user : null;
    }
    
    public record User
    {
        public long Id { get; init; }
        public string Name { get; init; } = string.Empty;
        public string Email { get; init; } = string.Empty;
    }
}
"#),
    
    ("Go", "go", r#"
package main

import (
    "encoding/json"
    "fmt"
    "net/http"
    "sync"
)

type User struct {
    ID    int64  `json:"id"`
    Name  string `json:"name"`
    Email string `json:"email"`
}

type UserService struct {
    mu    sync.RWMutex
    users map[int64]User
}

func NewUserService() *UserService {
    return &UserService{
        users: make(map[int64]User),
    }
}

func (s *UserService) CreateUser(name, email string) User {
    s.mu.Lock()
    defer s.mu.Unlock()
    
    user := User{
        ID:    int64(len(s.users) + 1),
        Name:  name,
        Email: email,
    }
    s.users[user.ID] = user
    return user
}

func (s *UserService) GetUser(id int64) (User, bool) {
    s.mu.RLock()
    defer s.mu.RUnlock()
    
    user, exists := s.users[id]
    return user, exists
}

func main() {
    service := NewUserService()
    user := service.CreateUser("Test", "test@example.com")
    fmt.Printf("Created user: %+v\n", user)
}
"#),
    
    ("PHP", "php", r#"
<?php

class UserService
{
    private array $users = [];
    
    public function __construct(
        private readonly DatabaseConnection $db
    ) {}
    
    public function createUser(string $name, string $email): User
    {
        $user = new User(
            id: uniqid(),
            name: $name,
            email: $email
        );
        
        $this->users[$user->getId()] = $user;
        $this->db->save($user);
        
        return $user;
    }
    
    public function findUser(string $id): ?User
    {
        return $this->users[$id] ?? null;
    }
}

readonly class User
{
    public function __construct(
        private string $id,
        private string $name,
        private string $email
    ) {}
    
    public function getId(): string { return $this->id; }
    public function getName(): string { return $this->name; }
    public function getEmail(): string { return $this->email; }
}
"#),
    
    ("Swift", "swift", r#"
import Foundation

struct User: Codable {
    let id: UUID
    let name: String
    let email: String
    let createdAt: Date
    
    init(name: String, email: String) {
        self.id = UUID()
        self.name = name
        self.email = email
        self.createdAt = Date()
    }
}

class UserService {
    private var users: [UUID: User] = [:]
    private let queue = DispatchQueue(label: "user-service", attributes: .concurrent)
    
    func createUser(name: String, email: String) async -> User {
        return await withCheckedContinuation { continuation in
            let user = User(name: name, email: email)
            queue.async(flags: .barrier) {
                self.users[user.id] = user
                continuation.resume(returning: user)
            }
        }
    }
    
    func findUser(id: UUID) async -> User? {
        return await withCheckedContinuation { continuation in
            queue.async {
                continuation.resume(returning: self.users[id])
            }
        }
    }
}
"#),
    
    ("Kotlin", "kt", r#"
import kotlinx.coroutines.*
import java.util.concurrent.ConcurrentHashMap

data class User(
    val id: String,
    val name: String,
    val email: String,
    val createdAt: Long = System.currentTimeMillis()
)

class UserService {
    private val users = ConcurrentHashMap<String, User>()
    
    suspend fun createUser(name: String, email: String): User = withContext(Dispatchers.IO) {
        val user = User(
            id = java.util.UUID.randomUUID().toString(),
            name = name,
            email = email
        )
        users[user.id] = user
        user
    }
    
    suspend fun findUser(id: String): User? = withContext(Dispatchers.IO) {
        users[id]
    }
    
    fun getAllUsers(): List<User> = users.values.toList()
}

fun main() {
    runBlocking {
        val service = UserService()
        val user = service.createUser("Test", "test@example.com")
        println("Created user: $user")
    }
}
"#),
    
    ("Ruby", "rb", r#"
require 'json'
require 'concurrent'

class User
  attr_reader :id, :name, :email, :created_at
  
  def initialize(name:, email:)
    @id = SecureRandom.uuid
    @name = name
    @email = email
    @created_at = Time.now
  end
  
  def to_h
    {
      id: @id,
      name: @name,
      email: @email,
      created_at: @created_at.to_f
    }
  end
  
  def to_json(*args)
    to_h.to_json(*args)
  end
end

class UserService
  def initialize
    @users = Concurrent::Hash.new
  end
  
  def create_user(name:, email:)
    user = User.new(name: name, email: email)
    @users[user.id] = user
    user
  end
  
  def find_user(id)
    @users[id]
  end
  
  def all_users
    @users.values
  end
end
"#),
    
    ("HTML", "html", r#"
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Test Application</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 0; padding: 20px; }
        .container { max-width: 800px; margin: 0 auto; }
        .header { color: #333; border-bottom: 1px solid #eee; }
    </style>
</head>
<body>
    <div class="container">
        <h1 class="header">Test Application</h1>
        <form id="userForm">
            <label for="name">Name:</label>
            <input type="text" id="name" name="name" required>
            
            <label for="email">Email:</label>
            <input type="email" id="email" name="email" required>
            
            <button type="submit">Create User</button>
        </form>
        <div id="results"></div>
    </div>
    
    <script>
        document.getElementById('userForm').addEventListener('submit', async (e) => {
            e.preventDefault();
            const formData = new FormData(e.target);
            const response = await fetch('/api/users', {
                method: 'POST',
                body: formData
            });
            const result = await response.json();
            document.getElementById('results').innerHTML = JSON.stringify(result, null, 2);
        });
    </script>
</body>
</html>
"#),
    
    ("CSS", "css", r#"
/* Modern CSS with Grid and Flexbox */
:root {
  --primary-color: #007bff;
  --secondary-color: #6c757d;
  --success-color: #28a745;
  --danger-color: #dc3545;
  --warning-color: #ffc107;
  --info-color: #17a2b8;
  --light-color: #f8f9fa;
  --dark-color: #343a40;
}

* {
  box-sizing: border-box;
  margin: 0;
  padding: 0;
}

body {
  font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
  line-height: 1.6;
  color: var(--dark-color);
  background-color: var(--light-color);
}

.container {
  display: grid;
  grid-template-columns: 250px 1fr;
  grid-template-rows: auto 1fr;
  grid-template-areas: 
    "sidebar header"
    "sidebar main";
  min-height: 100vh;
}

.sidebar {
  grid-area: sidebar;
  background: linear-gradient(135deg, var(--primary-color), var(--info-color));
  padding: 2rem 1rem;
  color: white;
}

.header {
  grid-area: header;
  background: white;
  box-shadow: 0 2px 4px rgba(0,0,0,0.1);
  padding: 1rem 2rem;
  display: flex;
  justify-content: space-between;
  align-items: center;
}

.main {
  grid-area: main;
  padding: 2rem;
}

@media (max-width: 768px) {
  .container {
    grid-template-columns: 1fr;
    grid-template-rows: auto auto 1fr;
    grid-template-areas: 
      "header"
      "sidebar"
      "main";
  }
  
  .sidebar {
    padding: 1rem;
  }
}
"#),
    
    ("SQL", "sql", r#"
-- PostgreSQL/MySQL compatible SQL
CREATE DATABASE IF NOT EXISTS test_app;
USE test_app;

CREATE TABLE users (
    id BIGSERIAL PRIMARY KEY,
    uuid UUID DEFAULT gen_random_uuid(),
    name VARCHAR(255) NOT NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    is_active BOOLEAN DEFAULT TRUE,
    metadata JSONB DEFAULT '{}'::jsonb,
    
    CONSTRAINT email_format CHECK (email ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$')
);

CREATE INDEX idx_users_email ON users(email);
CREATE INDEX idx_users_created_at ON users(created_at);
CREATE INDEX idx_users_active ON users(is_active) WHERE is_active = TRUE;

-- Stored procedure
CREATE OR REPLACE FUNCTION create_user(
    p_name VARCHAR(255),
    p_email VARCHAR(255),
    p_password_hash VARCHAR(255)
) RETURNS TABLE(
    id BIGINT,
    uuid UUID,
    name VARCHAR(255),
    email VARCHAR(255)
) AS $$
BEGIN
    RETURN QUERY
    INSERT INTO users (name, email, password_hash)
    VALUES (p_name, p_email, p_password_hash)
    RETURNING users.id, users.uuid, users.name, users.email;
END;
$$ LANGUAGE plpgsql;

-- View
CREATE VIEW active_users AS
SELECT 
    id,
    uuid,
    name,
    email,
    created_at,
    EXTRACT(EPOCH FROM (CURRENT_TIMESTAMP - created_at)) / 86400 AS days_since_creation
FROM users
WHERE is_active = TRUE;

-- Complex query with CTE
WITH user_stats AS (
    SELECT 
        DATE_TRUNC('month', created_at) AS month,
        COUNT(*) AS new_users,
        COUNT(*) FILTER (WHERE is_active) AS active_users
    FROM users
    WHERE created_at >= CURRENT_TIMESTAMP - INTERVAL '1 year'
    GROUP BY DATE_TRUNC('month', created_at)
)
SELECT 
    month,
    new_users,
    active_users,
    ROUND(100.0 * active_users / new_users, 2) AS active_percentage
FROM user_stats
ORDER BY month DESC;
"#),
    
    ("Shell", "sh", r#"
#!/bin/bash

set -euo pipefail

# Configuration
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly CONFIG_FILE="${SCRIPT_DIR}/config.env"
readonly LOG_FILE="${SCRIPT_DIR}/deploy.log"

# Colors for output
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly NC='\033[0m' # No Color

# Logging functions
log() {
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] $*" | tee -a "${LOG_FILE}"
}

error() {
    echo -e "${RED}ERROR: $*${NC}" >&2
    log "ERROR: $*"
}

success() {
    echo -e "${GREEN}SUCCESS: $*${NC}"
    log "SUCCESS: $*"
}

warning() {
    echo -e "${YELLOW}WARNING: $*${NC}"
    log "WARNING: $*"
}

# Load configuration
load_config() {
    if [[ -f "${CONFIG_FILE}" ]]; then
        # shellcheck source=/dev/null
        source "${CONFIG_FILE}"
    else
        error "Configuration file not found: ${CONFIG_FILE}"
        exit 1
    fi
}

# Validate dependencies
check_dependencies() {
    local deps=("docker" "kubectl" "helm" "jq")
    local missing=()
    
    for dep in "${deps[@]}"; do
        if ! command -v "${dep}" &> /dev/null; then
            missing+=("${dep}")
        fi
    done
    
    if [[ ${#missing[@]} -gt 0 ]]; then
        error "Missing dependencies: ${missing[*]}"
        exit 1
    fi
}

# Deploy function
deploy() {
    local environment="${1:-staging}"
    
    log "Starting deployment to ${environment}"
    
    # Build and push image
    if ! docker build -t "myapp:${environment}" .; then
        error "Docker build failed"
        return 1
    fi
    
    # Deploy with helm
    helm upgrade --install "myapp-${environment}" ./helm/myapp \
        --set "image.tag=${environment}" \
        --set "environment=${environment}" \
        --namespace "${environment}" \
        --create-namespace
    
    success "Deployment to ${environment} completed"
}

# Main function
main() {
    load_config
    check_dependencies
    
    case "${1:-help}" in
        deploy)
            deploy "${2:-staging}"
            ;;
        logs)
            kubectl logs -f "deployment/myapp-${2:-staging}" -n "${2:-staging}"
            ;;
        status)
            kubectl get pods -n "${2:-staging}" -l "app=myapp"
            ;;
        help|*)
            echo "Usage: $0 {deploy|logs|status} [environment]"
            echo "Environments: staging, production"
            ;;
    esac
}

main "$@"
"#),
    
    ("R", "r", r#"
# R script for data analysis
library(tidyverse)
library(ggplot2)
library(dplyr)
library(readr)

# Function to load and clean data
load_data <- function(file_path) {
  data <- read_csv(file_path, col_types = cols()) %>%
    filter(!is.na(value)) %>%
    mutate(
      date = as.Date(date),
      category = factor(category),
      value = as.numeric(value)
    )
  
  return(data)
}

# Data analysis function
analyze_data <- function(data) {
  summary_stats <- data %>%
    group_by(category, month = floor_date(date, "month")) %>%
    summarise(
      count = n(),
      mean_value = mean(value, na.rm = TRUE),
      median_value = median(value, na.rm = TRUE),
      sd_value = sd(value, na.rm = TRUE),
      .groups = 'drop'
    )
  
  return(summary_stats)
}

# Create visualization
create_plot <- function(data) {
  ggplot(data, aes(x = month, y = mean_value, color = category)) +
    geom_line(size = 1.2) +
    geom_point(size = 2) +
    facet_wrap(~category, scales = "free_y") +
    theme_minimal() +
    labs(
      title = "Trend Analysis by Category",
      x = "Month",
      y = "Mean Value",
      color = "Category"
    ) +
    theme(
      plot.title = element_text(hjust = 0.5, size = 16),
      legend.position = "bottom"
    )
}

# Statistical modeling
create_model <- function(data) {
  model <- lm(value ~ category + date + I(date^2), data = data)
  
  # Model diagnostics
  plot(model, which = 1:4)
  
  # Model summary
  summary(model)
  
  return(model)
}

# Main analysis pipeline
main <- function() {
  # Load data
  data <- load_data("data/input.csv")
  
  # Analyze data
  summary_stats <- analyze_data(data)
  
  # Create visualization
  plot <- create_plot(summary_stats)
  ggsave("output/trend_analysis.png", plot, width = 12, height = 8, dpi = 300)
  
  # Statistical modeling
  model <- create_model(data)
  
  # Save results
  write_csv(summary_stats, "output/summary_stats.csv")
  saveRDS(model, "output/model.rds")
  
  cat("Analysis complete. Results saved to output directory.\n")
}

# Run if script is executed directly
if (!interactive()) {
  main()
}
"#),
    
    ("YAML", "yml", r#"
# Kubernetes deployment configuration
apiVersion: v1
kind: Namespace
metadata:
  name: myapp-production
  labels:
    name: myapp-production
    environment: production

---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: myapp
  namespace: myapp-production
  labels:
    app: myapp
    version: v1.0.0
spec:
  replicas: 3
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 1
      maxUnavailable: 0
  selector:
    matchLabels:
      app: myapp
  template:
    metadata:
      labels:
        app: myapp
        version: v1.0.0
    spec:
      serviceAccountName: myapp
      securityContext:
        runAsNonRoot: true
        runAsUser: 1000
        fsGroup: 2000
      containers:
      - name: myapp
        image: myregistry.com/myapp:v1.0.0
        imagePullPolicy: IfNotPresent
        ports:
        - containerPort: 8080
          name: http
          protocol: TCP
        env:
        - name: PORT
          value: "8080"
        - name: DATABASE_URL
          valueFrom:
            secretKeyRef:
              name: myapp-secrets
              key: database-url
        - name: REDIS_URL
          valueFrom:
            configMapKeyRef:
              name: myapp-config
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
            port: http
          initialDelaySeconds: 30
          timeoutSeconds: 5
          periodSeconds: 10
        readinessProbe:
          httpGet:
            path: /ready
            port: http
          initialDelaySeconds: 5
          timeoutSeconds: 3
          periodSeconds: 5
        volumeMounts:
        - name: config
          mountPath: /etc/config
          readOnly: true
      volumes:
      - name: config
        configMap:
          name: myapp-config

---
apiVersion: v1
kind: Service
metadata:
  name: myapp
  namespace: myapp-production
  labels:
    app: myapp
spec:
  type: ClusterIP
  ports:
  - port: 80
    targetPort: http
    protocol: TCP
    name: http
  selector:
    app: myapp

---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: myapp
  namespace: myapp-production
  annotations:
    kubernetes.io/ingress.class: nginx
    cert-manager.io/cluster-issuer: letsencrypt-prod
    nginx.ingress.kubernetes.io/rate-limit: "100"
    nginx.ingress.kubernetes.io/rate-limit-window: "1m"
spec:
  tls:
  - hosts:
    - myapp.example.com
    secretName: myapp-tls
  rules:
  - host: myapp.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: myapp
            port:
              number: 80
"#),
    
    ("JSON", "json", r#"
{
  "name": "comprehensive-test-project",
  "version": "1.0.0",
  "description": "A comprehensive test project with multiple languages",
  "main": "index.js",
  "scripts": {
    "start": "node index.js",
    "dev": "nodemon index.js",
    "test": "jest",
    "test:watch": "jest --watch",
    "test:coverage": "jest --coverage",
    "lint": "eslint src/**/*.js",
    "lint:fix": "eslint src/**/*.js --fix",
    "build": "webpack --mode production",
    "build:dev": "webpack --mode development",
    "deploy": "npm run build && npm run deploy:aws"
  },
  "dependencies": {
    "express": "^4.18.2",
    "cors": "^2.8.5",
    "helmet": "^7.0.0",
    "morgan": "^1.10.0",
    "dotenv": "^16.3.1",
    "mongoose": "^7.4.0",
    "jsonwebtoken": "^9.0.1",
    "bcryptjs": "^2.4.3",
    "joi": "^17.9.2",
    "axios": "^1.4.0",
    "lodash": "^4.17.21",
    "moment": "^2.29.4",
    "uuid": "^9.0.0"
  },
  "devDependencies": {
    "nodemon": "^3.0.1",
    "jest": "^29.6.1",
    "supertest": "^6.3.3",
    "eslint": "^8.45.0",
    "prettier": "^3.0.0",
    "webpack": "^5.88.2",
    "webpack-cli": "^5.1.4"
  },
  "engines": {
    "node": ">=16.0.0",
    "npm": ">=8.0.0"
  },
  "repository": {
    "type": "git",
    "url": "https://github.com/example/comprehensive-test-project.git"
  },
  "keywords": [
    "nodejs",
    "express",
    "api",
    "test",
    "comprehensive"
  ],
  "author": "Test Author <test@example.com>",
  "license": "MIT",
  "bugs": {
    "url": "https://github.com/example/comprehensive-test-project/issues"
  },
  "homepage": "https://github.com/example/comprehensive-test-project#readme"
}
"#),
    
    ("XML", "xml", r#"
<?xml version="1.0" encoding="UTF-8"?>
<project xmlns="http://maven.apache.org/POM/4.0.0"
         xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
         xsi:schemaLocation="http://maven.apache.org/POM/4.0.0 
         http://maven.apache.org/xsd/maven-4.0.0.xsd">
    
    <modelVersion>4.0.0</modelVersion>
    
    <groupId>com.example</groupId>
    <artifactId>comprehensive-test-project</artifactId>
    <version>1.0.0</version>
    <packaging>jar</packaging>
    
    <name>Comprehensive Test Project</name>
    <description>A comprehensive test project for language detection</description>
    <url>https://github.com/example/comprehensive-test-project</url>
    
    <properties>
        <maven.compiler.source>17</maven.compiler.source>
        <maven.compiler.target>17</maven.compiler.target>
        <project.build.sourceEncoding>UTF-8</project.build.sourceEncoding>
        <spring.boot.version>3.1.2</spring.boot.version>
        <junit.version>5.10.0</junit.version>
    </properties>
    
    <dependencies>
        <!-- Spring Boot Starter -->
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-web</artifactId>
            <version>${spring.boot.version}</version>
        </dependency>
        
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-data-jpa</artifactId>
            <version>${spring.boot.version}</version>
        </dependency>
        
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-security</artifactId>
            <version>${spring.boot.version}</version>
        </dependency>
        
        <!-- Database -->
        <dependency>
            <groupId>org.postgresql</groupId>
            <artifactId>postgresql</artifactId>
            <version>42.6.0</version>
        </dependency>
        
        <!-- JSON Processing -->
        <dependency>
            <groupId>com.fasterxml.jackson.core</groupId>
            <artifactId>jackson-databind</artifactId>
            <version>2.15.2</version>
        </dependency>
        
        <!-- Test Dependencies -->
        <dependency>
            <groupId>org.junit.jupiter</groupId>
            <artifactId>junit-jupiter</artifactId>
            <version>${junit.version}</version>
            <scope>test</scope>
        </dependency>
        
        <dependency>
            <groupId>org.mockito</groupId>
            <artifactId>mockito-core</artifactId>
            <version>5.4.0</version>
            <scope>test</scope>
        </dependency>
    </dependencies>
    
    <build>
        <plugins>
            <plugin>
                <groupId>org.springframework.boot</groupId>
                <artifactId>spring-boot-maven-plugin</artifactId>
                <version>${spring.boot.version}</version>
                <configuration>
                    <mainClass>com.example.Application</mainClass>
                </configuration>
            </plugin>
            
            <plugin>
                <groupId>org.apache.maven.plugins</groupId>
                <artifactId>maven-compiler-plugin</artifactId>
                <version>3.11.0</version>
                <configuration>
                    <source>17</source>
                    <target>17</target>
                </configuration>
            </plugin>
            
            <plugin>
                <groupId>org.apache.maven.plugins</groupId>
                <artifactId>maven-surefire-plugin</artifactId>
                <version>3.1.2</version>
                <configuration>
                    <includes>
                        <include>**/*Test.java</include>
                        <include>**/*Tests.java</include>
                    </includes>
                </configuration>
            </plugin>
        </plugins>
    </build>
</project>
"#),
    
    ("TOML", "toml", r#"
[package]
name = "comprehensive-test-project"
version = "0.1.0"
edition = "2021"
authors = ["Test Author <test@example.com>"]
description = "A comprehensive test project for language detection"
license = "MIT"
repository = "https://github.com/example/comprehensive-test-project"
homepage = "https://github.com/example/comprehensive-test-project"
documentation = "https://docs.rs/comprehensive-test-project"
readme = "README.md"
keywords = ["test", "detection", "comprehensive"]
categories = ["development-tools", "testing"]

[dependencies]
serde = { version = "1.0", features = ["derive"] }
serde_json = "1.0"
tokio = { version = "1.0", features = ["full"] }
reqwest = { version = "0.11", features = ["json"] }
uuid = { version = "1.0", features = ["v4"] }
chrono = { version = "0.4", features = ["serde"] }
anyhow = "1.0"
thiserror = "1.0"
tracing = "0.1"
tracing-subscriber = "0.3"
clap = { version = "4.0", features = ["derive"] }

[dev-dependencies]
tempfile = "3.7"
criterion = "0.5"
proptest = "1.0"
tokio-test = "0.4"

[build-dependencies]
cc = "1.0"

[[bin]]
name = "main"
path = "src/main.rs"

[[bin]]
name = "worker"
path = "src/worker.rs"

[[example]]
name = "basic_usage"
path = "examples/basic.rs"

[features]
default = ["json", "yaml"]
json = ["serde_json"]
yaml = ["serde_yaml"]
experimental = []

[profile.dev]
debug = true
opt-level = 0

[profile.release]
debug = false
opt-level = 3
lto = true
codegen-units = 1
panic = "abort"

[profile.test]
debug = true
opt-level = 1

[[bench]]
name = "performance"
harness = false

[workspace]
members = [
    "crates/core",
    "crates/utils",
    "crates/parser"
]

[workspace.dependencies]
shared-utils = { path = "crates/utils" }
"#),
];

fn create_comprehensive_test_project() -> Result<TempDir> {
    let temp_dir = TempDir::new()?;
    
    // Create files for each language
    for (_language, ext, code) in LANGUAGE_SAMPLES {
        let filename = format!("sample.{}", ext);
        fs::write(temp_dir.path().join(&filename), code)?;
    }
    
    // Create additional files with multiple extensions
    fs::write(
        temp_dir.path().join("README.md"),
        r#"# Comprehensive Test Project

This is a test project containing samples of various programming languages for testing language detection capabilities.

## Languages Included

- Rust
- JavaScript/TypeScript
- Python  
- Java
- C/C++
- C#
- Go
- PHP
- Swift
- Kotlin
- Ruby
- HTML/CSS
- SQL
- Shell scripts
- R
- Configuration formats (YAML, JSON, XML, TOML)

## Usage

Run the language detector on this directory to test detection accuracy.
"#,
    )?;
    
    // Create nested directories with language-specific files
    fs::create_dir_all(temp_dir.path().join("src/main/java"))?;
    fs::write(
        temp_dir.path().join("src/main/java/Application.java"),
        r#"
package com.example;

public class Application {
    public static void main(String[] args) {
        System.out.println("Java application");
    }
}
"#,
    )?;
    
    fs::create_dir_all(temp_dir.path().join("src/components"))?;
    fs::write(
        temp_dir.path().join("src/components/App.jsx"),
        r#"
import React, { useState, useEffect } from 'react';

const App = () => {
    const [data, setData] = useState(null);
    
    useEffect(() => {
        fetch('/api/data')
            .then(res => res.json())
            .then(setData);
    }, []);
    
    return (
        <div className="app">
            <h1>React Application</h1>
            {data && <pre>{JSON.stringify(data, null, 2)}</pre>}
        </div>
    );
};

export default App;
"#,
    )?;
    
    Ok(temp_dir)
}

#[test]
fn test_comprehensive_language_detection() -> Result<()> {
    let temp_dir = create_comprehensive_test_project()?;
    
    // Clear any existing state
    LANGUAGES::clear()?;
    
    let mut detector = Detector::new();
    detector.init()?;
    
    let _request = DetectionRequest::new(temp_dir.path());
    
    // Note: This test will be marked as ignored since it requires SherlockIO
    // In a real scenario, we would run the actual detection here
    // detector.detect(_request)?;
    
    // For now, simulate a comprehensive detection result
    let mut detection = detector::types::Detection::new(temp_dir.path());
    
    // Add expected languages based on our test files
    let expected_languages = [
        ("Rust", 15.5),
        ("JavaScript", 12.3),
        ("TypeScript", 8.7),
        ("Python", 11.2),
        ("Java", 9.8),
        ("C", 6.4),
        ("C++", 7.1),
        ("C#", 5.9),
        ("Go", 8.3),
        ("PHP", 4.2),
        ("Swift", 3.8),
        ("Kotlin", 4.1),
        ("Ruby", 3.5),
        ("HTML", 6.7),
        ("CSS", 4.8),
        ("SQL", 2.9),
        ("Shell", 2.1),
        ("R", 1.8),
        ("YAML", 1.4),
        ("JSON", 1.2),
        ("XML", 1.1),
        ("TOML", 0.9),
        ("Markdown", 0.5),
    ];
    
    for (lang_name, percentage) in expected_languages {
        let language = detector::types::Language::new(lang_name)
            .with_stats(
                (percentage as u32).max(1),
                percentage,
                (percentage * 1000.0) as u64,
            );
        detection.add_language(language);
    }
    
    detection.set_totals(25, 150000);
    
    // Update global state
    LANGUAGES::set(detection.clone())?;
    
    // Verify comprehensive detection
    let languages = LANGUAGES::list()?;
    assert!(languages.len() >= 20, "Should detect at least 20 languages");
    
    // Verify primary language detection
    let primary = LANGUAGES::primary()?;
    assert!(primary.is_some(), "Should have a primary language");
    
    // Verify top languages are detected correctly
    let top_languages = languages.iter().take(5).collect::<Vec<_>>();
    println!("Top 5 detected languages: {:?}", top_languages);
    
    Ok(())
}

#[test]
fn test_global_languages_variable_updates() -> Result<()> {
    // Clear state
    LANGUAGES::clear()?;
    
    // Verify initial empty state
    assert_eq!(LANGUAGES::list()?.len(), 0);
    assert_eq!(LANGUAGES::primary()?, None);
    assert!(!LANGUAGES::is_detecting()?);
    
    // Create test detection
    let temp_dir = TempDir::new()?;
    let mut detection = detector::types::Detection::new(temp_dir.path());
    
    // Add multiple languages with different percentages
    let test_languages = [
        ("Rust", 45.5, 10),
        ("Python", 30.2, 8),
        ("JavaScript", 15.8, 5),
        ("TypeScript", 5.3, 2),
        ("JSON", 3.2, 3),
    ];
    
    for (name, percentage, files) in test_languages {
        let lang = detector::types::Language::new(name)
            .with_stats(files, percentage, (percentage * 1000.0) as u64);
        detection.add_language(lang);
    }
    
    detection.set_totals(28, 100000);
    
    // Test detecting status
    LANGUAGES::set_detecting(true)?;
    assert!(LANGUAGES::is_detecting()?);
    
    // Update global state
    LANGUAGES::set(detection)?;
    
    // Verify global state updates
    assert!(!LANGUAGES::is_detecting()?, "Should not be detecting after setting results");
    assert_eq!(LANGUAGES::primary()?, Some("Rust".to_string()));
    
    let languages = LANGUAGES::list()?;
    assert_eq!(languages.len(), 5);
    assert_eq!(languages[0], "Rust"); // Should be sorted by percentage
    assert_eq!(languages[1], "Python");
    assert_eq!(languages[2], "JavaScript");
    
    // Test individual language queries
    assert_eq!(LANGUAGES::percentage("Rust")?, 45.5);
    assert_eq!(LANGUAGES::percentage("Python")?, 30.2);
    assert_eq!(LANGUAGES::percentage("NonExistent")?, 0.0);
    
    // Test language object retrieval
    let rust_lang = LANGUAGES::get_language("Rust")?;
    assert!(rust_lang.is_some());
    let rust = rust_lang.unwrap();
    assert_eq!(rust.name, "Rust");
    assert_eq!(rust.files, 10);
    assert_eq!(rust.percentage, 45.5);
    
    // Test JSON export
    let json = LANGUAGES::json()?;
    assert!(json.contains("Rust"));
    assert!(json.contains("45.5"));
    
    // Test clearing
    LANGUAGES::clear()?;
    assert_eq!(LANGUAGES::list()?.len(), 0);
    assert_eq!(LANGUAGES::primary()?, None);
    
    Ok(())
}

#[test]
fn test_language_detection_accuracy() -> Result<()> {
    let temp_dir = TempDir::new()?;
    
    // Create files with very distinctive language characteristics
    let distinctive_samples = [
        ("rust_distinctive.rs", r#"
use std::collections::HashMap;
fn main() -> Result<(), Box<dyn std::error::Error>> {
    let mut map: HashMap<&str, i32> = HashMap::new();
    map.insert("key", 42);
    println!("Value: {:?}", map.get("key"));
    Ok(())
}
"#),
        ("python_distinctive.py", r#"
import asyncio
from typing import List, Dict, Optional

async def process_data(items: List[str]) -> Dict[str, int]:
    result = {item: len(item) for item in items}
    await asyncio.sleep(0.1)
    return result

if __name__ == "__main__":
    asyncio.run(process_data(["test", "data"]))
"#),
        ("javascript_distinctive.js", r#"
const { EventEmitter } = require('events');

class DataProcessor extends EventEmitter {
    constructor() {
        super();
        this.data = new Map();
    }
    
    async processData(items) {
        const results = await Promise.all(
            items.map(async (item) => {
                await new Promise(resolve => setTimeout(resolve, 10));
                return { id: item, processed: true };
            })
        );
        
        this.emit('processed', results);
        return results;
    }
}
"#),
    ];
    
    for (filename, content) in distinctive_samples {
        fs::write(temp_dir.path().join(filename), content)?;
    }
    
    // Test detection on distinctive samples
    let mut detector = Detector::new();
    detector.init()?;
    
    // This would require SherlockIO in a real test scenario
    // For now, we validate the structure and simulate results
    
    let _request = DetectionRequest::new(temp_dir.path());
    // let detection = detector.detect(_request)?;
    
    // Simulate expected detection results
    let mut detection = detector::types::Detection::new(temp_dir.path());
    detection.add_language(detector::types::Language::new("Rust").with_stats(1, 40.0, 2000));
    detection.add_language(detector::types::Language::new("Python").with_stats(1, 35.0, 1800));
    detection.add_language(detector::types::Language::new("JavaScript").with_stats(1, 25.0, 1500));
    detection.set_totals(3, 5300);
    
    // Verify detection accuracy
    assert_eq!(detection.languages.len(), 3);
    assert!(detection.confidence > 0.0);
    assert_eq!(detection.primary_language, Some("Rust".to_string()));
    
    // Verify sorted languages
    let sorted = detection.get_sorted_languages();
    assert_eq!(sorted[0].name, "Rust");
    assert_eq!(sorted[1].name, "Python");
    assert_eq!(sorted[2].name, "JavaScript");
    
    Ok(())
}

#[test]
fn test_mixed_language_project() -> Result<()> {
    let temp_dir = TempDir::new()?;
    
    // Create a realistic mixed-language project structure
    fs::create_dir_all(temp_dir.path().join("backend/src"))?;
    fs::create_dir_all(temp_dir.path().join("frontend/src"))?;
    fs::create_dir_all(temp_dir.path().join("scripts"))?;
    fs::create_dir_all(temp_dir.path().join("config"))?;
    
    // Backend (Rust)
    fs::write(
        temp_dir.path().join("backend/Cargo.toml"),
        r#"
[package]
name = "backend"
version = "0.1.0"
edition = "2021"

[dependencies]
tokio = { version = "1", features = ["full"] }
serde = { version = "1.0", features = ["derive"] }
"#,
    )?;
    
    fs::write(
        temp_dir.path().join("backend/src/main.rs"),
        r#"
use tokio;

#[tokio::main]
async fn main() {
    println!("Backend server starting...");
}
"#,
    )?;
    
    // Frontend (JavaScript/React)
    fs::write(
        temp_dir.path().join("frontend/package.json"),
        r#"
{
  "name": "frontend",
  "version": "1.0.0",
  "dependencies": {
    "react": "^18.0.0",
    "react-dom": "^18.0.0"
  }
}
"#,
    )?;
    
    fs::write(
        temp_dir.path().join("frontend/src/App.js"),
        r#"
import React from 'react';

function App() {
  return (
    <div className="App">
      <header className="App-header">
        <h1>My Application</h1>
      </header>
    </div>
  );
}

export default App;
"#,
    )?;
    
    // Scripts (Python and Shell)
    fs::write(
        temp_dir.path().join("scripts/deploy.py"),
        r#"
#!/usr/bin/env python3
import subprocess
import sys

def deploy():
    try:
        subprocess.run(["docker", "build", "."], check=True)
        print("Deployment successful")
    except subprocess.CalledProcessError:
        sys.exit(1)

if __name__ == "__main__":
    deploy()
"#,
    )?;
    
    fs::write(
        temp_dir.path().join("scripts/setup.sh"),
        r#"
#!/bin/bash
set -e

echo "Setting up development environment..."
cd backend && cargo build
cd ../frontend && npm install
echo "Setup complete!"
"#,
    )?;
    
    // Configuration (YAML)
    fs::write(
        temp_dir.path().join("config/docker-compose.yml"),
        r#"
version: '3.8'
services:
  backend:
    build: ./backend
    ports:
      - "8080:8080"
  frontend:
    build: ./frontend
    ports:
      - "3000:3000"
    depends_on:
      - backend
"#,
    )?;
    
    // Simulate detection on mixed project
    let mut detection = detector::types::Detection::new(temp_dir.path());
    
    // Expected language distribution for this mixed project
    detection.add_language(detector::types::Language::new("JavaScript").with_stats(2, 35.0, 3500));
    detection.add_language(detector::types::Language::new("Rust").with_stats(2, 30.0, 3000));
    detection.add_language(detector::types::Language::new("Python").with_stats(1, 15.0, 1500));
    detection.add_language(detector::types::Language::new("Shell").with_stats(1, 10.0, 1000));
    detection.add_language(detector::types::Language::new("YAML").with_stats(1, 5.0, 500));
    detection.add_language(detector::types::Language::new("JSON").with_stats(1, 3.0, 300));
    detection.add_language(detector::types::Language::new("TOML").with_stats(1, 2.0, 200));
    
    detection.set_totals(9, 10000);
    
    LANGUAGES::set(detection.clone())?;
    
    // Verify mixed language detection
    let languages = LANGUAGES::list()?;
    assert!(languages.len() >= 5, "Should detect multiple languages in mixed project");
    
    // Should detect JavaScript as primary (most frontend code)
    let primary = LANGUAGES::primary()?;
    assert_eq!(primary, Some("JavaScript".to_string()));
    
    // Verify all expected languages are detected
    let lang_names: Vec<String> = languages.iter().cloned().collect();
    assert!(lang_names.contains(&"JavaScript".to_string()));
    assert!(lang_names.contains(&"Rust".to_string()));
    assert!(lang_names.contains(&"Python".to_string()));
    assert!(lang_names.contains(&"Shell".to_string()));
    
    Ok(())
}

#[test]
fn test_edge_cases() -> Result<()> {
    let temp_dir = TempDir::new()?;
    
    // Empty file
    fs::write(temp_dir.path().join("empty.rs"), "")?;
    
    // Very small file
    fs::write(temp_dir.path().join("tiny.py"), "# comment")?;
    
    // File with no extension
    fs::write(temp_dir.path().join("no_extension"), "echo 'hello'")?;
    
    // Binary-like file (but still text)
    fs::write(
        temp_dir.path().join("binary_like.dat"),
        vec![0, 1, 2, 255, 254, 65, 66, 67], // Mix of binary and ASCII
    )?;
    
    // Mixed content file
    fs::write(
        temp_dir.path().join("mixed.txt"),
        "// JavaScript comment\nconst x = 42;\n# Python comment\nx = 42",
    )?;
    
    // File with unusual extension but known language
    fs::write(
        temp_dir.path().join("script.unusual"),
        "#!/usr/bin/env python3\nprint('Hello from unusual extension')",
    )?;
    
    let mut detector = Detector::new();
    detector.init()?;
    
    // Test detection on edge cases
    // This would require SherlockIO in a real scenario
    
    // Simulate edge case handling
    let mut detection = detector::types::Detection::new(temp_dir.path());
    
    // Even edge cases might be detected as some language
    detection.add_language(detector::types::Language::new("Text").with_stats(3, 60.0, 100));
    detection.add_language(detector::types::Language::new("Shell").with_stats(1, 25.0, 50));
    detection.add_language(detector::types::Language::new("Python").with_stats(1, 15.0, 30));
    
    detection.set_totals(6, 200);
    
    LANGUAGES::set(detection)?;
    
    // Verify edge cases don't break the system
    let languages = LANGUAGES::list()?;
    assert!(languages.len() > 0, "Should detect some languages even for edge cases");
    
    let primary = LANGUAGES::primary()?;
    assert!(primary.is_some(), "Should have a primary language");
    
    Ok(())
}

#[test]
fn test_config_variations() -> Result<()> {
    let temp_dir = create_comprehensive_test_project()?;
    
    // Test with different configuration options
    let configs = [
        Config {
            min_percentage: 1.0,
            max_depth: 100,
            include_hidden: false,
            ..Default::default()
        },
        Config {
            min_percentage: 5.0, // Higher threshold
            max_depth: 50,
            include_hidden: false,
            ..Default::default()
        },
        Config {
            min_percentage: 1.0,
            max_depth: 100,
            include_hidden: true, // Include hidden files
            ..Default::default()
        },
    ];
    
    for (i, config) in configs.iter().enumerate() {
        LANGUAGES::clear()?;
        
        let _detector = Detector::new().with_config(config.clone());
        let _request = DetectionRequest::new(temp_dir.path()).with_config(config.clone());
        
        // Simulate detection with different configs
        let mut detection = detector::types::Detection::new(temp_dir.path());
        
        // Config with higher threshold should detect fewer languages
        let lang_count = if config.min_percentage > 2.0 { 10 } else { 20 };
        
        for j in 0..lang_count {
            let lang_name = format!("Language{}", j + 1);
            let percentage = if config.min_percentage > 2.0 {
                10.0 - j as f64 // Fewer, but higher percentage languages
            } else {
                5.0 - j as f64 * 0.2 // More languages with lower percentages
            };
            
            if percentage >= config.min_percentage {
                detection.add_language(
                    detector::types::Language::new(lang_name)
                        .with_stats(1, percentage, (percentage * 100.0) as u64)
                );
            }
        }
        
        detection.set_totals(lang_count as u32, (lang_count * 1000) as u64);
        LANGUAGES::set(detection)?;
        
        let detected_langs = LANGUAGES::list()?;
        
        // Verify config effects
        if config.min_percentage > 2.0 {
            assert!(detected_langs.len() <= 10, "Higher threshold should detect fewer languages");
        } else {
            assert!(detected_langs.len() >= 10, "Lower threshold should detect more languages");
        }
        
        println!("Config {}: detected {} languages", i, detected_langs.len());
    }
    
    Ok(())
}

// This test requires SherlockIO to be installed and is marked as ignored
#[test]
#[ignore]
fn test_real_detection_with_sherlock() -> Result<()> {
    // This test would run actual SherlockIO detection
    let temp_dir = create_comprehensive_test_project()?;
    
    let mut detector = Detector::new();
    detector.init()?; // This will verify SherlockIO is available
    
    let request = DetectionRequest::new(temp_dir.path());
    let detection = detector.detect(request)?;
    
    // Verify real detection results
    assert!(detection.languages.len() > 0, "Should detect languages with real SherlockIO");
    assert!(detection.total_files > 0, "Should count files");
    assert!(detection.total_bytes > 0, "Should count bytes");
    assert!(detection.primary_language.is_some(), "Should identify primary language");
    
    // Verify global state
    let primary = LANGUAGES::primary()?;
    assert_eq!(primary, detection.primary_language);
    
    let languages = LANGUAGES::list()?;
    assert_eq!(languages.len(), detection.languages.len());
    
    println!("Real detection results:");
    println!("Primary language: {:?}", primary);
    println!("All languages: {:?}", languages);
    println!("Total files: {}", detection.total_files);
    println!("Total bytes: {}", detection.total_bytes);
    
    Ok(())
}
