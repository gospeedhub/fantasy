# Auto-Recalculation Control Scripts

This folder contains scripts to control the backend auto-recalculation feature that automatically recalculates fantasy league rankings when documents are deleted from Firebase collections.

## 📁 Files Included

### 1. `control-auto-recalculation.bat` (Windows Batch - Full Menu)
- **Interactive menu-driven interface**
- **Color-coded output**
- **Multiple options including testing**
- **Best for: Regular use and testing**

### 2. `control-auto-recalculation-quick.bat` (Windows Batch - Quick Commands)
- **Command-line arguments**
- **Fast execution**
- **Best for: Scripts and automation**

### 3. `control-auto-recalculation.ps1` (PowerShell - Advanced)
- **Better error handling**
- **Colored output**
- **JSON response parsing**
- **Best for: Advanced users**

## 🚀 Quick Start

### Option 1: Interactive Menu (Recommended)
```bash
# Double-click or run:
control-auto-recalculation.bat
```

### Option 2: Quick Commands
```bash
# Start auto-recalculation
control-auto-recalculation-quick.bat start

# Stop auto-recalculation  
control-auto-recalculation-quick.bat stop

# Check status
control-auto-recalculation-quick.bat status
```

### Option 3: PowerShell (Advanced)
```powershell
# Interactive menu
.\control-auto-recalculation.ps1

# Quick commands
.\control-auto-recalculation.ps1 start
.\control-auto-recalculation.ps1 stop
.\control-auto-recalculation.ps1 status
```

## ⚙️ Configuration

Before using these scripts, you need to:

1. **Update the authentication token** in the scripts:
   ```bash
   # Replace this line in all scripts:
   set "auth_token=your-admin-token"
   
   # With your actual admin token:
   set "auth_token=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9..."
   ```

2. **Ensure backend is running**:
   ```bash
   # Backend should be running on:
   http://localhost:3000
   ```

3. **Verify admin permissions**:
   - Your token must have admin privileges
   - Check `backend/middleware/auth.js` for admin requirements

## 🎯 What Auto-Recalculation Does

When **enabled**, the backend automatically:

- **Detects document deletions** from `gameweekStandings` collection
- **Detects document deletions** from `seasonalRankings` collection  
- **Recalculates rankings** using current data
- **Restores documents** with updated information
- **Triggers real-time updates** in the frontend

When **disabled**, manual recalculation is required for any changes.

## 🔧 Available Actions

### Start Auto-Recalculation
- Enables automatic recalculation
- Starts Firebase listeners
- Begins monitoring for changes

### Stop Auto-Recalculation
- Disables automatic recalculation
- Stops Firebase listeners
- Requires manual intervention for changes

### Check Status
- Shows current service status
- Displays active listeners
- Shows processing queue status

### Test Auto-Recalculation
- Deletes Week 6 document
- Monitors automatic restoration
- Useful for testing the system

## 🐛 Troubleshooting

### Common Issues:

1. **"Failed to start/stop service"**
   - Check if backend is running on localhost:3000
   - Verify admin authentication token
   - Check network connection

2. **"Authentication failed"**
   - Update the auth token in scripts
   - Ensure token has admin privileges
   - Check token expiration

3. **"Connection timeout"**
   - Verify backend server is running
   - Check firewall settings
   - Ensure port 3000 is accessible

### Debug Steps:

1. **Check backend logs**:
   ```bash
   # Look for these messages in backend console:
   [SUCCESS] DataChangeListenerService: All listeners started
   [INFO] Starting standings change listener...
   ```

2. **Test API directly**:
   ```bash
   curl -X GET "http://localhost:3000/api/automation/status" \
        -H "Authorization: Bearer YOUR_TOKEN"
   ```

3. **Verify Firebase connection**:
   - Check `serviceAccountKey.json` exists
   - Verify Firebase project ID
   - Test Firestore permissions

## 📊 Monitoring

### Backend Logs to Watch:
```
[SUCCESS] DataChangeListenerService: All listeners started
[INFO] Starting standings change listener...
[INFO] Starting seasonal rankings listener...
[REFRESHING] Recalculating standings for gameweek X
[SUCCESS] Standings change processed
```

### Frontend Indicators:
- Connection status shows "Live Updates"
- Real-time position changes
- Automatic UI updates

## 🔄 Workflow Example

1. **Start auto-recalculation**:
   ```bash
   control-auto-recalculation.bat
   # Choose option 1
   ```

2. **Test the system**:
   ```bash
   # Choose option 4 to test
   # This deletes Week 6 and watches it restore
   ```

3. **Monitor results**:
   - Check backend logs for recalculation
   - Watch frontend for real-time updates
   - Verify data integrity

4. **Stop when done**:
   ```bash
   # Choose option 2 to stop
   ```

## 📝 Notes

- **Auto-recalculation** only works when the backend is running
- **Firebase listeners** consume resources - stop when not needed
- **Testing** deletes real data - use with caution
- **Admin tokens** may expire - update as needed

## 🆘 Support

If you encounter issues:

1. Check backend console for error messages
2. Verify Firebase connection and permissions
3. Test API endpoints manually with curl
4. Check authentication token validity
5. Ensure all required services are running
