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

  // --- Professional Email Templates ---
  getOTPTemplate(otp, displayName) {
    return `
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Verify Your Email</title>
</head>
<body style="margin:0; padding:0; font-family:Roboto, Arial, sans-serif; background-color:#f2f4f7;">

  <table width="100%" cellpadding="0" cellspacing="0" style="background-color:#f2f4f7; padding:20px 0;">
    <tr>
      <td align="center">

        <!-- Container -->
        <table width="100%" cellpadding="0" cellspacing="0" style="max-width:500px; background:#ffffff; border-radius:8px; border:1px solid #e0e0e0;">
          
          <!-- Header -->
          <tr>
            <td style="padding:24px; text-align:center; border-bottom:1px solid #f0f0f0;">
              <h1 style="margin:0; font-size:20px; font-weight:600; color:#202124;">Fantasy League</h1>
            </td>
          </tr>

          <!-- Body -->
          <tr>
            <td style="padding:24px;">
              <p style="margin:0 0 16px; font-size:16px; color:#202124;">Hi ${displayName},</p>
              <p style="margin:0 0 24px; font-size:14px; color:#5f6368;">
                Please verify your email address using the code below:
              </p>

              <!-- OTP Box -->
              <div style="text-align:center; margin:24px 0;">
                <div style="display:inline-block; padding:14px 24px; border:1px solid #dadce0; border-radius:6px; font-size:22px; font-weight:600; font-family:monospace; color:#202124; letter-spacing:3px; background:#f8f9fa;">
                  ${otp}
                </div>
                <p style="margin-top:12px; font-size:12px; color:#d93025;">⏰ Expires in 10 minutes</p>
              </div>

              <!-- Security Note -->
              <div style="background:#fef7e0; border:1px solid #f9e3a1; border-radius:6px; padding:12px; margin:20px 0;">
                <p style="margin:0; font-size:13px; color:#5f6368;">
                  <strong>Security:</strong> Never share this code with anyone.
                </p>
              </div>

              <p style="margin:0; font-size:13px; color:#5f6368;">
                If you didn't request this code, please ignore this email.
              </p>
            </td>
          </tr>

          <!-- Footer -->
          <tr>
            <td style="padding:16px; text-align:center; background:#f8f9fa; border-top:1px solid #e0e0e0; border-radius:0 0 8px 8px;">
              <p style="margin:0; font-size:12px; color:#9aa0a6;">
                © ${new Date().getFullYear()} Fantasy League. All rights reserved.
              </p>
            </td>
          </tr>

        </table>
      </td>
    </tr>
  </table>

</body>
</html>
    `;
  }

  getTextVersion(otp, displayName) {
    return `
Hi ${displayName},

Welcome to Fantasy League! To complete your registration and secure your account, please verify your email address using the code below.

Your verification code is: ${otp}

This code will expire in 10 minutes.

Security Notice: Never share this code with anyone. Fantasy League will never ask for your verification code via phone or email.

If you didn't request this code, please ignore this email or contact our support team.

---
Fantasy League
Your Ultimate Sports Experience

This email was sent to you because a verification was requested for your Fantasy League account.
© ${new Date().getFullYear()} Fantasy League. All rights reserved.
    `;
  }

  getPasswordResetTemplate(otp) {
    return `
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Password Reset</title>
</head>
<body style="margin:0; padding:0; font-family:Roboto, Arial, sans-serif; background-color:#f2f4f7;">

  <table width="100%" cellpadding="0" cellspacing="0" style="background-color:#f2f4f7; padding:20px 0;">
    <tr>
      <td align="center">

        <!-- Container -->
        <table width="100%" cellpadding="0" cellspacing="0" style="max-width:500px; background:#ffffff; border-radius:8px; border:1px solid #e0e0e0;">
          
          <!-- Header -->
          <tr>
            <td style="padding:24px; text-align:center; border-bottom:1px solid #f0f0f0;">
              <h1 style="margin:0; font-size:20px; font-weight:600; color:#202124;">Fantasy League</h1>
            </td>
          </tr>

          <!-- Body -->
          <tr>
            <td style="padding:24px;">
              <h2 style="margin:0 0 16px; font-size:16px; font-weight:500; color:#202124;">Password Reset</h2>
              <p style="margin:0 0 24px; font-size:14px; color:#5f6368;">
                Use the code below to reset your password:
              </p>

              <!-- OTP Box -->
              <div style="text-align:center; margin:24px 0;">
                <div style="display:inline-block; padding:14px 24px; border:1px solid #dadce0; border-radius:6px; font-size:22px; font-weight:600; font-family:monospace; color:#202124; letter-spacing:3px; background:#f8f9fa;">
                  ${otp}
                </div>
                <p style="margin-top:12px; font-size:12px; color:#d93025;">⏰ Expires in 15 minutes</p>
              </div>

              <!-- Security Note -->
              <div style="background:#fce8e6; border:1px solid #f8b4b4; border-radius:6px; padding:12px; margin:20px 0;">
                <p style="margin:0; font-size:13px; color:#5f6368;">
                  <strong>Security:</strong> If you didn't request this, please contact support immediately.
                </p>
              </div>

              <p style="margin:0; font-size:13px; color:#5f6368;">
                This code can only be used once and will expire soon.
              </p>
            </td>
          </tr>

          <!-- Footer -->
          <tr>
            <td style="padding:16px; text-align:center; background:#f8f9fa; border-top:1px solid #e0e0e0; border-radius:0 0 8px 8px;">
              <p style="margin:0; font-size:12px; color:#9aa0a6;">
                © ${new Date().getFullYear()} Fantasy League. All rights reserved.
              </p>
            </td>
          </tr>

        </table>
      </td>
    </tr>
  </table>

</body>
</html>
    `;
  }

  getPasswordResetTextVersion(otp) {
    return `
Password Reset Request

We received a request to reset your Fantasy League account password. Use the verification code below to proceed with resetting your password.

Your reset code is: ${otp}

This code expires in 15 minutes.

Security Alert: If you didn't request a password reset, someone may be trying to access your account. Please contact support immediately.

For your security, this code can only be used once and will expire soon.

---
Fantasy League
Your Ultimate Sports Experience

This email was sent because a password reset was requested for your Fantasy League account.
© ${new Date().getFullYear()} Fantasy League. All rights reserved.
    `;
  }

  getFromEmail() {
    return process.env.EMAIL_USER || "noreply@fantasyleague.com";
  }

  isConfigured() {
    return this.transporter !== null;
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
    if (!this.transporter) throw new Error("Email service not configured");

    const mailOptions = {
      from: this.getFromEmail(),
      to: email,
      subject: subject,
      html: htmlContent,
      text: textContent,
    };

    return this.transporter.sendMail(mailOptions);
  }
}

module.exports = EmailService;