const NodeCache = require('node-cache');

/**
 * LocalCacheService - Handles in-memory caching using node-cache
 * This replaces external caching services like Redis for simpler deployments (e.g., cPanel)
 */
class LocalCacheService {
    constructor() {
        // Standard TTL: 1 hour (3600 seconds), Check period: 2 minutes (120 seconds)
        // useClones: false improves performance by storing references (be careful not to mutate cached objects)
        this.cache = new NodeCache({
            stdTTL: 3600,
            checkperiod: 120,
            useClones: false,
            deleteOnExpire: true
        });

        // Log cache stats periodically
        this._startMonitoring();

        console.log('[CACHE] Local in-memory cache initialized');
    }

    /**
     * Get value from cache
     * @param {string} key - Cache key
     * @returns {any|null} Cached value or null if not found
     */
    get(key) {
        const value = this.cache.get(key);
        if (value !== undefined) {
            if (process.env.ENABLE_API_LOGGING === 'true') {
                console.log(`[CACHE] Local HIT for key: ${key}`);
            }
            return value;
        }
        return null;
    }

    /**
     * Set value in cache
     * @param {string} key - Cache key
     * @param {any} value - Value to store
     * @param {number} ttl - Time to live in seconds (optional)
     * @returns {boolean} True if success
     */
    set(key, value, ttl) {
        try {
            if (ttl) {
                return this.cache.set(key, value, ttl);
            }
            return this.cache.set(key, value);
        } catch (error) {
            console.error(`[CACHE ERROR] Failed to set key ${key}:`, error.message);
            return false;
        }
    }

    /**
     * Delete value from cache
     * @param {string} key - Cache key
     * @returns {number} Number of deleted entries
     */
    del(key) {
        return this.cache.del(key);
    }

    /**
     * Flush all keys
     */
    flush() {
        this.cache.flushAll();
        console.log('[CACHE] Local cache flushed');
    }

    /**
     * Get cache statistics
     */
    getStats() {
        return this.cache.getStats();
    }

    /**
     * Monitor cache usage
     */
    _startMonitoring() {
        // Log stats every hour
        setInterval(() => {
            const stats = this.getStats();
            const keys = this.cache.keys();
            console.log(`[CACHE STATS] Keys: ${keys.length}, Hits: ${stats.hits}, Misses: ${stats.misses}, Ksize: ${stats.ksize}, Vsize: ${stats.vsize}`);
        }, 60 * 60 * 1000);
    }
}

// Singleton instance
module.exports = new LocalCacheService();
