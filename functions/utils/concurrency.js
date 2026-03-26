/**
 * Process operations in parallel with concurrency limit
 * @param {Array<Function>} operations - Array of functions that return promises
 * @param {number} limit - Max concurrent operations
 * @returns {Promise<Array<Object>>} All results (settled)
 */
async function processInParallel(operations, limit = 15) {
    const results = [];
    const executing = [];

    for (const operation of operations) {
        const promise = operation().then((result) => {
            executing.splice(executing.indexOf(promise), 1);
            return result;
        });

        executing.push(promise);
        results.push(promise);

        if (executing.length >= limit) {
            await Promise.race(executing);
        }
    }

    return Promise.allSettled(results);
}

/**
 * Process operations in batches for better performance
 * @param {Array<Function>} operations - Array of functions that return promises
 * @param {number} batchSize - Size of each batch
 * @param {number} delayBetweenBatches - Delay in ms between batches
 * @returns {Promise<Array<Object>>} All results (settled)
 */
async function processInBatches(operations, batchSize = 100, delayBetweenBatches = 100) {
    const results = [];

    for (let i = 0; i < operations.length; i += batchSize) {
        const batch = operations.slice(i, i + batchSize);
        const batchResults = await processInParallel(batch);
        results.push(...batchResults);

        // Small delay between batches to prevent overwhelming the system
        if (i + batchSize < operations.length) {
            await new Promise((resolve) => setTimeout(resolve, delayBetweenBatches));
        }
    }

    return results;
}

module.exports = {
    processInParallel,
    processInBatches,
};
