const admin = require('firebase-admin');

class ErrorHandlingService {
  constructor() {
    this.db = admin.firestore();
    this.retryAttempts = new Map(); // Track retry attempts
    this.maxRetries = 3;
    this.retryDelay = 1000; // 1 second base delay
    this.maxRetryDelay = 30000; // 30 seconds max delay
    this.errorThreshold = 10; // Max errors before circuit breaker
    this.circuitBreakerStates = new Map(); // Circuit breaker state per operation
  }

  /**
   * Execute operation with retry logic and error handling
   */
  async executeWithRetry(operation, operationId, context = {}) {
    const startTime = Date.now();
    let lastError = null;
    
    for (let attempt = 1; attempt <= this.maxRetries; attempt++) {
      try {
        console.log(`[REFRESHING] Attempting operation ${operationId} (attempt ${attempt}/${this.maxRetries})`);
        
        // Check circuit breaker
        if (this.isCircuitBreakerOpen(operationId)) {
          throw new Error(`Circuit breaker is open for operation ${operationId}`);
        }
        
        // Execute the operation
        const result = await operation();
        
        // Success - reset retry attempts and circuit breaker
        this.resetRetryAttempts(operationId);
        this.resetCircuitBreaker(operationId);
        
        const duration = Date.now() - startTime;
        console.log(`[SUCCESS] Operation ${operationId} succeeded on attempt ${attempt} (${duration}ms)`);
        
        // Log success
        await this.logOperationResult('operation_success', {
          operationId,
          attempt,
          duration,
          context,
          status: 'success'
        });
        
        return result;
      } catch (error) {
        lastError = error;
        console.error(`[ERROR] Operation ${operationId} failed on attempt ${attempt}:`, error.message);
        
        // Log the error
        await this.logOperationResult('operation_error', {
          operationId,
          attempt,
          error: error.message,
          context,
          status: 'error'
        });
        
        // If this is the last attempt, don't wait
        if (attempt === this.maxRetries) {
          break;
        }
        
        // Calculate delay with exponential backoff
        const delay = this.calculateRetryDelay(attempt);
        console.log(`⏳ Waiting ${delay}ms before retry ${attempt + 1} for operation ${operationId}`);
        
        await this.sleep(delay);
      }
    }
    
    // All retries failed
    this.incrementRetryAttempts(operationId);
    this.checkCircuitBreaker(operationId);
    
    const duration = Date.now() - startTime;
    console.error(`💥 Operation ${operationId} failed after ${this.maxRetries} attempts (${duration}ms)`);
    
    // Log final failure
    await this.logOperationResult('operation_final_failure', {
      operationId,
      attempts: this.maxRetries,
      duration,
      error: lastError.message,
      context,
      status: 'final_failure'
    });
    
    throw new Error(`Operation ${operationId} failed after ${this.maxRetries} attempts: ${lastError.message}`);
  }

  /**
   * Execute operation with circuit breaker pattern
   */
  async executeWithCircuitBreaker(operation, operationId, context = {}) {
    if (this.isCircuitBreakerOpen(operationId)) {
      throw new Error(`Circuit breaker is open for operation ${operationId}`);
    }
    
    try {
      const result = await operation();
      this.resetCircuitBreaker(operationId);
      return result;
    } catch (error) {
      this.incrementCircuitBreakerErrors(operationId);
      throw error;
    }
  }

  /**
   * Execute operation with timeout
   */
  async executeWithTimeout(operation, timeoutMs = 30000, operationId = 'unknown') {
    return Promise.race([
      operation(),
      this.createTimeoutPromise(timeoutMs, operationId)
    ]);
  }

  /**
   * Execute operation with both retry and timeout
   */
  async executeWithRetryAndTimeout(operation, operationId, timeoutMs = 30000, context = {}) {
    const operationWithTimeout = () => this.executeWithTimeout(operation, timeoutMs, operationId);
    return this.executeWithRetry(operationWithTimeout, operationId, context);
  }

  /**
   * Calculate retry delay with exponential backoff
   */
  calculateRetryDelay(attempt) {
    const delay = Math.min(
      this.retryDelay * Math.pow(2, attempt - 1),
      this.maxRetryDelay
    );
    
    // Add jitter to prevent thundering herd
    const jitter = Math.random() * 0.1 * delay;
    return Math.floor(delay + jitter);
  }

  /**
   * Sleep for specified milliseconds
   */
  sleep(ms) {
    return new Promise(resolve => setTimeout(resolve, ms));
  }

  /**
   * Create timeout promise
   */
  createTimeoutPromise(timeoutMs, operationId) {
    return new Promise((_, reject) => {
      setTimeout(() => {
        reject(new Error(`Operation ${operationId} timed out after ${timeoutMs}ms`));
      }, timeoutMs);
    });
  }

  /**
   * Increment retry attempts for an operation
   */
  incrementRetryAttempts(operationId) {
    const current = this.retryAttempts.get(operationId) || 0;
    this.retryAttempts.set(operationId, current + 1);
  }

  /**
   * Reset retry attempts for an operation
   */
  resetRetryAttempts(operationId) {
    this.retryAttempts.delete(operationId);
  }

  /**
   * Check circuit breaker for an operation
   */
  checkCircuitBreaker(operationId) {
    const attempts = this.retryAttempts.get(operationId) || 0;
    if (attempts >= this.errorThreshold) {
      this.openCircuitBreaker(operationId);
    }
  }

  /**
   * Open circuit breaker for an operation
   */
  openCircuitBreaker(operationId) {
    this.circuitBreakerStates.set(operationId, {
      state: 'open',
      openedAt: Date.now(),
      errorCount: this.retryAttempts.get(operationId) || 0
    });
    
    console.log(`🔴 Circuit breaker opened for operation ${operationId}`);
    
    // Schedule automatic reset after 5 minutes
    setTimeout(() => {
      this.resetCircuitBreaker(operationId);
    }, 5 * 60 * 1000);
  }

  /**
   * Reset circuit breaker for an operation
   */
  resetCircuitBreaker(operationId) {
    this.circuitBreakerStates.set(operationId, {
      state: 'closed',
      resetAt: Date.now(),
      errorCount: 0
    });
    
    console.log(`[SUCCESS] Circuit breaker reset for operation ${operationId}`);
  }

  /**
   * Check if circuit breaker is open
   */
  isCircuitBreakerOpen(operationId) {
    const state = this.circuitBreakerStates.get(operationId);
    return state && state.state === 'open';
  }

  /**
   * Increment circuit breaker error count
   */
  incrementCircuitBreakerErrors(operationId) {
    const state = this.circuitBreakerStates.get(operationId) || { errorCount: 0 };
    state.errorCount = (state.errorCount || 0) + 1;
    this.circuitBreakerStates.set(operationId, state);
  }

  /**
   * Handle Firebase errors specifically
   */
  async handleFirebaseError(error, operation, operationId, context = {}) {
    console.error(`[FIRE] Firebase error in operation ${operationId}:`, error);
    
    // Categorize Firebase errors
    const errorCategory = this.categorizeFirebaseError(error);
    
    // Log the error
    await this.logOperationResult('firebase_error', {
      operationId,
      error: error.message,
      errorCode: error.code,
      errorCategory,
      context,
      status: 'error'
    });
    
    // Determine if retry is appropriate
    const shouldRetry = this.shouldRetryFirebaseError(error);
    
    if (shouldRetry) {
      console.log(`[REFRESHING] Retrying Firebase operation ${operationId} due to ${errorCategory}`);
      return this.executeWithRetry(operation, operationId, context);
    } else {
      throw error;
    }
  }

  /**
   * Categorize Firebase errors
   */
  categorizeFirebaseError(error) {
    if (error.code === 'unavailable') return 'service_unavailable';
    if (error.code === 'deadline-exceeded') return 'timeout';
    if (error.code === 'resource-exhausted') return 'quota_exceeded';
    if (error.code === 'permission-denied') return 'permission_error';
    if (error.code === 'not-found') return 'not_found';
    if (error.code === 'already-exists') return 'duplicate';
    if (error.code === 'failed-precondition') return 'precondition_failed';
    if (error.code === 'aborted') return 'aborted';
    if (error.code === 'out-of-range') return 'out_of_range';
    if (error.code === 'unimplemented') return 'unimplemented';
    if (error.code === 'internal') return 'internal_error';
    if (error.code === 'data-loss') return 'data_loss';
    if (error.code === 'unauthenticated') return 'authentication_error';
    
    return 'unknown';
  }

  /**
   * Determine if Firebase error should be retried
   */
  shouldRetryFirebaseError(error) {
    const retryableErrors = [
      'unavailable',
      'deadline-exceeded',
      'resource-exhausted',
      'aborted',
      'internal'
    ];
    
    return retryableErrors.includes(error.code);
  }

  /**
   * Handle batch operation errors
   */
  async handleBatchOperation(batchOperations, operationId, context = {}) {
    const batch = this.db.batch();
    const operations = [];
    
    try {
      // Add all operations to batch
      for (const operation of batchOperations) {
        const { type, ref, data } = operation;
        
        switch (type) {
          case 'set':
            batch.set(ref, data);
            break;
          case 'update':
            batch.update(ref, data);
            break;
          case 'delete':
            batch.delete(ref);
            break;
          default:
            throw new Error(`Unknown batch operation type: ${type}`);
        }
        
        operations.push(operation);
      }
      
      // Execute batch
      await batch.commit();
      
      console.log(`[SUCCESS] Batch operation ${operationId} completed: ${operations.length} operations`);
      
      // Log success
      await this.logOperationResult('batch_operation_success', {
        operationId,
        operationCount: operations.length,
        context,
        status: 'success'
      });
      
      return { success: true, operationCount: operations.length };
    } catch (error) {
      console.error(`[ERROR] Batch operation ${operationId} failed:`, error);
      
      // Log error
      await this.logOperationResult('batch_operation_error', {
        operationId,
        operationCount: operations.length,
        error: error.message,
        context,
        status: 'error'
      });
      
      throw error;
    }
  }

  /**
   * Handle rate limiting
   */
  async handleRateLimit(operation, operationId, maxRequestsPerSecond = 10) {
    const now = Date.now();
    const key = `rate_limit_${operationId}`;
    
    // Simple rate limiting implementation
    if (!this.rateLimitTracker) {
      this.rateLimitTracker = new Map();
    }
    
    const tracker = this.rateLimitTracker.get(key) || { requests: [], lastReset: now };
    
    // Reset if more than 1 second has passed
    if (now - tracker.lastReset > 1000) {
      tracker.requests = [];
      tracker.lastReset = now;
    }
    
    // Check if we're at the limit
    if (tracker.requests.length >= maxRequestsPerSecond) {
      const waitTime = 1000 - (now - tracker.lastReset);
      console.log(`⏳ Rate limit reached for ${operationId}, waiting ${waitTime}ms`);
      await this.sleep(waitTime);
      
      // Reset tracker
      tracker.requests = [];
      tracker.lastReset = Date.now();
    }
    
    // Add current request
    tracker.requests.push(now);
    this.rateLimitTracker.set(key, tracker);
    
    // Execute operation
    return operation();
  }

  /**
   * Log operation results
   */
  async logOperationResult(eventType, data) {
    // Automation logging disabled to reduce Firestore writes
    // Only log to console, never store in Firebase
    console.log(`[INFO] ErrorHandlingService: Event ${eventType}`, data);
  }

  /**
   * Get error handling status
   */
  getErrorHandlingStatus() {
    return {
      retryAttempts: Object.fromEntries(this.retryAttempts),
      circuitBreakerStates: Object.fromEntries(this.circuitBreakerStates),
      rateLimitTracker: this.rateLimitTracker ? Object.fromEntries(this.rateLimitTracker) : {},
      maxRetries: this.maxRetries,
      errorThreshold: this.errorThreshold
    };
  }

  /**
   * Clear error handling state (for debugging)
   */
  clearErrorHandlingState() {
    this.retryAttempts.clear();
    this.circuitBreakerStates.clear();
    this.rateLimitTracker = new Map();
    console.log('[INFO] Error handling state cleared');
  }

  /**
   * Update error handling configuration
   */
  updateConfiguration(config) {
    if (config.maxRetries !== undefined) {
      this.maxRetries = config.maxRetries;
    }
    if (config.retryDelay !== undefined) {
      this.retryDelay = config.retryDelay;
    }
    if (config.maxRetryDelay !== undefined) {
      this.maxRetryDelay = config.maxRetryDelay;
    }
    if (config.errorThreshold !== undefined) {
      this.errorThreshold = config.errorThreshold;
    }
    
    console.log('[SETTINGS] Error handling configuration updated:', config);
  }
}

module.exports = ErrorHandlingService;
