// Technical debt examples - SHOULD BE DETECTED

use std::collections::HashMap;

pub struct TaskManager {
    tasks: HashMap<String, String>,
}

impl TaskManager {
    pub fn new() -> Self {
        Self {
            tasks: HashMap::new(),
        }
    }
    
    // TODO: Implement proper error handling here
    pub fn add_task(&mut self, id: String, description: String) {
        // FIXME: This doesn't validate input properly
        self.tasks.insert(id, description);
        
        // HACK: Temporary workaround for duplicate IDs
        if self.tasks.len() > 1000 {
            self.tasks.clear();
        }
    }
    
    // XXX: This method is broken and needs rewrite
    pub fn get_task(&self, id: &str) -> Option<&String> {
        // BUG: Case sensitivity issues not handled
        self.tasks.get(id)
    }
    
    /// Remove a task by ID
    pub fn remove_task(&mut self, id: &str) -> bool {
        // TODO: Add logging when task is removed
        // TODO: Should we return the removed task instead?
        match self.tasks.remove(id) {
            Some(_) => {
                // FIXME: Need to notify other services about removal
                true
            }
            None => false,
        }
    }
    
    /// Get all tasks
    pub fn list_tasks(&self) -> Vec<(&String, &String)> {
        // HACK: Collecting into Vec is inefficient for large datasets
        self.tasks.iter().collect()
    }
    
    /// Process all pending tasks
    pub fn process_tasks(&mut self) {
        // TODO: This should be async
        // FIXME: No error handling for task processing
        // XXX: Memory usage can spike here with many tasks
        
        let task_ids: Vec<String> = self.tasks.keys().cloned().collect();
        
        for id in task_ids {
            // BUG: What if task was removed by another thread?
            if let Some(description) = self.tasks.get(&id) {
                self.process_single_task(&id, description);
                
                // TODO: Should we remove completed tasks automatically?
            }
        }
    }
    
    fn process_single_task(&self, _id: &str, _description: &str) {
        // FIXME: Implement actual task processing logic
        // This is just a placeholder
        
        // HACK: Sleep to simulate work (remove in production)
        std::thread::sleep(std::time::Duration::from_millis(10));
    }
}

// Different comment styles that should be detected
pub struct DatabaseConnection {
    connection_string: String,
}

impl DatabaseConnection {
    /// Create new database connection
    pub fn new(connection_string: String) -> Self {
        Self { connection_string }
    }
    
    /// Connect to database
    pub fn connect(&self) -> Result<(), String> {
        // todo: implement actual database connection
        // fixme: hardcoded timeout values
        // hack: using string errors instead of proper error types
        
        if self.connection_string.is_empty() {
            // BUG: Should use proper error type
            return Err("Empty connection string".to_string());
        }
        
        // XXX: This will always fail until implemented
        Err("Not implemented yet".to_string())
    }
}

// More technical debt patterns
pub fn legacy_function() {
    // TODO - refactor this entire function
    // FIXME - memory leak in loop below
    // HACK - temporary fix for race condition
    // BUG - doesn't handle edge case when input is None
    // XXX - this should be deleted eventually
    
    println!("Legacy code that needs attention");
}

// Mixed case variations
pub fn mixed_case_todos() {
    // Todo: Convert to lowercase
    // FIXME: Handle Unicode properly  
    // Hack: Quick fix for deployment
    // Bug: Off-by-one error
    // Xxx: Remove this debug code
}

// SAFE: Proper documentation (should NOT be detected)
/// This is proper documentation
/// 
/// # Examples
/// 
/// ```rust
/// let manager = TaskManager::new();
/// manager.add_task("1".to_string(), "Test task".to_string());
/// ```
/// 
/// # Errors
/// 
/// Returns error if the task cannot be added
pub fn properly_documented_function() -> Result<(), Box<dyn std::error::Error>> {
    Ok(())
}
