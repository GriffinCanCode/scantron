// HUGE FILE FOR TESTING SIZE FILTERS - Should be excluded by small max_size limits
// This file contains repetitive code to reach a large size

const HUGE_DATASET = [
  { id: 1, name: "Item 1", description: "This is item 1 with a long description that takes up space", value: 100, tags: ["tag1", "tag2", "tag3"], metadata: { created: "2023-01-01", updated: "2023-12-01", version: "1.0.0" } },
  { id: 2, name: "Item 2", description: "This is item 2 with a long description that takes up space", value: 200, tags: ["tag2", "tag3", "tag4"], metadata: { created: "2023-01-02", updated: "2023-12-02", version: "1.0.1" } },
  { id: 3, name: "Item 3", description: "This is item 3 with a long description that takes up space", value: 300, tags: ["tag3", "tag4", "tag5"], metadata: { created: "2023-01-03", updated: "2023-12-03", version: "1.0.2" } },
  { id: 4, name: "Item 4", description: "This is item 4 with a long description that takes up space", value: 400, tags: ["tag4", "tag5", "tag6"], metadata: { created: "2023-01-04", updated: "2023-12-04", version: "1.0.3" } },
  { id: 5, name: "Item 5", description: "This is item 5 with a long description that takes up space", value: 500, tags: ["tag5", "tag6", "tag7"], metadata: { created: "2023-01-05", updated: "2023-12-05", version: "1.0.4" } },
  { id: 6, name: "Item 6", description: "This is item 6 with a long description that takes up space", value: 600, tags: ["tag6", "tag7", "tag8"], metadata: { created: "2023-01-06", updated: "2023-12-06", version: "1.0.5" } },
  { id: 7, name: "Item 7", description: "This is item 7 with a long description that takes up space", value: 700, tags: ["tag7", "tag8", "tag9"], metadata: { created: "2023-01-07", updated: "2023-12-07", version: "1.0.6" } },
  { id: 8, name: "Item 8", description: "This is item 8 with a long description that takes up space", value: 800, tags: ["tag8", "tag9", "tag10"], metadata: { created: "2023-01-08", updated: "2023-12-08", version: "1.0.7" } },
  // ... continuing the pattern to make this file very large
];

class HugeDataProcessor {
  constructor() {
    this.processingResults = [];
    this.cache = new Map();
    this.statistics = {};
    this.configuration = {
      batchSize: 1000,
      maxMemoryUsage: 1024 * 1024 * 100, // 100MB
      processingTimeout: 30000,
      retryAttempts: 3,
      enableLogging: true,
      enableMetrics: true,
      enableCaching: true,
      compressionLevel: 9,
      encryptionEnabled: false
    };
  }

  // TODO: This method needs optimization for large datasets
  processLargeDataset(dataset) {
    console.log("Processing large dataset with " + dataset.length + " items");
    
    const results = [];
    const startTime = Date.now();
    
    for (let i = 0; i < dataset.length; i++) {
      const item = dataset[i];
      
      // FIXME: This nested loop creates O(n²) complexity
      for (let j = 0; j < dataset.length; j++) {
        if (i !== j) {
          const other = dataset[j];
          const similarity = this.calculateSimilarity(item, other);
          if (similarity > 0.8) {
            results.push({
              item1: item.id,
              item2: other.id, 
              similarity: similarity,
              timestamp: Date.now()
            });
          }
        }
      }
      
      // Debug output that should be removed
      if (i % 1000 === 0) {
        console.log(`Processed ${i} items so far...`);
      }
    }
    
    const endTime = Date.now();
    console.log(`Processing completed in ${endTime - startTime}ms`);
    
    return results;
  }

  // Memory leak: setInterval without cleanup
  startBackgroundProcessing() {
    setInterval(() => {
      this.processLargeDataset(HUGE_DATASET);
      this.processingResults.push(new Date()); // Growing array
    }, 5000);
  }

  // Hardcoded API endpoints
  syncWithExternalServices() {
    const endpoints = [
      "https://api1.company.com/v1/sync",
      "https://api2.company.com/v1/data", 
      "https://api3.company.com/v1/metrics",
      "http://legacy-api.company.com/sync", // Insecure HTTP
      "ftp://file-server.company.com/uploads" // Insecure FTP
    ];

    endpoints.forEach(endpoint => {
      fetch(endpoint) // Missing error handling
        .then(response => response.json())
        .then(data => {
          console.log("Synced with", endpoint);
          this.processingResults.push(data);
        });
    });
  }

  // Vulnerable: SQL injection risk
  searchData(query) {
    const sql = `SELECT * FROM huge_table WHERE content LIKE '%${query}%'`;
    return this.executeQuery(sql);
  }

  // XSS vulnerability
  displayResults(results) {
    const container = document.getElementById('results');
    container.innerHTML = results.map(r => 
      `<div class="result">${r.content}</div>`
    ).join('');
  }

  calculateSimilarity(item1, item2) {
    // Expensive calculation that gets called many times
    let similarity = 0;
    const keys = Object.keys(item1);
    
    for (const key of keys) {
      if (item1[key] === item2[key]) {
        similarity += 1;
      }
    }
    
    return similarity / keys.length;
  }

  executeQuery(sql) {
    // Simulated database query
    return Promise.resolve([]);
  }
}

// More repetitive data to increase file size
const ADDITIONAL_HUGE_DATA = Array.from({ length: 10000 }, (_, i) => ({
  id: i + 1000,
  name: `Generated Item ${i + 1000}`,
  description: `This is auto-generated item ${i + 1000} with a very long description that contains lots of text to make this file much larger and test the file size filtering capabilities of the scanning system. This description goes on and on with more text to consume space.`,
  value: Math.floor(Math.random() * 10000),
  tags: [`tag${i}`, `tag${i+1}`, `tag${i+2}`, `tag${i+3}`],
  metadata: {
    created: `2023-${String(Math.floor(i/30) + 1).padStart(2, '0')}-${String((i % 30) + 1).padStart(2, '0')}`,
    updated: `2023-12-${String((i % 31) + 1).padStart(2, '0')}`,
    version: `1.${Math.floor(i/100)}.${i % 100}`,
    author: `Author ${i % 50}`,
    category: `Category ${i % 20}`,
    priority: i % 5,
    status: ['active', 'inactive', 'pending', 'archived'][i % 4],
    flags: {
      isPublic: i % 2 === 0,
      isVerified: i % 3 === 0,
      isFeatured: i % 7 === 0,
      isPromoted: i % 11 === 0
    }
  },
  analytics: {
    views: Math.floor(Math.random() * 1000000),
    likes: Math.floor(Math.random() * 10000), 
    shares: Math.floor(Math.random() * 1000),
    comments: Math.floor(Math.random() * 500)
  },
  relations: Array.from({ length: Math.floor(Math.random() * 20) }, (_, j) => ({
    type: ['parent', 'child', 'sibling', 'related'][j % 4],
    targetId: Math.floor(Math.random() * 10000),
    strength: Math.random()
  }))
}));

// Export everything
export { HugeDataProcessor, HUGE_DATASET, ADDITIONAL_HUGE_DATA };
