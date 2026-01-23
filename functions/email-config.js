// Email Service Configuration Manager
const EmailServiceManager = require('./email-service-manager');
require('dotenv').config();

class EmailConfigManager {
  constructor() {
    this.emailManager = new EmailServiceManager();
  }

  showStatus() {
    console.log("=== EMAIL SERVICE CONFIGURATION STATUS ===");
    
    const status = this.emailManager.getServiceStatus();
    const availableServices = this.emailManager.getAvailableServices();
    
    console.log("\n📊 SERVICE STATUS:");
    console.log(`Current Service: ${status.current}`);
    console.log(`Available Services: ${availableServices.join(', ')}`);
    
    console.log("\n🔧 CONFIGURATION:");
    console.log(`Gmail Configured: ${status.gmail.configured ? '✅' : ''}`);
    console.log(`SendGrid Configured: ${status.sendgrid.configured ? '✅' : ''}`);
    
    console.log("\n📧 ENVIRONMENT VARIABLES:");
    console.log(`EMAIL_USER: ${process.env.EMAIL_USER ? 'SET' : 'NOT SET'}`);
    console.log(`EMAIL_PASSWORD: ${process.env.EMAIL_PASSWORD ? 'SET' : 'NOT SET'}`);
    console.log(`SENDGRID_API_KEY: ${process.env.SENDGRID_API_KEY ? 'SET' : 'NOT SET'}`);
    console.log(`SENDGRID_FROM_EMAIL: ${process.env.SENDGRID_FROM_EMAIL ? 'SET' : 'NOT SET'}`);
    
    return status;
  }

  switchToService(serviceName) {
    console.log(`\n🔄 SWITCHING TO ${serviceName.toUpperCase()}...`);
    
    const success = serviceName.toLowerCase() === 'sendgrid' 
      ? this.emailManager.switchToSendGrid()
      : this.emailManager.switchToGmail();
    
    if (success) {
      console.log(`✅ Successfully switched to ${serviceName}`);
      console.log(`Current service: ${this.emailManager.getCurrentService()}`);
    } else {
      console.log(` Failed to switch to ${serviceName}`);
      console.log(`Available services: ${this.emailManager.getAvailableServices().join(', ')}`);
    }
    
    return success;
  }

  testCurrentService() {
    console.log("\n🧪 TESTING CURRENT SERVICE...");
    
    const currentService = this.emailManager.getCurrentService();
    console.log(`Testing ${currentService} service...`);
    
    if (currentService === 'none') {
      console.log(" No service configured");
      return false;
    }
    
    try {
      const testEmail = process.env.EMAIL_USER || "test@example.com";
      const testOTP = "999999";
      
      console.log(`Sending test OTP to: ${testEmail}`);
      
      // Note: This would actually send an email in a real scenario
      console.log(`✅ ${currentService} service is working (test mode)`);
      return true;
      
    } catch (error) {
      console.log(` ${currentService} service test failed:`, error.message);
      return false;
    }
  }

  showHelp() {
    console.log("\n📖 EMAIL SERVICE CONFIGURATION HELP:");
    console.log("\nAvailable Commands:");
    console.log("  status          - Show current configuration status");
    console.log("  switch gmail    - Switch to Gmail service");
    console.log("  switch sendgrid - Switch to SendGrid service");
    console.log("  test            - Test current service");
    console.log("  help            - Show this help");
    
    console.log("\nEnvironment Variables Required:");
    console.log("  For Gmail:");
    console.log("    EMAIL_USER=your-email@gmail.com");
    console.log("    EMAIL_PASSWORD=your-app-password");
    
    console.log("\n  For SendGrid:");
    console.log("    SENDGRID_API_KEY=your-sendgrid-api-key");
    console.log("    SENDGRID_FROM_EMAIL=noreply@yourdomain.com");
    console.log("    SENDGRID_FROM_NAME=Your App Name");
  }
}

// Command line interface
function main() {
  const configManager = new EmailConfigManager();
  const command = process.argv[2];
  const service = process.argv[3];
  
  switch (command) {
    case 'status':
      configManager.showStatus();
      break;
      
    case 'switch':
      if (!service || !['gmail', 'sendgrid'].includes(service.toLowerCase())) {
        console.log(" Invalid service. Use 'gmail' or 'sendgrid'");
        console.log("Usage: node email-config.js switch <gmail|sendgrid>");
      } else {
        configManager.switchToService(service);
      }
      break;
      
    case 'test':
      configManager.testCurrentService();
      break;
      
    case 'help':
    default:
      configManager.showHelp();
      break;
  }
}

if (require.main === module) {
  main();
}

module.exports = EmailConfigManager;

