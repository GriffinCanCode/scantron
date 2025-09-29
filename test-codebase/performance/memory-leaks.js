// Memory leak patterns - SHOULD BE DETECTED

let globalListeners = [];
let intervalIds = [];
let timeoutIds = [];

class MemoryLeakExamples {
  constructor() {
    this.data = [];
    this.listeners = new Map();
  }
  
  // SHOULD BE DETECTED: setInterval without cleanup
  startPolling() {
    setInterval(() => {
      this.fetchData();
      this.processData();
    }, 1000);
  }
  
  // SHOULD BE DETECTED: Multiple setInterval calls without tracking
  initializeTimers() {
    setInterval(() => {
      console.log('Timer 1 running');
    }, 5000);
    
    setInterval(() => {
      this.updateUI();
    }, 2000);
    
    setInterval(() => {
      this.cleanupOldData();
    }, 60000);
  }
  
  // SHOULD BE DETECTED: addEventListener without removal
  setupEventListeners() {
    document.addEventListener('click', (event) => {
      this.handleClick(event);
    });
    
    window.addEventListener('resize', (event) => {
      this.handleResize(event);
    });
    
    document.getElementById('button').addEventListener('mouseenter', () => {
      this.showTooltip();
    });
  }
  
  // SHOULD BE DETECTED: More complex event listener leak
  attachDynamicListeners(elements) {
    elements.forEach(element => {
      element.addEventListener('mouseover', function(e) {
        this.classList.add('hovered');
      });
      
      element.addEventListener('mouseout', function(e) {
        this.classList.remove('hovered');  
      });
      
      // Nested event listeners - even worse for memory
      element.addEventListener('click', () => {
        const popup = document.createElement('div');
        document.body.appendChild(popup);
        
        popup.addEventListener('close', () => {
          // This creates a closure that holds references
          element.style.display = 'none';
        });
      });
    });
  }
  
  // SHOULD BE DETECTED: Circular references
  createCircularReference() {
    const obj1 = { name: 'object1' };
    const obj2 = { name: 'object2' };
    
    obj1.ref = obj2;
    obj2.ref = obj1; // Circular reference
    
    this.data.push(obj1); // Stored in instance, won't be garbage collected
  }
  
  // SHOULD BE DETECTED: DOM references preventing cleanup  
  cacheElements() {
    this.cachedElements = [];
    
    // Caching DOM elements that might be removed later
    document.querySelectorAll('.dynamic-content').forEach(el => {
      this.cachedElements.push(el);
      
      // Adding listeners to cached elements
      el.addEventListener('click', () => {
        this.processCachedElement(el);
      });
    });
  }
  
  // SHOULD BE DETECTED: Growing arrays without bounds
  continuousDataGrowth() {
    setInterval(() => {
      this.data.push({
        timestamp: Date.now(),
        data: new Array(1000).fill(0).map(() => Math.random())
      });
      
      // No cleanup - array grows indefinitely
    }, 100);
  }
  
  // SHOULD BE DETECTED: Closure memory leaks
  createClosureLeaks() {
    const largeData = new Array(1000000).fill('memory consuming data');
    
    return setInterval(() => {
      // This closure captures largeData, preventing garbage collection
      console.log('Data length:', largeData.length);
    }, 1000);
  }
  
  // SHOULD BE DETECTED: setTimeout in loop without tracking
  scheduleMultipleTasks(tasks) {
    tasks.forEach((task, index) => {
      setTimeout(() => {
        this.processTask(task);
      }, index * 1000);
    });
  }
  
  // SAFE EXAMPLES: Proper cleanup (should NOT be detected)
  
  properTimerManagement() {
    // Storing reference for cleanup
    this.intervalId = setInterval(() => {
      this.fetchData();
    }, 1000);
  }
  
  cleanup() {
    // Proper cleanup - should NOT be detected
    if (this.intervalId) {
      clearInterval(this.intervalId);
      this.intervalId = null;
    }
  }
  
  properEventListeners() {
    // Using named function for removal
    this.handleClick = this.handleClick.bind(this);
    document.addEventListener('click', this.handleClick);
  }
  
  removeListeners() {
    // Proper removal - should NOT be detected
    document.removeEventListener('click', this.handleClick);
  }
  
  boundedArrayGrowth() {
    setInterval(() => {
      this.data.push(new Date());
      
      // Proper cleanup to prevent unbounded growth
      if (this.data.length > 1000) {
        this.data = this.data.slice(-100);
      }
    }, 1000);
  }
  
  // Helper methods
  fetchData() {
    return Promise.resolve({ data: 'example' });
  }
  
  processData() {
    // Processing logic
  }
  
  updateUI() {
    // UI update logic
  }
  
  cleanupOldData() {
    // Data cleanup logic
  }
  
  handleClick(event) {
    // Click handling
  }
  
  handleResize(event) {
    // Resize handling  
  }
  
  showTooltip() {
    // Tooltip display
  }
  
  processCachedElement(element) {
    // Element processing
  }
  
  processTask(task) {
    // Task processing
  }
}

// Global scope memory leaks - SHOULD BE DETECTED
setInterval(() => {
  globalListeners.push(new Date());
}, 1000);

document.addEventListener('scroll', function() {
  // Global event listener without cleanup
  console.log('Scrolling...');
});

// Export for module usage
export default MemoryLeakExamples;
