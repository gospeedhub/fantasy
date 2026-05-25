# Admin Panel - Build & cPanel Deployment Guide

This guide explains how to build and deploy **only the admin panel** to cPanel hosting.

## Overview

The admin panel is part of your Flutter web app and can be accessed at routes starting with `/admin/*`. You have two options:

1. **Option A**: Build the full Flutter app but redirect to admin login by default
2. **Option B**: Build the full app and access admin routes directly

## Prerequisites

1. Flutter SDK installed (minimum version 3.8.1)
2. cPanel hosting account with FTP/File Manager access
3. Admin user account created (using `backend/scripts/create-admin.js`)

## Step 1: Build Flutter Web App

### Build Command

From your project root directory:

```bash
flutter build web --release --base-href /admin-panel/
```

**Note**: The `--base-href` flag sets the base path. Adjust this based on where you'll host it:
- Root domain: `--base-href /`
- Subdirectory: `--base-href /admin-panel/` (example)
- Subdomain: `--base-href /`

### Build Output

The built files will be in the `build/web/` directory:
```
build/web/
├── index.html
├── main.dart.js
├── flutter.js
├── assets/
└── ...
```

## Step 2: Configure for Admin-Only Access (Optional)

If you want the app to automatically redirect to admin login on load, you have two options:

### Option A: Modify Initial Route (Recommended for Admin-Only Build)

Create a separate entry point that redirects to admin login, or modify `main.dart` to check if you're building for admin-only.

### Option B: Use URL Hash Routing

Flutter web uses hash routing by default (`#` in URLs). Access the admin panel at:
```
https://yourdomain.com/#/admin/login
```

## Step 3: Deploy to cPanel

### Method 1: Using cPanel File Manager

1. **Login to cPanel**
   - Access your cPanel dashboard
   - Navigate to "File Manager"

2. **Navigate to Web Root**
   - Go to `public_html/` (for root domain)
   - Or create a subdirectory like `public_html/admin-panel/` (for subdirectory)

3. **Upload Files**
   - Select all files from `build/web/` directory
   - Upload them to your chosen directory
   - Wait for upload to complete

4. **Set Permissions**
   - Ensure `index.html` has `644` permissions
   - Folders should have `755` permissions

### Method 2: Using FTP/SFTP

1. **Connect via FTP Client** (FileZilla, Cyberduck, etc.)
   - Host: `ftp.yourdomain.com` or your cPanel FTP host
   - Username: Your cPanel username
   - Password: Your cPanel password
   - Port: 21 (FTP) or 22 (SFTP)

2. **Navigate to Web Root**
   - Connect to `public_html/` or your subdirectory

3. **Upload Files**
   - Upload all contents of `build/web/` directory
   - Maintain folder structure

### Method 3: Using Git (if available)

If your cPanel supports Git:

1. Initialize a git repository in your cPanel
2. Push your built files to the repository
3. Pull in cPanel

## Step 4: Configure .htaccess for Routing

Flutter web needs proper routing configuration. Create an `.htaccess` file in your web root:

### For Root Domain Deployment

Create `public_html/.htaccess`:

```apache
<IfModule mod_rewrite.c>
  RewriteEngine On
  RewriteBase /

  # Handle Flutter hash routing
  RewriteCond %{REQUEST_FILENAME} !-f
  RewriteCond %{REQUEST_FILENAME} !-d
  RewriteRule ^(.*)$ /index.html [L]
</IfModule>

# Enable compression
<IfModule mod_deflate.c>
  AddOutputFilterByType DEFLATE text/html text/plain text/xml text/css text/javascript application/javascript application/json
</IfModule>

# Cache static assets
<IfModule mod_expires.c>
  ExpiresActive On
  ExpiresByType image/jpg "access plus 1 year"
  ExpiresByType image/jpeg "access plus 1 year"
  ExpiresByType image/png "access plus 1 year"
  ExpiresByType image/gif "access plus 1 year"
  ExpiresByType image/svg+xml "access plus 1 year"
  ExpiresByType text/css "access plus 1 month"
  ExpiresByType application/javascript "access plus 1 month"
  ExpiresByType application/json "access plus 0 seconds"
</IfModule>

# Security headers
<IfModule mod_headers.c>
  Header set X-Content-Type-Options "nosniff"
  Header set X-Frame-Options "SAMEORIGIN"
  Header set X-XSS-Protection "1; mode=block"
</IfModule>
```

### For Subdirectory Deployment

If deploying to `public_html/admin-panel/`, create `public_html/admin-panel/.htaccess`:

```apache
<IfModule mod_rewrite.c>
  RewriteEngine On
  RewriteBase /admin-panel/

  # Handle Flutter hash routing
  RewriteCond %{REQUEST_FILENAME} !-f
  RewriteCond %{REQUEST_FILENAME} !-d
  RewriteRule ^(.*)$ /admin-panel/index.html [L]
</IfModule>

# Enable compression
<IfModule mod_deflate.c>
  AddOutputFilterByType DEFLATE text/html text/plain text/xml text/css text/javascript application/javascript application/json
</IfModule>

# Cache static assets
<IfModule mod_expires.c>
  ExpiresActive On
  ExpiresByType image/jpg "access plus 1 year"
  ExpiresByType image/jpeg "access plus 1 year"
  ExpiresByType image/png "access plus 1 year"
  ExpiresByType image/gif "access plus 1 year"
  ExpiresByType image/svg+xml "access plus 1 year"
  ExpiresByType text/css "access plus 1 month"
  ExpiresByType application/javascript "access plus 1 month"
  ExpiresByType application/json "access plus 0 seconds"
</IfModule>
```

## Step 5: Access the Admin Panel

### Direct URL Access

After deployment, access the admin panel at:

**For root domain:**
```
https://yourdomain.com/#/admin/login
```

**For subdirectory:**
```
https://yourdomain.com/admin-panel/#/admin/login
```

### Admin Routes

- Login: `/#/admin/login` (or `/admin-panel/#/admin/login`)
- Dashboard: `/#/admin/dashboard`
- Users: `/#/admin/users`
- Awards: `/#/admin/awards`
- Leaderboards: `/#/admin/leaderboards`
- Cron Jobs: `/#/admin/cron-jobs`
- Analytics: `/#/admin/analytics`
- Server Metrics: `/#/admin/server-metrics`
- Usage Logs: `/#/admin/usage-logs`

## Step 6: Environment Configuration

### Firebase Configuration

The Firebase configuration is already in `web/index.html`. If you need to change it:

1. Edit `web/index.html` before building
2. Rebuild the app
3. Redeploy

### Backend API Configuration

Ensure your backend API is accessible from your admin panel. The API URL is typically configured in:
- `.env` file (for development)
- Environment variables or configuration service

Make sure your backend is hosted and accessible at the configured URL.

## Troubleshooting

### Issue: 404 Errors on Page Refresh

**Solution**: Ensure `.htaccess` is properly configured and mod_rewrite is enabled in cPanel.

### Issue: Blank Page

**Possible Causes:**
1. Base href mismatch - rebuild with correct `--base-href`
2. JavaScript errors - check browser console
3. Firebase configuration issues
4. CORS issues with backend API

**Solution**: 
- Check browser console for errors
- Verify Firebase config in `index.html`
- Ensure backend API allows requests from your domain

### Issue: Routing Not Working

**Solution**: 
- Verify `.htaccess` file exists and is correct
- Check that mod_rewrite is enabled in cPanel
- Ensure you're using hash-based routing (`#`) in URLs

### Issue: Assets Not Loading

**Solution**:
- Check file permissions (644 for files, 755 for directories)
- Verify all files were uploaded
- Check browser console for 404 errors
- Ensure `assets/` folder and files are uploaded

### Issue: Cannot Login

**Solution**:
- Verify admin user exists in Firestore `adminUsers` collection
- Check that `isActive: true` in admin user document
- Verify Firebase Auth user exists with the same email
- Check browser console for authentication errors

## Quick Deployment Script

Create a deployment script to automate the process:

```bash
#!/bin/bash
# deploy-admin-panel.sh

# Build the Flutter web app
echo "Building Flutter web app..."
flutter build web --release --base-href /admin-panel/

# Optional: Compress for faster upload
echo "Compressing files..."
cd build/web
tar -czf admin-panel.tar.gz *

echo "Build complete! Files are in build/web/"
echo "Upload admin-panel.tar.gz to cPanel and extract in public_html/admin-panel/"
```

## Additional cPanel Configuration

### Enable GZIP Compression

In cPanel:
1. Go to "Optimize Website"
2. Enable "Compress content"
3. Select "Compress all content"

### SSL Certificate

Ensure you have an SSL certificate installed:
1. Go to "SSL/TLS Status" in cPanel
2. Install SSL certificate for your domain
3. Force HTTPS redirect if needed

### Error Pages

You can customize error pages, but for a single-page app, redirect everything to `index.html` (handled by `.htaccess`).

## Maintenance

### Updating the Admin Panel

1. Make your changes in the code
2. Rebuild: `flutter build web --release --base-href /admin-panel/`
3. Upload new files to cPanel (replace existing files)
4. Clear browser cache if needed

### Backup

Always backup your current deployment before updating:
1. Download current `build/web/` contents from cPanel
2. Or create a backup via cPanel "Backup" feature

## Notes

- **Firebase Configuration**: The Firebase config in `web/index.html` will be included in the build. Ensure it's correct before building.
- **Backend Dependencies**: The admin panel requires your backend API to be running and accessible.
- **Hash Routing**: Flutter web uses hash routing by default (`#` in URLs). This works well with cPanel and doesn't require server-side routing configuration.
- **File Size**: The built Flutter web app can be large (several MB). Ensure your cPanel account has sufficient storage.
- **Performance**: First load might be slow. Consider enabling compression and caching in cPanel.

## Support

If you encounter issues:
1. Check browser console for errors
2. Verify `.htaccess` configuration
3. Check cPanel error logs
4. Verify file permissions
5. Test Firebase connectivity
6. Verify backend API accessibility

