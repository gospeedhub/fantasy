// Test script to check environment variables in Firebase Functions
const { onCall } = require("firebase-functions/v2/https");
const logger = require("firebase-functions/logger");

exports.debugEmailConfig = onCall(async (request) => {
  logger.info("=== EMAIL CONFIG DEBUG ===");

  // Check all possible environment variable sources
  const envVars = {
    EMAIL_USER: process.env.EMAIL_USER,
    EMAIL_USERNAME: process.env.EMAIL_USERNAME,
    EMAIL_PASSWORD: process.env.EMAIL_PASSWORD,
    EMAIL_PASS: process.env.EMAIL_PASS,
    NODE_ENV: process.env.NODE_ENV,
    FUNCTION_NAME: process.env.FUNCTION_NAME,
    FUNCTION_REGION: process.env.FUNCTION_REGION,
  };

  logger.info("Environment variables:", envVars);

  // Test EmailService
  const EmailService = require("./email-service");
  const emailService = new EmailService();

  logger.info("EmailService configured:", emailService.isConfigured());

  return {
    environmentVariables: envVars,
    emailServiceConfigured: emailService.isConfigured(),
    timestamp: new Date().toISOString(),
  };
});

