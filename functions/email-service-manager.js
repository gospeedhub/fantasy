const EmailService = require("./email-service");
const SendGridService = require("./sendgrid-service");
const TurboSmtpService = require("./turbo-smtp-service");

class EmailServiceManager {
  constructor() {
    this.gmailService = new EmailService();
    this.sendGridService = new SendGridService();
    this.turboSmtpService = new TurboSmtpService();
    this.currentService = this.getDefaultService();

    console.log("=== EMAIL SERVICE MANAGER INITIALIZED ===");
    console.log("Gmail Service configured:", this.gmailService.isConfigured());
    console.log("SendGrid Service configured:", this.sendGridService.isConfigured());
    console.log("turboSMTP Service configured:", this.turboSmtpService.isConfigured());
    console.log("Current service:", this.currentService);
  }

  getDefaultService() {
    // Priority: turboSMTP > Gmail > SendGrid
    if (this.turboSmtpService.isConfigured()) {
      return "turbosmtp";
    } else if (this.gmailService.isConfigured()) {
      return "gmail";
    } else if (this.sendGridService.isConfigured()) {
      return "sendgrid";
    }
    return "none";
  }

  setService(serviceName) {
    if (serviceName === "turbosmtp" && this.turboSmtpService.isConfigured()) {
      this.currentService = "turbosmtp";
      console.log("✅ Switched to turboSMTP service");
      return true;
    } else if (serviceName === "sendgrid" && this.sendGridService.isConfigured()) {
      this.currentService = "sendgrid";
      console.log("✅ Switched to SendGrid service");
      return true;
    } else if (serviceName === "gmail" && this.gmailService.isConfigured()) {
      this.currentService = "gmail";
      console.log("✅ Switched to Gmail service");
      return true;
    } else {
      console.log(` Cannot switch to ${serviceName}. Service not configured.`);
      return false;
    }
  }

  getCurrentService() {
    return this.currentService;
  }

  getServiceStatus() {
    return {
      current: this.currentService,
      turbosmtp: {
        configured: this.turboSmtpService.isConfigured(),
        available: this.turboSmtpService.isConfigured(),
      },
      gmail: {
        configured: this.gmailService.isConfigured(),
        available: this.gmailService.isConfigured(),
      },
      sendgrid: {
        configured: this.sendGridService.isConfigured(),
        available: this.sendGridService.isConfigured(),
      },
      available: this.isAnyServiceConfigured(),
    };
  }

  isAnyServiceConfigured() {
    return this.turboSmtpService.isConfigured() || this.gmailService.isConfigured() || this.sendGridService.isConfigured();
  }

  async sendOTP(email, otp, displayName = "User") {
    console.log(`📧 Sending OTP to ${email} using ${this.currentService} service`);

    try {
      if (this.currentService === "turbosmtp") {
        return await this.turboSmtpService.sendOTP(email, otp, displayName);
      } else if (this.currentService === "sendgrid") {
        return await this.sendGridService.sendOTP(email, otp, displayName);
      } else if (this.currentService === "gmail") {
        return await this.gmailService.sendOTP(email, otp, displayName);
      } else {
        throw new Error("No email service configured");
      }
    } catch (error) {
      console.error(` Failed to send OTP using ${this.currentService}:`, error.message);
      throw error;
    }
  }

  async sendPasswordResetOTP(email, otp) {
    console.log(`📧 Sending password reset OTP to ${email} using ${this.currentService} service`);

    try {
      if (this.currentService === "turbosmtp") {
        return await this.turboSmtpService.sendPasswordResetOTP(email, otp);
      } else if (this.currentService === "sendgrid") {
        return await this.sendGridService.sendPasswordResetOTP(email, otp);
      } else if (this.currentService === "gmail") {
        return await this.gmailService.sendPasswordResetOTP(email, otp);
      } else {
        throw new Error("No email service configured");
      }
    } catch (error) {
      console.error(` Failed to send password reset OTP using ${this.currentService}:`, error.message);
      throw error;
    }
  }

  async sendAdminInvite(email, inviteLink, role = "admin") {
    console.log(`📧 Sending admin invite to ${email} using ${this.currentService} service`);
    try {
      if (this.currentService === "turbosmtp") {
        return await this.turboSmtpService.sendAdminInvite(email, inviteLink, role);
      } else if (this.currentService === "sendgrid") {
        return await this.sendGridService.sendAdminInvite(email, inviteLink, role);
      } else if (this.currentService === "gmail") {
        return await this.gmailService.sendAdminInvite(email, inviteLink, role);
      } else {
        throw new Error("No email service configured");
      }
    } catch (error) {
      console.error(` Failed to send admin invite using ${this.currentService}:`, error.message);
      throw error;
    }
  }

  async sendAdminAccountDetails(email, password, role = "admin", displayName = "Admin", baseUrl = null) {
    console.log(`📧 Sending admin account details to ${email} using ${this.currentService} service`);
    try {
      if (this.currentService === "turbosmtp") {
        return await this.turboSmtpService.sendAdminAccountDetails(email, password, role, displayName, baseUrl);
      } else if (this.currentService === "sendgrid") {
        return await this.sendGridService.sendAdminAccountDetails(email, password, role, displayName, baseUrl);
      } else if (this.currentService === "gmail") {
        return await this.gmailService.sendAdminAccountDetails(email, password, role, displayName, baseUrl);
      } else {
        throw new Error("No email service configured");
      }
    } catch (error) {
      console.error(` Failed to send admin account details using ${this.currentService}:`, error.message);
      throw error;
    }
  }

  async sendPasswordResetLink(email, resetLink, displayName = "Admin") {
    console.log(`📧 Sending password reset link to ${email} using ${this.currentService} service`);
    try {
      if (this.currentService === "turbosmtp") {
        return await this.turboSmtpService.sendPasswordResetLink(email, resetLink, displayName);
      } else if (this.currentService === "sendgrid") {
        return await this.sendGridService.sendPasswordResetLink(email, resetLink, displayName);
      } else if (this.currentService === "gmail") {
        return await this.gmailService.sendPasswordResetLink(email, resetLink, displayName);
      } else {
        throw new Error("No email service configured");
      }
    } catch (error) {
      console.error(` Failed to send password reset link using ${this.currentService}:`, error.message);
      throw error;
    }
  }

  // Service switching functions
  switchToSendGrid() {
    return this.setService("sendgrid");
  }

  switchToGmail() {
    return this.setService("gmail");
  }

  // Get available services
  getAvailableServices() {
    const services = [];
    if (this.turboSmtpService.isConfigured()) services.push("turbosmtp");
    if (this.gmailService.isConfigured()) services.push("gmail");
    if (this.sendGridService.isConfigured()) services.push("sendgrid");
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
      if (this.currentService === "turbosmtp") {
        return await this.turboSmtpService.sendWeeklySummary(email, displayName, htmlContent, textContent, subject);
      } else if (this.currentService === "sendgrid") {
        return await this.sendGridService.sendWeeklySummary(email, displayName, htmlContent, textContent, subject);
      } else if (this.currentService === "gmail") {
        return await this.gmailService.sendWeeklySummary(email, displayName, htmlContent, textContent, subject);
      } else {
        throw new Error("No email service configured");
      }
    } catch (error) {
      console.error(` Failed to send weekly summary using ${this.currentService}:`, error.message);
      throw error;
    }
  }
}

module.exports = EmailServiceManager;

