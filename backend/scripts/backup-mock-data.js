const fs = require('fs').promises;
const path = require('path');

/**
 * Backup Script for Mock Data
 * 
 * Creates a backup of all mock data files before running the updater
 */

class MockDataBackup {
  constructor() {
    this.dataPath = path.join(__dirname, '../epl_mock_api/data');
    this.backupPath = path.join(__dirname, '../epl_mock_api/backup');
    this.timestamp = new Date().toISOString().replace(/[:.]/g, '-');
  }

  async createBackup() {
    console.log('[REFRESHING] Creating backup of mock data...');
    
    try {
      // Create backup directory
      const backupDir = path.join(this.backupPath, this.timestamp);
      await fs.mkdir(backupDir, { recursive: true });

      // Get all data files
      const files = await fs.readdir(this.dataPath);
      const jsonFiles = files.filter(file => file.endsWith('.json'));

      // Copy each file
      for (const file of jsonFiles) {
        const sourcePath = path.join(this.dataPath, file);
        const backupPath = path.join(backupDir, file);
        
        await fs.copyFile(sourcePath, backupPath);
        console.log(`[SUCCESS] Backed up ${file}`);
      }

      console.log(`[SUCCESS] Backup created successfully at: ${backupDir}`);
      return backupDir;
    } catch (error) {
      console.error('[ERROR] Backup failed:', error.message);
      throw error;
    }
  }

  async restoreBackup(backupDir) {
    console.log(`[REFRESHING] Restoring backup from: ${backupDir}`);
    
    try {
      const files = await fs.readdir(backupDir);
      const jsonFiles = files.filter(file => file.endsWith('.json'));

      for (const file of jsonFiles) {
        const sourcePath = path.join(backupDir, file);
        const targetPath = path.join(this.dataPath, file);
        
        await fs.copyFile(sourcePath, targetPath);
        console.log(`[SUCCESS] Restored ${file}`);
      }

      console.log('[SUCCESS] Backup restored successfully');
    } catch (error) {
      console.error('[ERROR] Restore failed:', error.message);
      throw error;
    }
  }

  async listBackups() {
    try {
      const backups = await fs.readdir(this.backupPath);
      console.log('📁 Available backups:');
      backups.forEach(backup => {
        console.log(`   - ${backup}`);
      });
      return backups;
    } catch (error) {
      console.log('📁 No backups found');
      return [];
    }
  }
}

module.exports = MockDataBackup;

// CLI usage
if (require.main === module) {
  const backup = new MockDataBackup();
  const command = process.argv[2];

  switch (command) {
    case 'create':
      backup.createBackup();
      break;
    case 'list':
      backup.listBackups();
      break;
    case 'restore':
      const backupDir = process.argv[3];
      if (!backupDir) {
        console.error('[ERROR] Please specify backup directory');
        process.exit(1);
      }
      backup.restoreBackup(backupDir);
      break;
    default:
      console.log('Usage:');
      console.log('  node backup-mock-data.js create    # Create backup');
      console.log('  node backup-mock-data.js list      # List backups');
      console.log('  node backup-mock-data.js restore <dir>  # Restore backup');
  }
}
