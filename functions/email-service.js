const nodemailer = require("nodemailer");

class EmailService {
  constructor() {
    this.transporter = null;
    this.initializeTransporter();
  }

  initializeTransporter() {
    try {
      if (process.env.EMAIL_USER && process.env.EMAIL_PASSWORD) {
        // Gmail configuration
        this.transporter = nodemailer.createTransport({
          service: "gmail",
          auth: {
            user: process.env.EMAIL_USER,
            pass: process.env.EMAIL_PASSWORD,
          },
        });
      } else {
        console.warn(
          "No Gmail credentials found in .env (EMAIL_USER, EMAIL_PASSWORD). Email functionality will be disabled."
        );
        this.transporter = null;
      }
    } catch (error) {
      console.error("Failed to initialize email transporter:", error);
      this.transporter = null;
    }
  }

  async sendOTP(email, otp, displayName = "User") {
    if (!this.transporter) throw new Error("Email service not configured");

    const mailOptions = {
      from: this.getFromEmail(),
      to: email,
      subject: "Fantasy League - Your Verification Code",
      html: this.getOTPTemplate(otp, displayName),
      text: this.getTextVersion(otp, displayName),
    };

    return this.transporter.sendMail(mailOptions);
  }

  async sendPasswordResetOTP(email, otp) {
    if (!this.transporter) throw new Error("Email service not configured");

    const mailOptions = {
      from: this.getFromEmail(),
      to: email,
      subject: "Fantasy League - Password Reset Code",
      html: this.getPasswordResetTemplate(otp),
      text: this.getPasswordResetTextVersion(otp),
    };

    return this.transporter.sendMail(mailOptions);
  }

  // --- Email Templates (kept same as yours) ---
  getOTPTemplate(otp, displayName) {
    return `
      <html>
      <body>
        <h2>Hi ${displayName},</h2>
        <p>Your verification code is:</p>
        <h1>${otp}</h1>
        <p>This code will expire in 10 minutes.</p>
      </body>
      </html>
    `;
  }

  getTextVersion(otp, displayName) {
    return `Hi ${displayName},\nYour verification code is: ${otp}\nThis code will expire in 10 minutes.`;
  }

  getPasswordResetTemplate(otp) {
    return `
      <html>
      <body>
        <h2>Password Reset Request</h2>
        <p>Your reset code is:</p>
        <h1>${otp}</h1>
        <p>This code will expire in 15 minutes.</p>
      </body>
      </html>
    `;
  }

  getPasswordResetTextVersion(otp) {
    return `Your password reset code is: ${otp}\nThis code will expire in 15 minutes.`;
  }

  getFromEmail() {
    return process.env.EMAIL_USER || "noreply@fantasyleague.com";
  }

  isConfigured() {
    return this.transporter !== null;
  }
}

module.exports = EmailService;
