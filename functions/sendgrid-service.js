const sgMail = require('@sendgrid/mail');
const { getAdminAccountHTML, getAdminAccountText, getPasswordResetHTML, getPasswordResetText } = require('./email-templates');

class SendGridService {
  constructor() {
    this.apiKey = process.env.SENDGRID_API_KEY;
    this.fromEmail = process.env.SENDGRID_FROM_EMAIL || 'noreply@gospeedhub.com';
    this.fromName = process.env.SENDGRID_FROM_NAME || 'GoSpeed Hub';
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
        console.warn(" SendGrid API key not found. SendGrid functionality will be disabled.");
        console.warn("Expected environment variable: SENDGRID_API_KEY");
      }
    } catch (error) {
      console.error(" Failed to initialize SendGrid service:", error);
    }
  }

  async sendOTP(email, otp, displayName = "User") {
    if (!this.apiKey) throw new Error("SendGrid service not configured");

    console.log(`📧 SendGrid: Preparing to send OTP to ${email}`);

    const msg = {
      to: email,
      from: {
        email: this.fromEmail,
        name: this.fromName
      },
      subject: "GoSpeed Hub - Your Verification Code",
      text: this.getOTPTextVersion(otp, displayName),
      html: this.getOTPHTMLTemplate(otp, displayName),
      trackingSettings: {
        clickTracking: { enable: false, enableText: false },
        openTracking: { enable: false }
      },
      categories: ['otp', 'verification']
    };

    try {
      const response = await sgMail.send(msg);
      console.log(`✅ SendGrid OTP email sent successfully to ${email}`);
      return response;
    } catch (error) {
      console.error(` SendGrid failed to send OTP email to ${email}:`, error);
      throw error;
    }
  }

  async sendPasswordResetOTP(email, otp) {
    if (!this.apiKey) throw new Error("SendGrid service not configured");

    const msg = {
      to: email,
      from: {
        email: this.fromEmail,
        name: this.fromName
      },
      subject: "GoSpeed Hub - Password Reset Code",
      text: this.getPasswordResetTextVersion(otp),
      html: this.getPasswordResetHTMLTemplate(otp),
      trackingSettings: {
        clickTracking: { enable: false, enableText: false },
        openTracking: { enable: false }
      },
      categories: ['password-reset', 'security']
    };

    try {
      const response = await sgMail.send(msg);
      console.log(`✅ SendGrid password reset email sent successfully to ${email}`);
      return response;
    } catch (error) {
      console.error(` SendGrid failed to send password reset email to ${email}:`, error);
      throw error;
    }
  }

  async sendAdminInvite(email, inviteLink, role = "admin") {
    if (!this.apiKey) throw new Error("SendGrid service not configured");

    const msg = {
      to: email,
      from: {
        email: this.fromEmail,
        name: this.fromName
      },
      subject: "GoSpeed Hub Admin Invitation",
      text: this.getAdminInviteText(inviteLink, role),
      html: this.getAdminInviteHTML(inviteLink, role),
      trackingSettings: {
        clickTracking: { enable: false, enableText: false },
        openTracking: { enable: false }
      },
      categories: ['admin-invite']
    };

    try {
      const response = await sgMail.send(msg);
      console.log(`✅ SendGrid admin invite sent successfully to ${email}`);
      return response;
    } catch (error) {
      console.error(` SendGrid failed to send admin invite to ${email}:`, error);
      throw error;
    }
  }

  async sendAdminAccountDetails(email, password, role = "admin", displayName = "Admin", baseUrl = null) {
    if (!this.apiKey) throw new Error("SendGrid service not configured");

    const msg = {
      to: email,
      from: {
        email: this.fromEmail,
        name: this.fromName,
      },
      subject: "Your GoSpeed Hub Admin Account",
      text: getAdminAccountText(email, password, role, displayName, baseUrl),
      html: getAdminAccountHTML(email, password, role, displayName, baseUrl),
      trackingSettings: {
        clickTracking: { enable: false, enableText: false },
        openTracking: { enable: false }
      },
      categories: ['admin-account-creation']
    };

    try {
      const response = await sgMail.send(msg);
      console.log(`✅ SendGrid admin account details sent successfully to ${email}`);
      return response;
    } catch (error) {
      console.error(` SendGrid failed to send admin account details to ${email}:`, error);
      throw error;
    }
  }

  async sendPasswordResetLink(email, resetLink, displayName = "Admin") {
    if (!this.apiKey) throw new Error("SendGrid service not configured");

    const msg = {
      to: email,
      from: {
        email: this.fromEmail,
        name: this.fromName,
      },
      subject: "Reset Your GoSpeed Hub Password",
      text: getPasswordResetText(displayName, resetLink),
      html: getPasswordResetHTML(displayName, resetLink),
      trackingSettings: {
        clickTracking: { enable: false, enableText: false },
        openTracking: { enable: false }
      },
      categories: ['password-reset']
    };

    try {
      const response = await sgMail.send(msg);
      console.log(`✅ SendGrid password reset link sent successfully to ${email}`);
      return response;
    } catch (error) {
      console.error(` SendGrid failed to send password reset link to ${email}:`, error);
      throw error;
    }
  }

  // --- Professional Email Templates ---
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
        <table width="100%" cellpadding="0" cellspacing="0" style="max-width:500px; background:#ffffff; border-radius:8px; border:1px solid #e0e0e0;">
          <tr>
            <td style="padding:24px; text-align:center; border-bottom:1px solid #f0f0f0;">
              <h1 style="margin:0; font-size:20px; font-weight:600; color:#202124;">GoSpeed Hub</h1>
            </td>
          </tr>
          <tr>
            <td style="padding:24px;">
              <p style="margin:0 0 16px; font-size:16px; color:#202124;">Hi ${displayName},</p>
              <p style="margin:0 0 24px; font-size:14px; color:#5f6368;">
                Please verify your email address using the code below:
              </p>
              <div style="text-align:center; margin:24px 0;">
                <div style="display:inline-block; padding:14px 24px; border:1px solid #dadce0; border-radius:6px; font-size:22px; font-weight:600; font-family:monospace; color:#202124; letter-spacing:3px; background:#f8f9fa;">
                  ${otp}
                </div>
                <p style="margin-top:12px; font-size:12px; color:#d93025;">⏰ Expires in 10 minutes</p>
              </div>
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
          <tr>
            <td style="padding:16px; text-align:center; background:#f8f9fa; border-top:1px solid #e0e0e0; border-radius:0 0 8px 8px;">
              <p style="margin:0; font-size:12px; color:#9aa0a6;">
                © ${new Date().getFullYear()} GoSpeed Hub. All rights reserved.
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
        <table width="100%" cellpadding="0" cellspacing="0" style="max-width:500px; background:#ffffff; border-radius:8px; border:1px solid #e0e0e0;">
          <tr>
            <td style="padding:24px; text-align:center; border-bottom:1px solid #f0f0f0;">
              <h1 style="margin:0; font-size:20px; font-weight:600; color:#202124;">GoSpeed Hub</h1>
            </td>
          </tr>
          <tr>
            <td style="padding:24px;">
              <h2 style="margin:0 0 16px; font-size:16px; font-weight:500; color:#202124;">Password Reset</h2>
              <p style="margin:0 0 24px; font-size:14px; color:#5f6368;">
                Use the code below to reset your password:
              </p>
              <div style="text-align:center; margin:24px 0;">
                <div style="display:inline-block; padding:14px 24px; border:1px solid #dadce0; border-radius:6px; font-size:22px; font-weight:600; font-family:monospace; color:#202124; letter-spacing:3px; background:#f8f9fa;">
                  ${otp}
                </div>
                <p style="margin-top:12px; font-size:12px; color:#d93025;">⏰ Expires in 15 minutes</p>
              </div>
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
          <tr>
            <td style="padding:16px; text-align:center; background:#f8f9fa; border-top:1px solid #e0e0e0; border-radius:0 0 8px 8px;">
              <p style="margin:0; font-size:12px; color:#9aa0a6;">
                © ${new Date().getFullYear()} GoSpeed Hub. All rights reserved.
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

  getAdminInviteHTML(inviteLink, role) {
    return `
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Admin Invitation</title>
</head>
<body style="margin:0; padding:0; font-family:Roboto, Arial, sans-serif; background-color:#f2f4f7;">
  <table width="100%" cellpadding="0" cellspacing="0" style="background-color:#f2f4f7; padding:20px 0;">
    <tr>
      <td align="center">
        <table width="100%" cellpadding="0" cellspacing="0" style="max-width:520px; background:#ffffff; border-radius:10px; border:1px solid #e0e0e0;">
          <tr>
            <td style="padding:24px; text-align:center; border-bottom:1px solid #f0f0f0;">
              <h1 style="margin:0; font-size:20px; font-weight:600; color:#202124;">GoSpeed Hub</h1>
            </td>
          </tr>
          <tr>
            <td style="padding:24px;">
              <p style="margin:0 0 16px; font-size:16px; color:#202124;">Hello,</p>
              <p style="margin:0 0 24px; font-size:14px; color:#5f6368;">
                You have been invited to join the GoSpeed Hub admin console with the role of <strong>${role}</strong>.
              </p>
              <p style="margin:0 0 16px; font-size:14px; color:#5f6368;">
                Click the button below to create your admin account. This invitation link can only be used once.
              </p>
              <div style="text-align:center; margin:32px 0;">
                <a href="${inviteLink}" style="display:inline-block; padding:14px 28px; background-color:#1a73e8; color:#ffffff; text-decoration:none; border-radius:6px; font-weight:600;">
                  Accept Invitation
                </a>
              </div>
              <p style="margin:24px 0 0; font-size:13px; color:#5f6368;">
                If you did not expect this invitation, you can safely ignore this email.
              </p>
            </td>
          </tr>
          <tr>
            <td style="padding:16px; text-align:center; background:#f8f9fa; border-top:1px solid #e0e0e0; border-radius:0 0 10px 10px;">
              <p style="margin:0; font-size:12px; color:#9aa0a6;">
                © ${new Date().getFullYear()} GoSpeed Hub. All rights reserved.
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

  getAdminInviteText(inviteLink, role) {
    return `
You have been invited to join the GoSpeed Hub admin console as a ${role}.

Accept your invitation: ${inviteLink}

If you were not expecting this invitation, please ignore this email.

— GoSpeed Hub Team
    `;
  }

  getOTPTextVersion(otp, displayName) {
    return `
Hi ${displayName},

Welcome to GoSpeed Hub! To complete your registration and secure your account, please verify your email address using the code below.

Your verification code is: ${otp}

This code will expire in 10 minutes.

Security Notice: Never share this code with anyone. GoSpeed Hub will never ask for your verification code via phone or email.

If you didn't request this code, please ignore this email or contact our support team.

---
GoSpeed Hub
Your Ultimate Sports Experience
© ${new Date().getFullYear()} GoSpeed Hub. All rights reserved.
    `;
  }

  getPasswordResetTextVersion(otp) {
    return `
Password Reset Request

We received a request to reset your GoSpeed Hub account password. Use the verification code below to proceed with resetting your password.

Your reset code is: ${otp}

This code expires in 15 minutes.

Security Alert: If you didn't request a password reset, someone may be trying to access your account. Please contact support immediately.

For your security, this code can only be used once and will expire soon.

---
GoSpeed Hub
Your Ultimate Sports Experience
© ${new Date().getFullYear()} GoSpeed Hub. All rights reserved.
    `;
  }

  async sendWeeklySummary(email, displayName, htmlContent, textContent, subject) {
    if (!this.apiKey) throw new Error("SendGrid service not configured");
    const msg = {
      to: email,
      from: { email: this.fromEmail, name: this.fromName },
      subject: subject,
      text: textContent,
      html: htmlContent,
      trackingSettings: { clickTracking: { enable: false, enableText: false }, openTracking: { enable: false } }
    };
    try {
      return await sgMail.send(msg);
    } catch (error) {
      console.error(` SendGrid: Failed to send weekly summary to ${email}:`, error);
      throw error;
    }
  }

  isConfigured() { return !!this.apiKey; }
}

module.exports = SendGridService;
