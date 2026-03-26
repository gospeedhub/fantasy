const { onCall } = require("firebase-functions/v2/https");
const logger = require("firebase-functions/logger");
require("dotenv").config();

exports.testEmailConfig = onCall(async (request) => {
  logger.info("=== EMAIL CONFIG TEST ===");
  logger.info("EMAIL_USER:", process.env.EMAIL_USER);
  logger.info("EMAIL_PASSWORD:", process.env.EMAIL_PASSWORD ? "***SET***" : "NOT SET");
  logger.info("PROJECT_ID:", process.env.PROJECT_ID);

  // Test EmailService initialization
  const EmailService = require("./email-service");
  const emailService = new EmailService();

  logger.info("EmailService configured:", emailService.isConfigured());

  return {
    emailUser: process.env.EMAIL_USER,
    emailPasswordSet: !!process.env.EMAIL_PASSWORD,
    projectId: process.env.PROJECT_ID,
    emailServiceConfigured: emailService.isConfigured(),
  };
});

