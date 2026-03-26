// Test script for Email Service Manager
const EmailServiceManager = require("./email-service-manager");
require("dotenv").config();

console.log("=== EMAIL SERVICE MANAGER TEST ===");

async function testServiceSwitching() {
  const emailManager = new EmailServiceManager();

  console.log("\n=== INITIAL STATUS ===");
  const initialStatus = emailManager.getServiceStatus();
  console.log("Service Status:", initialStatus);
  console.log("Available Services:", emailManager.getAvailableServices());
  console.log("Current Service:", emailManager.getCurrentService());

  if (!emailManager.isAnyServiceConfigured()) {
    console.log("❌ No email services are configured!");
    console.log("Please set up SendGrid or Gmail credentials in .env file");
    return;
  }

  // Test switching to SendGrid
  console.log("\n=== TESTING SENDGRID SWITCH ===");
  if (emailManager.getAvailableServices().includes("sendgrid")) {
    const sendGridSuccess = emailManager.switchToSendGrid();
    console.log("Switch to SendGrid:", sendGridSuccess ? "✅ Success" : "❌ Failed");

    if (sendGridSuccess) {
      console.log("Testing SendGrid OTP...");
      try {
        const testEmail = process.env.EMAIL_USER || "test@example.com";
        const result = await emailManager.sendOTP(testEmail, "123456", "Test User");
        console.log("✅ SendGrid OTP sent successfully!");
      } catch (error) {
        console.log("❌ SendGrid OTP failed:", error.message);
      }
    }
  } else {
    console.log("⚠️ SendGrid not available");
  }

  // Test switching to Gmail
  console.log("\n=== TESTING GMAIL SWITCH ===");
  if (emailManager.getAvailableServices().includes("gmail")) {
    const gmailSuccess = emailManager.switchToGmail();
    console.log("Switch to Gmail:", gmailSuccess ? "✅ Success" : "❌ Failed");

    if (gmailSuccess) {
      console.log("Testing Gmail OTP...");
      try {
        const testEmail = process.env.EMAIL_USER || "test@example.com";
        const result = await emailManager.sendOTP(testEmail, "654321", "Test User");
        console.log("✅ Gmail OTP sent successfully!");
      } catch (error) {
        console.log("❌ Gmail OTP failed:", error.message);
      }
    }
  } else {
    console.log("⚠️ Gmail not available");
  }

  console.log("\n=== FINAL STATUS ===");
  const finalStatus = emailManager.getServiceStatus();
  console.log("Final Service:", emailManager.getCurrentService());
  console.log("Service Status:", finalStatus);
}

testServiceSwitching().catch(console.error);

