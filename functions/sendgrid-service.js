const sgMail = require('@sendgrid/mail');

class SendGridService {
  constructor() {
    this.apiKey = process.env.SENDGRID_API_KEY;
    this.fromEmail = process.env.SENDGRID_FROM_EMAIL || 'noreply@fantasyleague.com';
    this.fromName = process.env.SENDGRID_FROM_NAME || 'Fantasy League';
    this.initializeService();
  }

  initializeService() {
    try {
      if (this.apiKey) {
        sgMail.setApiKey(this.apiKey);
        console.log("✅ SendGrid service initialized successfully");
        console.log("- API Key:", this.apiKey ? "SET" : "NOT SET");
        console.log("- From Email:", this.fromEmail);
        console.log("- From Name:", this.fromName);
      } else {
        console.warn("❌ SendGrid API key not found. SendGrid functionality will be disabled.");
        console.warn("Expected environment variable: SENDGRID_API_KEY");
      }
    } catch (error) {
      console.error("❌ Failed to initialize SendGrid service:", error);
    }
  }

  async sendOTP(email, otp, displayName = "User") {
    if (!this.apiKey) throw new Error("SendGrid service not configured");

    console.log(`📧 SendGrid: Preparing to send OTP to ${email}`);
    console.log(`📧 SendGrid: From email: ${this.fromEmail}`);
    console.log(`📧 SendGrid: From name: ${this.fromName}`);

    const msg = {
      to: email,
      from: {
        email: this.fromEmail,
        name: this.fromName
      },
      subject: "Fantasy League - Your Verification Code",
      text: this.getOTPTextVersion(otp, displayName),
      html: this.getOTPHTMLTemplate(otp, displayName),
      // SendGrid specific settings
      trackingSettings: {
        clickTracking: {
          enable: false,
          enableText: false
        },
        openTracking: {
          enable: false
        }
      },
      categories: ['otp', 'verification']
    };

    console.log(`📧 SendGrid: Message prepared for ${email}`);

    try {
      const response = await sgMail.send(msg);
      console.log(`✅ SendGrid OTP email sent successfully to ${email}`);
      console.log(`📧 SendGrid Response Status: ${response[0].statusCode}`);
      console.log(`📧 SendGrid Message ID: ${response[0].headers['x-message-id']}`);
      console.log(`📧 SendGrid Response Headers:`, response[0].headers);
      return response;
    } catch (error) {
      console.error(`❌ SendGrid failed to send OTP email to ${email}:`);
      console.error(`📧 SendGrid Error Code: ${error.code}`);
      console.error(`📧 SendGrid Error Message: ${error.message}`);
      console.error(`📧 SendGrid Error Response:`, error.response?.body);
      console.error(`📧 SendGrid Full Error:`, error);
      throw error;
    }
  }

  async sendPasswordResetOTP(email, otp) {
    if (!this.apiKey) throw new Error("SendGrid service not configured");

    console.log(`📧 SendGrid: Preparing to send password reset OTP to ${email}`);
    console.log(`📧 SendGrid: From email: ${this.fromEmail}`);
    console.log(`📧 SendGrid: From name: ${this.fromName}`);

    const msg = {
      to: email,
      from: {
        email: this.fromEmail,
        name: this.fromName
      },
      subject: "Fantasy League - Password Reset Code",
      text: this.getPasswordResetTextVersion(otp),
      html: this.getPasswordResetHTMLTemplate(otp),
      trackingSettings: {
        clickTracking: {
          enable: false,
          enableText: false
        },
        openTracking: {
          enable: false
        }
      },
      categories: ['password-reset', 'security']
    };

    console.log(`📧 SendGrid: Password reset message prepared for ${email}`);

    try {
      const response = await sgMail.send(msg);
      console.log(`✅ SendGrid password reset email sent successfully to ${email}`);
      console.log(`📧 SendGrid Response Status: ${response[0].statusCode}`);
      console.log(`📧 SendGrid Message ID: ${response[0].headers['x-message-id']}`);
      console.log(`📧 SendGrid Response Headers:`, response[0].headers);
      return response;
    } catch (error) {
      console.error(`❌ SendGrid failed to send password reset email to ${email}:`);
      console.error(`📧 SendGrid Error Code: ${error.code}`);
      console.error(`📧 SendGrid Error Message: ${error.message}`);
      console.error(`📧 SendGrid Error Response:`, error.response?.body);
      console.error(`📧 SendGrid Full Error:`, error);
      throw error;
    }
  }

  // --- Professional Email Templates (EXACT COPY from email-service.js) ---
  getOTPHTMLTemplate(otp, displayName) {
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

  getPasswordResetHTMLTemplate(otp) {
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

  getOTPTextVersion(otp, displayName) {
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

  /**
   * Send weekly summary email
   * @param {string} email - User email
   * @param {string} displayName - User display name
   * @param {string} htmlContent - HTML email content
   * @param {string} textContent - Plain text email content
   * @param {string} subject - Email subject
   */
  async sendWeeklySummary(email, displayName, htmlContent, textContent, subject) {
    if (!this.apiKey) throw new Error("SendGrid service not configured");

    console.log(`📧 SendGrid: Preparing to send weekly summary to ${email}`);

    const msg = {
      to: email,
      from: {
        email: this.fromEmail,
        name: this.fromName
      },
      subject: subject,
      text: textContent,
      html: htmlContent,
      // SendGrid specific settings
      trackingSettings: {
        clickTracking: {
          enable: false,
          enableText: false
        },
        openTracking: {
          enable: false
        }
      }
    };

    try {
      const result = await sgMail.send(msg);
      console.log(`✅ SendGrid: Weekly summary sent successfully to ${email}`);
      return result;
    } catch (error) {
      console.error(`❌ SendGrid: Failed to send weekly summary to ${email}:`, error);
      throw error;
    }
  }

  isConfigured() {
    return !!this.apiKey;
  }

  // SendGrid specific methods
  async getEmailStats() {
    if (!this.apiKey) return null;
    
    try {
      const response = await sgMail.request({
        method: 'GET',
        url: '/v3/stats',
        qs: {
          start_date: new Date(Date.now() - 7 * 24 * 60 * 60 * 1000).toISOString().split('T')[0],
          end_date: new Date().toISOString().split('T')[0]
        }
      });
      return response.body;
    } catch (error) {
      console.error('Failed to get email stats:', error);
      return null;
    }
  }
}

module.exports = SendGridService;
