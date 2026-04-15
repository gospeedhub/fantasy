const { PubSub } = require("@google-cloud/pubsub");

/**
 * PubSubService
 * Handles reliable message publishing to Google Cloud Pub/Sub topics.
 * This is used for decoupled, reliable background execution in high-scale scenarios.
 */
class PubSubService {
  constructor() {
    const options = {};
    
    // Automatically connect to local emulator if detected
    if (process.env.FUNCTIONS_EMULATOR || process.env.FIRESTORE_EMULATOR_HOST) {
      process.env.PUBSUB_EMULATOR_HOST = "localhost:8085";
      options.apiEndpoint = "localhost:8085";
      options.projectId = "gospeed-hub";
      console.log("[PUBSUB SERVICE] 📍 Connecting to Local Pub/Sub Emulator at localhost:8085");
    }
    
    this.pubsub = new PubSub(options);
    this.logger = {
      info: (msg) => console.log(`[PUBSUB SERVICE] ${msg}`),
      error: (msg) => console.error(`[PUBSUB SERVICE ERROR] ${msg}`),
    };
  }

  /**
   * Publish a message to a specific topic
   * @param {string} topicName - The name of the Pub/Sub topic
   * @param {object} data - The JSON payload to send
   * @returns {Promise<string>} - The message ID
   */
  async publishMessage(topicName, data) {
    try {
      this.logger.info(`Publishing message to topic: ${topicName}`);
      
      const topic = this.pubsub.topic(topicName);
      
      // Ensure the topic exists (minimal overhead, but ensures reliability)
      // For high performance, we could skip this if we know it exists
      /* 
      const [exists] = await topic.exists();
      if (!exists) {
        this.logger.info(`Topic ${topicName} does not exist. Creating it...`);
        await this.pubsub.createTopic(topicName);
      }
      */

      const messageBuffer = Buffer.from(JSON.stringify(data));
      const messageId = await topic.publishMessage({ data: messageBuffer });
      
      this.logger.info(`Message published successfully. ID: ${messageId}`);
      return messageId;
    } catch (error) {
      this.logger.error(`Failed to publish message: ${error.message}`);
      throw error;
    }
  }
}

module.exports = new PubSubService();
