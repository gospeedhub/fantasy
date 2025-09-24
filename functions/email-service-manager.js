const EmailService = require("./email-service");
const SendGridService = require("./sendgrid-service");

class EmailServiceManager {
  constructor() {
    this.gmailService = new EmailService();
    this.sendGridService = new SendGridService();
    this.currentService = this.getDefaultService();
    
    console.log("=== EMAIL SERVICE MANAGER INITIALIZED ===");
    console.log("Gmail Service configured:", this.gmailService.isConfigured());
    console.log("SendGrid Service configured:", this.sendGridService.isConfigured());
    console.log("Current service:", this.currentService);
  }

  getDefaultService() {
    // Priority: SendGrid first, then Gmail
    if (this.sendGridService.isConfigured()) {
      return 'sendgrid';
    } else if (this.gmailService.isConfigured()) {
      return 'gmail';
    } else {
      return 'none';
    }
  }

  setService(serviceName) {
    if (serviceName === 'sendgrid' && this.sendGridService.isConfigured()) {
      this.currentService = 'sendgrid';
      console.log("✅ Switched to SendGrid service");
      return true;
    } else if (serviceName === 'gmail' && this.gmailService.isConfigured()) {
      this.currentService = 'gmail';
      console.log("✅ Switched to Gmail service");
      return true;
    } else {
      console.log(`❌ Cannot switch to ${serviceName}. Service not configured.`);
      return false;
    }
  }

  getCurrentService() {
    return this.currentService;
  }

  getServiceStatus() {
    return {
      current: this.currentService,
      gmail: {
        configured: this.gmailService.isConfigured(),
        available: this.gmailService.isConfigured()
      },
      sendgrid: {
        configured: this.sendGridService.isConfigured(),
        available: this.sendGridService.isConfigured()
      },
      available: this.isAnyServiceConfigured()
    };
  }

  isAnyServiceConfigured() {
    return this.gmailService.isConfigured() || this.sendGridService.isConfigured();
  }

  async sendOTP(email, otp, displayName = "User") {
    console.log(`📧 Sending OTP to ${email} using ${this.currentService} service`);
    
    try {
      if (this.currentService === 'sendgrid') {
        return await this.sendGridService.sendOTP(email, otp, displayName);
      } else if (this.currentService === 'gmail') {
        return await this.gmailService.sendOTP(email, otp, displayName);
      } else {
        throw new Error("No email service configured");
      }
    } catch (error) {
      console.error(`❌ Failed to send OTP using ${this.currentService}:`, error.message);
      throw error;
    }
  }

  async sendPasswordResetOTP(email, otp) {
    console.log(`📧 Sending password reset OTP to ${email} using ${this.currentService} service`);
    
    try {
      if (this.currentService === 'sendgrid') {
        return await this.sendGridService.sendPasswordResetOTP(email, otp);
      } else if (this.currentService === 'gmail') {
        return await this.gmailService.sendPasswordResetOTP(email, otp);
      } else {
        throw new Error("No email service configured");
      }
    } catch (error) {
      console.error(`❌ Failed to send password reset OTP using ${this.currentService}:`, error.message);
      throw error;
    }
  }

  // Service switching functions
  switchToSendGrid() {
    return this.setService('sendgrid');
  }

  switchToGmail() {
    return this.setService('gmail');
  }

  // Get available services
  getAvailableServices() {
    const services = [];
    if (this.gmailService.isConfigured()) services.push('gmail');
    if (this.sendGridService.isConfigured()) services.push('sendgrid');
    return services;
  }

  /**
   * Send weekly summary email
   * @param {string} email - User email
   * @param {string} displayName - User display name
   * @param {string} htmlContent - HTML email content
   * @param {string} textContent - Plain text email content
   * @param {string} subject - Email subject
   */
  async sendWeeklySummary(email, displayName, htmlContent, textContent, subject) {
    console.log(`📧 Sending weekly summary to ${email} using ${this.currentService} service`);
    
    try {
      if (this.currentService === 'sendgrid') {
        return await this.sendGridService.sendWeeklySummary(email, displayName, htmlContent, textContent, subject);
      } else if (this.currentService === 'gmail') {
        return await this.gmailService.sendWeeklySummary(email, displayName, htmlContent, textContent, subject);
      } else {
        throw new Error("No email service configured");
      }
    } catch (error) {
      console.error(`❌ Failed to send weekly summary using ${this.currentService}:`, error.message);
      throw error;
    }
  }
}

module.exports = EmailServiceManager;

