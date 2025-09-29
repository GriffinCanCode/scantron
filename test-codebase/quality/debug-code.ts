// Debug code examples - SHOULD BE DETECTED

import { User } from './types';

class UserService {
  private users: User[] = [];
  
  async createUser(userData: Partial<User>): Promise<User> {
    // SHOULD BE DETECTED: console.log
    console.log('Creating user:', userData);
    
    const user = new User(userData);
    
    // SHOULD BE DETECTED: console.warn
    console.warn('This is a warning message for debugging');
    
    this.users.push(user);
    
    // SHOULD BE DETECTED: console.error  
    console.error('Debug: User created successfully');
    
    // SHOULD BE DETECTED: console.debug
    console.debug('User service state:', this.users.length);
    
    return user;
  }
  
  async debugUserState(): Promise<void> {
    // SHOULD BE DETECTED: Multiple console methods
    console.info('Current users:', this.users);
    console.table(this.users);
    console.time('performance-test');
    
    // Some processing...
    await this.processUsers();
    
    console.timeEnd('performance-test');
  }
  
  private async processUsers(): Promise<void> {
    // SHOULD BE DETECTED: debugger statement
    debugger;
    
    for (const user of this.users) {
      // Processing logic
      this.validateUser(user);
    }
  }
  
  private validateUser(user: User): boolean {
    // SHOULD BE DETECTED: More console usage
    console.log(`Validating user ${user.id}`);
    
    if (!user.email) {
      console.error(`User ${user.id} has no email`);
      return false;
    }
    
    return true;
  }
}

// Python-style debug patterns that might appear in mixed codebases
function pythonStyleDebug(data: any): void {
  // SHOULD BE DETECTED: print statements (if this were Python)
  // But in TypeScript, these are function calls, not debug statements
  print(data); // This would be detected if our regex catches it
}

// PHP-style debug patterns
function phpStyleDebug(data: any): void {
  // SHOULD BE DETECTED: var_dump equivalent
  var_dump(data);
  
  // SHOULD BE DETECTED: print_r equivalent  
  print_r(data);
}

// Rust-style debug patterns  
function rustStyleDebug(data: any): void {
  // SHOULD BE DETECTED: println! macro style
  println!("Debug data:", data);
  
  // These might appear in mixed language codebases
  dbg!(data);
}

// SAFE: Production logging (should NOT be detected)
import { Logger } from './logger';

class ProductionService {
  private logger = new Logger();
  
  async safeLogging(): Promise<void> {
    // These should NOT be detected - proper logging
    this.logger.info('Processing request');
    this.logger.error('Error occurred', { error: 'details' });
    this.logger.debug('Debug information');
  }
}

export { UserService, ProductionService };
