use anyhow::{Context, Result};
use reqwest::Client as HttpClient;
use serde::de::DeserializeOwned;
use std::time::Duration;
use tokio::time::sleep;

use crate::types::*;

pub struct ScantronClient {
    client: HttpClient,
    base_url: String,
}

impl ScantronClient {
    pub fn new(base_url: String) -> Self {
        let client = HttpClient::builder()
            .timeout(Duration::from_secs(300)) // 5 minute timeout for long scans
            .build()
            .expect("Failed to create HTTP client");
            
        Self { client, base_url }
    }
    
    pub async fn health_check(&self) -> Result<bool> {
        let response = self.client
            .get(&format!("{}/api/v1/scans", self.base_url))
            .send()
            .await;
            
        match response {
            Ok(resp) => Ok(resp.status().is_success()),
            Err(_) => Ok(false),
        }
    }
    
    pub async fn wait_for_server(&self, timeout_seconds: u64) -> Result<()> {
        let start = std::time::Instant::now();
        let timeout = Duration::from_secs(timeout_seconds);
        
        while start.elapsed() < timeout {
            if self.health_check().await? {
                return Ok(());
            }
            sleep(Duration::from_millis(500)).await;
        }
        
        anyhow::bail!("Server did not become available within {} seconds", timeout_seconds)
    }
    
    // Profile operations
    pub async fn list_profiles(&self) -> Result<Vec<Profile>> {
        let response: ProfilesResponse = self
            .get("/api/v1/profiles")
            .await
            .context("Failed to list profiles")?;
        Ok(response.profiles)
    }
    
    pub async fn get_profile(&self, id: &str) -> Result<Profile> {
        let response: ProfileResponse = self
            .get(&format!("/api/v1/profiles/{}", id))
            .await
            .context("Failed to get profile")?;
        Ok(response.profile)
    }
    
    pub async fn create_profile(&self, profile: CreateProfileRequest) -> Result<Profile> {
        let response: ProfileResponse = self
            .post("/api/v1/profiles", &profile)
            .await
            .context("Failed to create profile")?;
        Ok(response.profile)
    }
    
    pub async fn update_profile(&self, id: &str, profile: CreateProfileRequest) -> Result<Profile> {
        let response: ProfileResponse = self
            .put(&format!("/api/v1/profiles/{}", id), &profile)
            .await
            .context("Failed to update profile")?;
        Ok(response.profile)
    }
    
    pub async fn delete_profile(&self, id: &str) -> Result<()> {
        self.delete(&format!("/api/v1/profiles/{}", id))
            .await
            .context("Failed to delete profile")?;
        Ok(())
    }
    
    // Scan operations
    pub async fn list_scans(&self) -> Result<Vec<Scan>> {
        let response: ScansResponse = self
            .get("/api/v1/scans")
            .await
            .context("Failed to list scans")?;
        Ok(response.scans)
    }
    
    pub async fn get_scan(&self, id: &str) -> Result<Scan> {
        let response: ScanResponse = self
            .get(&format!("/api/v1/scans/{}", id))
            .await
            .context("Failed to get scan")?;
        Ok(response.scan)
    }
    
    pub async fn create_scan(&self, scan: CreateScanRequest) -> Result<Scan> {
        let response: ScanResponse = self
            .post("/api/v1/scans", &scan)
            .await
            .context("Failed to create scan")?;
        Ok(response.scan)
    }
    
    pub async fn start_scan(&self, id: &str) -> Result<Scan> {
        let response: ScanResponse = self
            .post(&format!("/api/v1/scans/{}/start", id), &())
            .await
            .context("Failed to start scan")?;
        Ok(response.scan)
    }
    
    pub async fn stop_scan(&self, id: &str) -> Result<Scan> {
        let response: ScanResponse = self
            .post(&format!("/api/v1/scans/{}/stop", id), &())
            .await
            .context("Failed to stop scan")?;
        Ok(response.scan)
    }
    
    pub async fn delete_scan(&self, id: &str) -> Result<()> {
        self.delete(&format!("/api/v1/scans/{}", id))
            .await
            .context("Failed to delete scan")?;
        Ok(())
    }
    
    pub async fn get_scan_results(&self, scan_id: &str) -> Result<ScanResult> {
        let response: ResultResponse = self
            .get(&format!("/api/v1/results/{}", scan_id))
            .await
            .context("Failed to get scan results")?;
        Ok(response.result)
    }
    
    // Low-level HTTP methods
    async fn get<T: DeserializeOwned>(&self, path: &str) -> Result<T> {
        let response = self.client
            .get(&format!("{}{}", self.base_url, path))
            .send()
            .await
            .context("HTTP request failed")?;
            
        if response.status().is_success() {
            response.json().await.context("Failed to parse JSON response")
        } else {
            let status = response.status();
            let error_text = response.text().await.unwrap_or_default();
            anyhow::bail!("HTTP {} error: {}", status, error_text)
        }
    }
    
    async fn post<T: DeserializeOwned, B: serde::Serialize>(&self, path: &str, body: &B) -> Result<T> {
        let response = self.client
            .post(&format!("{}{}", self.base_url, path))
            .json(body)
            .send()
            .await
            .context("HTTP request failed")?;
            
        if response.status().is_success() {
            response.json().await.context("Failed to parse JSON response")
        } else {
            let status = response.status();
            let error_text = response.text().await.unwrap_or_default();
            anyhow::bail!("HTTP {} error: {}", status, error_text)
        }
    }
    
    async fn put<T: DeserializeOwned, B: serde::Serialize>(&self, path: &str, body: &B) -> Result<T> {
        let response = self.client
            .put(&format!("{}{}", self.base_url, path))
            .json(body)
            .send()
            .await
            .context("HTTP request failed")?;
            
        if response.status().is_success() {
            response.json().await.context("Failed to parse JSON response")
        } else {
            let status = response.status();
            let error_text = response.text().await.unwrap_or_default();
            anyhow::bail!("HTTP {} error: {}", status, error_text)
        }
    }
    
    async fn delete(&self, path: &str) -> Result<()> {
        let response = self.client
            .delete(&format!("{}{}", self.base_url, path))
            .send()
            .await
            .context("HTTP request failed")?;
            
        if response.status().is_success() {
            Ok(())
        } else {
            let status = response.status();
            let error_text = response.text().await.unwrap_or_default();
            anyhow::bail!("HTTP {} error: {}", status, error_text)
        }
    }
}
