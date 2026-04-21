const admin = require("firebase-admin");
const ExcelJS = require("exceljs");

/**
 * UserExportService
 * Handles high-performance, stream-based exports of users to Excel.
 */
class UserExportService {
  /**
   * Export users based on a filter and pipe the Excel stream directly to the response.
   * @param {string} filter 'all', 'admin', 'normal', 'online'
   * @param {Object} res Express response object
   */
  /**
   * Export users based on a filter and pipe the Excel stream directly to the response.
   * @param {string} filter 'all', 'admin', 'normal', 'online'
   * @param {Object} res Express response object
   */
  /**
   * Export users based on a filter and pipe the Excel stream directly to the response.
   * @param {string} filter 'all', 'admin', 'normal', 'online'
   * @param {Object} res Express response object
   */
  async exportUsersToExcel(filter, res) {
    const timezoneOffset = parseInt(res.req.query.timezoneOffset) || 0;
    console.log(`[UserExport] Starting export for filter: ${filter}, Timezone Offset: ${timezoneOffset}`);

    // Set response headers for file download
    const filename = `users_export_${filter}_${new Date().toISOString().split("T")[0]}.xlsx`;
    res.setHeader("Content-Type", "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet");
    res.setHeader("Content-Disposition", `attachment; filename="${filename}"`);

    // Initialize the streaming workbook writer
    const workbook = new ExcelJS.stream.xlsx.WorkbookWriter({
      stream: res,
      useStyles: true,
      useSharedStrings: true,
    });

    const worksheet = workbook.addWorksheet("Users");

    // Define columns
    worksheet.columns = [
      { header: "User ID", key: "uid", width: 30 },
      { header: "Name", key: "displayName", width: 25 },
      { header: "Email", key: "email", width: 30 },
      { header: "User Type", key: "userType", width: 15 },
      { header: "Role", key: "role", width: 15 },
      { header: "Status", key: "status", width: 15 },
      { header: "Online", key: "isOnline", width: 12 },
      { header: "Total Points", key: "totalPoints", width: 15 },
      { header: "Total Referrals", key: "totalReferrals", width: 15 },
      { header: "Joined Date", key: "createdAt", width: 25 },
    ];

    const exportedUids = new Set();

    try {
      // 1. Handle Admin Users
      if (filter === "all" || filter === "admin" || filter === "online") {
        let adminQuery = admin.firestore().collection("adminUsers");
        if (filter === "online") {
          adminQuery = adminQuery.where("isOnline", "==", true);
        }
        await this._streamCollection(adminQuery, worksheet, exportedUids, "admin", timezoneOffset);
      }

      // 2. Handle Regular Users
      if (filter === "all" || filter === "normal" || filter === "online") {
        let userQuery = admin.firestore().collection("users");
        if (filter === "online") {
          userQuery = userQuery.where("isOnline", "==", true);
        }
        await this._streamCollection(userQuery, worksheet, exportedUids, "normal", timezoneOffset);
      }

      // Finish the workbook
      await worksheet.commit();
      await workbook.commit();
      console.log("[UserExport] Export completed successfully");
    } catch (error) {
      console.error("[UserExport] Error during export:", error);
      if (!res.headersSent) {
        res.status(500).json({ success: false, error: "Error generating export file" });
      }
    }
  }

  /**
   * Helper to stream a Firestore collection to the worksheet with batch lookups
   */
  async _streamCollection(query, worksheet, exportedUids, type, timezoneOffset) {
    const snapshotStream = query.stream();
    let batch = [];
    const BATCH_SIZE = 100;

    for await (const doc of snapshotStream) {
      if (exportedUids.has(doc.id)) continue;
      exportedUids.add(doc.id);
      
      batch.push({ id: doc.id, data: doc.data() });

      if (batch.length >= BATCH_SIZE) {
        await this._processBatch(batch, worksheet, type, timezoneOffset);
        batch = [];
      }
    }

    if (batch.length > 0) {
      await this._processBatch(batch, worksheet, type, timezoneOffset);
    }
  }

  /**
   * Enrich batch with points and hierarchy data
   */
  async _processBatch(batch, worksheet, type, timezoneOffset) {
    const db = admin.firestore();
    const uids = batch.map(b => b.id);

    // Bulk fetch points and referrals for the entire batch
    const [pointsSnap, hierarchySnap] = await Promise.all([
      db.getAll(...uids.map(uid => db.collection("userPoints").doc(uid))),
      db.getAll(...uids.map(uid => db.collection("referralHierarchy").doc(uid)))
    ]);

    const pointsMap = new Map(pointsSnap.map(s => [s.id, s.exists ? s.data() : null]));
    const hierarchyMap = new Map(hierarchySnap.map(s => [s.id, s.exists ? s.data() : null]));

    for (const item of batch) {
      const { id, data } = item;
      const pointsData = pointsMap.get(id);
      const hierarchyData = hierarchyMap.get(id);

      // Determine status
      let status = "Active";
      if (data.isBanned) status = "Banned";
      else if (data.isSuspended) status = "Suspended";
      else if (data.isActive === false) status = "Inactive";

      // Date conversion
      const rawDate = data.createdAt ? (data.createdAt.toDate ? data.createdAt.toDate() : new Date(data.createdAt)) : null;
      let formattedDate = "N/A";
      if (rawDate) {
        const localDate = new Date(rawDate.getTime() + (timezoneOffset * 60000));
        formattedDate = localDate.toISOString().replace("Z", "").replace("T", " ").substring(0, 19);
      }

      worksheet.addRow({
        uid: id,
        displayName: data.displayName || data.email || "N/A",
        email: data.email || "N/A",
        userType: type,
        role: data.role || (type === "admin" ? "admin" : "user"),
        status: status,
        isOnline: data.isOnline ? "Yes" : "No",
        totalPoints: pointsData?.totalPoints ?? data.totalPoints ?? 0,
        totalReferrals: hierarchyData?.totalNetwork ?? data.totalReferrals ?? 0,
        createdAt: formattedDate,
      }).commit();
    }
  }
}

module.exports = new UserExportService();
