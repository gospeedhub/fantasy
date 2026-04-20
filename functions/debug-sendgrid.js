// Quick SendGrid Diagnostic
const sgMail = require('@sendgrid/mail');
const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '.env') });

async function testSendGrid() {
  console.log("=== SENDGRID DIAGNOSTIC ===");
  const apiKey = process.env.SENDGRID_API_KEY;
  console.log("API Key found:", apiKey ? "YES (starts with " + apiKey.substring(0, 3) + ")" : "NO");
  console.log("From Email:", process.env.SENDGRID_FROM_EMAIL);
  
  if (!apiKey) {
    console.error("❌ ERROR: SENDGRID_API_KEY is missing in .env");
    return;
  }

  sgMail.setApiKey(apiKey);

  const msg = {
    to: process.env.SENDGRID_FROM_EMAIL, // Send to yourself
    from: {
        email: process.env.SENDGRID_FROM_EMAIL,
        name: process.env.SENDGRID_FROM_NAME || "Diagnostic Test"
    },
    subject: 'SendGrid Test Connection',
    text: 'If you receive this, your SendGrid configuration is working!',
    html: '<strong>If you receive this, your SendGrid configuration is working!</strong>',
  };

  try {
    console.log("\n⏳ Sending test email...");
    const response = await sgMail.send(msg);
    console.log("✅ SUCCESS! SendGrid is working perfectly.");
    console.log("Response Status:", response[0].statusCode);
  } catch (error) {
    console.error("\n❌ SENDGRID ERROR:");
    console.error("Status Code:", error.code);
    
    if (error.response && error.response.body) {
      console.error("Details:", JSON.stringify(error.response.body, null, 2));
    } else {
      console.error("Error Message:", error.message);
    }
    
    console.log("\n💡 COMMON FIXES:");
    console.log("1. Check if the 'From Email' is a 'Verified Sender' in your SendGrid dashboard.");
    console.log("2. Ensure the API Key has 'Mail Send' permissions.");
    console.log("3. Verify the API Key is not restricted to specific IP addresses.");
    console.log("4. Check if the API Key has been deleted or changed.");
  }
}

testSendGrid();
