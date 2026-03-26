/**
 * Shared email templates for GoSpeed Hub Admin
 */

const getAdminAccountHTML = (email, password, role, displayName, baseUrl) => {
  const loginUrl = (baseUrl && baseUrl.length > 0) ? baseUrl : "https://gospeed-hub-admin.web.app/admin/login";
  return `
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Your Admin Account</title>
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
              <p style="margin:0 0 16px; font-size:16px; color:#202124;">Hello ${displayName},</p>
              <p style="margin:0 0 24px; font-size:14px; color:#5f6368;">
                A new admin account has been created for you on GoSpeed Hub with the role of <strong>${role}</strong>.
              </p>
              <div style="background:#f8f9fa; border-radius:8px; padding:20px; margin:24px 0;">
                <p style="margin:0 0 12px; font-size:14px; color:#202124;"><strong>Login Credentials:</strong></p>
                <p style="margin:0 0 8px; font-size:14px; color:#5f6368;">Email: <strong>${email}</strong></p>
                <p style="margin:0 0 0; font-size:14px; color:#5f6368;">Temporary Password: <strong>${password}</strong></p>
              </div>
              <p style="margin:0 0 24px; font-size:14px; color:#c5221f; font-weight:500;">
                For security reasons, you will be required to change your password upon your first login.
              </p>
              <div style="text-align:center; margin:32px 0;">
                <a href="${loginUrl}" style="display:inline-block; padding:12px 24px; background-color:#1a73e8; color:#ffffff; text-decoration:none; border-radius:6px; font-weight:600;">
                  Go to Admin Login
                </a>
              </div>
              <p style="margin:24px 0 0; font-size:13px; color:#5f6368;">
                If you did not expect this, please contact the system administrator.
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
};

const getAdminAccountText = (email, password, role, displayName, baseUrl) => {
  const loginUrl = (baseUrl && baseUrl.length > 0) ? baseUrl : "https://gospeed-hub-admin.web.app/admin/login";
  return `
Hello ${displayName},

A new admin account has been created for you on GoSpeed Hub as a ${role}.

Login Credentials:
Email: ${email}
Temporary Password: ${password}

For security reasons, you will be required to change your password upon your first login.

Admin Login: ${loginUrl}

If you were not expecting this, please contact the system administrator.

— GoSpeed Hub Team
  `;
};

const getPasswordResetHTML = (displayName, resetLink) => {
  return `
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Reset Your Password</title>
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
              <p style="margin:0 0 16px; font-size:16px; color:#202124;">Hello ${displayName},</p>
              <p style="margin:0 0 24px; font-size:14px; color:#5f6368;">
                We received a request to reset the password for your GoSpeed Hub admin account.
              </p>
              <div style="text-align:center; margin:32px 0;">
                <a href="${resetLink}" style="display:inline-block; padding:12px 24px; background-color:#1a73e8; color:#ffffff; text-decoration:none; border-radius:6px; font-weight:600;">
                  Reset Password
                </a>
              </div>
              <p style="margin:0 0 16px; font-size:14px; color:#5f6368;">
                If you did not request this, you can safely ignore this email. Your password will not change.
              </p>
              <p style="margin:24px 0 0; font-size:13px; color:#5f6368;">
                This link will expire in 1 hour.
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
};

const getPasswordResetText = (displayName, resetLink) => {
  return `
Hello ${displayName},

We received a request to reset the password for your GoSpeed Hub admin account.

Click the link below to reset your password:
${resetLink}

If you did not request this, you can safely ignore this email. Your password will not change.

This link will expire in 1 hour.

— GoSpeed Hub Team
  `;
};

module.exports = {
  getAdminAccountHTML,
  getAdminAccountText,
  getPasswordResetHTML,
  getPasswordResetText,
};
