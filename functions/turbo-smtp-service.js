const nodemailer = require("nodemailer");
const { getAdminAccountHTML, getAdminAccountText, getPasswordResetHTML, getPasswordResetText } = require("./email-templates");

class TurboSmtpService {
  constructor() {
    this.transporter = null;
    this.initializeService();
  }

  initializeService() {
    try {
      if (process.env.TURBOSMTP_USER && process.env.TURBOSMTP_PASS) {
        this.transporter = nodemailer.createTransport({
          host: "pro.turbo-smtp.com",
          port: 587,
          secure: false, // true for 465, false for other ports
          auth: {
            user: process.env.TURBOSMTP_USER,
            pass: process.env.TURBOSMTP_PASS,
          },
        });
        console.log("✅ turboSMTP service initialized successfully");
      } else {
        console.warn("turboSMTP credentials not found in .env. Service will be disabled.");
      }
    } catch (error) {
      console.error("Failed to initialize turboSMTP service:", error);
    }
  }

  isConfigured() {
    return this.transporter !== null;
  }

  async sendMail(options) {
    if (!this.transporter) throw new Error("turboSMTP service not configured");
    
    const mailOptions = {
      from: process.env.TURBOSMTP_FROM || "noreply@gospeedhub.com",
      ...options,
    };

    try {
      const info = await this.transporter.sendMail(mailOptions);
      console.log(`✅ Email sent via turboSMTP: ${info.messageId}`);
      return info;
    } catch (error) {
      console.error("turboSMTP send error:", error);
      throw error;
    }
  }

  // --- Service Methods matching Manager interface ---

  async sendOTP(email, otp, displayName = "User") {
    return this.sendMail({
      to: email,
      subject: "GoSpeed Hub - Your Verification Code",
      text: `Hi ${displayName},\n\nYour verification code is: ${otp}\n\nThis code expires in 10 minutes.\n\n— GoSpeed Hub Team`,
      html: `<h3>GoSpeed Hub</h3><p>Hi ${displayName},</p><p>Your verification code is: <strong>${otp}</strong></p><p>Expires in 10 minutes.</p>`,
    });
  }

  async sendPasswordResetOTP(email, otp) {
    return this.sendMail({
      to: email,
      subject: "GoSpeed Hub - Password Reset Code",
      text: `Use this code to reset your password: ${otp}\n\nExpires in 15 minutes.`,
      html: `<h3>Password Reset</h3><p>Use the code below to reset your password:</p><h2>${otp}</h2><p>Expires in 15 minutes.</p>`,
    });
  }

  async sendAdminInvite(email, inviteLink, role = "admin") {
    return this.sendMail({
      to: email,
      subject: "GoSpeed Hub Admin Invitation",
      html: `<h3>Admin Invitation</h3><p>You have been invited as a <strong>${role}</strong>.</p><a href="${inviteLink}">Accept Invitation</a>`,
    });
  }

  async sendAdminAccountDetails(email, password, role = "admin", displayName = "Admin", baseUrl = null) {
    return this.sendMail({
      to: email,
      subject: "Your GoSpeed Hub Admin Account",
      text: getAdminAccountText(email, password, role, displayName, baseUrl),
      html: getAdminAccountHTML(email, password, role, displayName, baseUrl),
    });
  }

  async sendPasswordResetLink(email, resetLink, displayName = "Admin") {
    return this.sendMail({
      to: email,
      subject: "Reset Your GoSpeed Hub Password",
      text: getPasswordResetText(displayName, resetLink),
      html: getPasswordResetHTML(displayName, resetLink),
    });
  }

  async sendWeeklySummary(email, displayName, htmlContent, textContent, subject) {
    return this.sendMail({
      to: email,
      subject: subject,
      html: htmlContent,
      text: textContent,
    });
  }
}

module.exports = TurboSmtpService;
