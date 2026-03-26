// Comprehensive SendGrid Test Script
const SendGridService = require("./sendgrid-service");
require("dotenv").config();

console.log("=== SENDGRID COMPREHENSIVE TEST ===");

async function testSendGridComprehensive() {
  const sendGridService = new SendGridService();

  console.log("\n=== CONFIGURATION CHECK ===");
  console.log("SENDGRID_API_KEY:", process.env.SENDGRID_API_KEY ? "SET" : "NOT SET");
  console.log("SENDGRID_FROM_EMAIL:", process.env.SENDGRID_FROM_EMAIL || "NOT SET");
  console.log("SENDGRID_FROM_NAME:", process.env.SENDGRID_FROM_NAME || "NOT SET");
  console.log("SendGrid Service Configured:", sendGridService.isConfigured());

  if (!sendGridService.isConfigured()) {
    console.log("❌ SendGrid not configured. Please set SENDGRID_API_KEY in .env file");
    return;
  }

  console.log("\n=== TESTING SENDGRID API CONNECTION ===");
  try {
    // Test API key validity by making a simple request
    const sgMail = require("@sendgrid/mail");
    sgMail.setApiKey(process.env.SENDGRID_API_KEY);

    // Test with a simple API call using the correct method
    const testResponse = await sgMail.request({
      method: "GET",
      url: "/v3/user/profile",
    });

    console.log("✅ SendGrid API connection successful");
    console.log("User Profile:", testResponse.body);
  } catch (error) {
    console.log("❌ SendGrid API connection failed:");
    console.log("Error Code:", error.code);
    console.log("Error Message:", error.message);
    console.log("Error Response:", error.response?.body);

    if (error.code === 401) {
      console.log("\n🔍 DIAGNOSIS: Invalid API Key");
      console.log("Solution: Check your SENDGRID_API_KEY in .env file");
    } else if (error.code === 403) {
      console.log("\n🔍 DIAGNOSIS: Insufficient permissions");
      console.log("Solution: Ensure API key has 'Full Access' permissions");
    } else if (error.message.includes("sgMail.request is not a function")) {
      console.log("\n🔍 DIAGNOSIS: SendGrid API method issue");
      console.log("Solution: Check SendGrid package version and API usage");
      console.log("Skipping API test, proceeding with email test...");
    }
  }

  console.log("\n=== TESTING EMAIL SENDING ===");
  try {
    const testEmail = process.env.EMAIL_USER || "test@example.com";
    const testOTP = "123456";

    console.log(`Sending test OTP to: ${testEmail}`);
    const result = await sendGridService.sendOTP(testEmail, testOTP, "Test User");

    console.log("✅ SendGrid OTP email sent successfully!");
    console.log("Result:", result);
  } catch (error) {
    console.log("❌ SendGrid OTP email failed:");
    console.log("Error Code:", error.code);
    console.log("Error Message:", error.message);
    console.log("Error Response:", error.response?.body);

    // Common SendGrid error diagnoses
    if (error.code === 400) {
      console.log("\n🔍 DIAGNOSIS: Bad Request");
      if (error.response?.body?.errors) {
        error.response.body.errors.forEach((err) => {
          console.log(`- ${err.message}`);
          if (err.message.includes("from")) {
            console.log("  Solution: Verify sender identity in SendGrid dashboard");
          }
          if (err.message.includes("to")) {
            console.log("  Solution: Check recipient email format");
          }
        });
      }
    } else if (error.code === 401) {
      console.log("\n🔍 DIAGNOSIS: Authentication failed");
      console.log("Solution: Check API key validity");
    } else if (error.code === 403) {
      console.log("\n🔍 DIAGNOSIS: Forbidden");
      console.log("Solution: Check API key permissions and sender verification");
    }
  }

  console.log("\n=== TESTING PASSWORD RESET EMAIL ===");
  try {
    const testEmail = process.env.EMAIL_USER || "test@example.com";
    const testOTP = "654321";

    console.log(`Sending test password reset to: ${testEmail}`);
    const result = await sendGridService.sendPasswordResetOTP(testEmail, testOTP);

    console.log("✅ SendGrid password reset email sent successfully!");
    console.log("Result:", result);
  } catch (error) {
    console.log("❌ SendGrid password reset email failed:");
    console.log("Error Code:", error.code);
    console.log("Error Message:", error.message);
    console.log("Error Response:", error.response?.body);
  }

  console.log("\n=== SENDGRID STATISTICS ===");
  try {
    const stats = await sendGridService.getEmailStats();
    if (stats) {
      console.log("Email Statistics:", stats);
    } else {
      console.log("No statistics available");
    }
  } catch (error) {
    console.log("Failed to get statistics:", error.message);
  }

  console.log("\n=== COMMON SENDGRID ISSUES CHECKLIST ===");
  console.log("1. ✅ API Key set in environment variables");
  console.log("2. ❓ Sender identity verified in SendGrid dashboard");
  console.log("3. ❓ API key has 'Full Access' permissions");
  console.log("4. ❓ Domain authentication set up (if using custom domain)");
  console.log("5. ❓ Single sender verification completed");
  console.log("6. ❓ Check spam folder for test emails");
  console.log("7. ❓ Check SendGrid activity feed for delivery status");
}

testSendGridComprehensive().catch(console.error);
