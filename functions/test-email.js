const nodemailer = require("nodemailer");
require("dotenv").config();

console.log("=== EMAIL SERVICE DIAGNOSTIC ===");
console.log("EMAIL_USER:", process.env.EMAIL_USER);
console.log("EMAIL_PASSWORD:", process.env.EMAIL_PASSWORD ? "***SET***" : "NOT SET");
console.log("PROJECT_ID:", process.env.PROJECT_ID);

// Test email service initialization
console.log("\n=== TESTING EMAIL SERVICE INITIALIZATION ===");

try {
  const transporter = nodemailer.createTransport({
    service: "gmail",
    auth: {
      user: process.env.EMAIL_USER,
      pass: process.env.EMAIL_PASSWORD,
    },
  });

  console.log("✅ Transporter created successfully");

  // Test connection
  transporter.verify((error, success) => {
    if (error) {
      console.log("❌ SMTP Connection failed:", error.message);
      console.log("Error code:", error.code);
      console.log("Error command:", error.command);
    } else {
      console.log("✅ SMTP Connection successful");
      console.log("Server is ready to take our messages");
    }
  });
} catch (error) {
  console.log("❌ Failed to create transporter:", error.message);
}

// Test sending a simple email
console.log("\n=== TESTING EMAIL SENDING ===");

async function testEmailSending() {
  try {
    const transporter = nodemailer.createTransport({
      service: "gmail",
      auth: {
        user: process.env.EMAIL_USER,
        pass: process.env.EMAIL_PASSWORD,
      },
    });

    const mailOptions = {
      from: process.env.EMAIL_USER,
      to: process.env.EMAIL_USER, // Send to self for testing
      subject: "Test Email - Fantasy League",
      text: "This is a test email to verify SMTP configuration.",
      html: "<p>This is a test email to verify SMTP configuration.</p>",
    };

    const result = await transporter.sendMail(mailOptions);
    console.log("✅ Test email sent successfully");
    console.log("Message ID:", result.messageId);
    console.log("Response:", result.response);
  } catch (error) {
    console.log("❌ Failed to send test email:", error.message);
    console.log("Error code:", error.code);
    console.log("Error command:", error.command);

    if (error.code === "EAUTH") {
      console.log("\n🔍 AUTHENTICATION ISSUE DETECTED:");
      console.log("- Check if 2FA is enabled on Gmail account");
      console.log("- Verify app password is correct");
      console.log("- Ensure 'Less secure app access' is enabled (if not using app password)");
    }

    if (error.code === "ECONNECTION") {
      console.log("\n🔍 CONNECTION ISSUE DETECTED:");
      console.log("- Check internet connection");
      console.log("- Verify Gmail SMTP settings");
      console.log("- Check firewall/antivirus blocking SMTP");
    }
  }
}

testEmailSending();
