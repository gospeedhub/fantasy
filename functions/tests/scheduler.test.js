const CronJobRegistrationService = require("../services/CronJobRegistrationService");

// Mock Firestore references and batch operators
const mockBatchCommit = jest.fn().mockResolvedValue();
const mockBatchSet = jest.fn();
const mockBatch = jest.fn().mockReturnValue({
  set: mockBatchSet,
  commit: mockBatchCommit,
});

const mockDocGet = jest.fn();
const mockDocUpdate = jest.fn().mockResolvedValue();
const mockDocRef = jest.fn().mockReturnValue({
  get: mockDocGet,
  update: mockDocUpdate,
});

const mockCollectionAdd = jest.fn().mockResolvedValue();
const mockCollectionRef = jest.fn().mockReturnValue({
  doc: mockDocRef,
  add: mockCollectionAdd,
});

const mockFirestore = {
  batch: mockBatch,
  collection: mockCollectionRef,
};

// Mock firebase-admin firestore client
jest.mock("firebase-admin", () => {
  return {
    firestore: jest.fn().mockReturnValue(mockFirestore),
  };
});

// Formats date into specific components in UTC timezone
const getUTCComponents = (date) => {
  const formatter = new Intl.DateTimeFormat("en-US", {
    timeZone: "UTC",
    hour12: false,
    weekday: "long",
    hour: "numeric",
  });
  const parts = formatter.formatToParts(date);
  const result = {};
  for (const part of parts) {
    result[part.type] = part.value;
  }
  return {
    weekday: result.weekday,
    hour: parseInt(result.hour, 10),
  };
};

describe("Scheduler Cron Job Validation", () => {
  let registrationService;

  beforeEach(() => {
    jest.clearAllMocks();
    registrationService = new CronJobRegistrationService();
  });

  // Verify next execution calculations for different schedule patterns
  describe("Schedule Calculations", () => {
    test("calculates next execution for Tuesday morning", () => {
      const baseDate = new Date("2026-05-18T00:00:00Z");
      const schedule = "0 9 * * 2";
      const nextRun = registrationService.calculateNextRunTime(schedule, baseDate, "UTC");
      
      expect(nextRun).toBeDefined();
      const components = getUTCComponents(nextRun.toDate());
      expect(components.weekday).toBe("Tuesday");
      expect(components.hour).toBe(9);
    });

    test("calculates next execution for Monday night (9:00 PM)", () => {
      const baseDate = new Date("2026-05-18T00:00:00Z");
      const schedule = "0 21 * * 1";
      const nextRun = registrationService.calculateNextRunTime(schedule, baseDate, "UTC");
      
      expect(nextRun).toBeDefined();
      const components = getUTCComponents(nextRun.toDate());
      expect(components.weekday).toBe("Monday");
      expect(components.hour).toBe(21);
    });

    test("calculates next execution for Monday night (11:00 PM)", () => {
      const baseDate = new Date("2026-05-18T00:00:00Z");
      const schedule = "0 23 * * 1";
      const nextRun = registrationService.calculateNextRunTime(schedule, baseDate, "UTC");
      
      expect(nextRun).toBeDefined();
      const components = getUTCComponents(nextRun.toDate());
      expect(components.weekday).toBe("Monday");
      expect(components.hour).toBe(23);
    });

    test("calculates next execution for start of Tuesday (12:00 AM)", () => {
      const baseDate = new Date("2026-05-18T00:00:00Z");
      const schedule = "0 0 * * 2";
      const nextRun = registrationService.calculateNextRunTime(schedule, baseDate, "UTC");
      
      expect(nextRun).toBeDefined();
      const components = getUTCComponents(nextRun.toDate());
      expect(components.weekday).toBe("Tuesday");
      expect(components.hour).toBe(0);
    });

    test("handles invalid cron expressions with fallback next hour execution", () => {
      const schedule = "invalid cron expression";
      const fallbackRun = registrationService.calculateNextRunTime(schedule);
      
      expect(fallbackRun).toBeDefined();
      expect(fallbackRun.toDate().getTime()).toBeGreaterThan(Date.now());
    });

    test("calculates correct next execution in different timezones", () => {
      const baseDate = new Date("2026-05-18T12:00:00Z");
      const schedule = "0 9 * * *"; // Daily at 9:00 AM
      
      // Check New York timezone (EDT, UTC-4)
      const nextRunNY = registrationService.calculateNextRunTime(schedule, baseDate, "America/New_York");
      const formatterNY = new Intl.DateTimeFormat("en-US", {
        timeZone: "America/New_York",
        hour: "numeric",
      });
      expect(formatterNY.format(nextRunNY.toDate())).toBe("9 AM");

      // Check Tokyo timezone (JST, UTC+9)
      const nextRunTokyo = registrationService.calculateNextRunTime(schedule, baseDate, "Asia/Tokyo");
      const formatterTokyo = new Intl.DateTimeFormat("en-US", {
        timeZone: "Asia/Tokyo",
        hour: "numeric",
      });
      expect(formatterTokyo.format(nextRunTokyo.toDate())).toBe("9 AM");
    });
  });

  // Verify registration procedures write correct metadata states to Firestore
  describe("Cron Job Registration", () => {
    test("registers all cron jobs successfully when they do not exist in Firestore", async () => {
      mockDocGet.mockResolvedValue({ exists: false });

      const registeredCount = await registrationService.registerAllCronJobs();
      
      expect(registeredCount).toBeGreaterThan(0);
      expect(mockBatchSet).toHaveBeenCalled();
      expect(mockBatchCommit).toHaveBeenCalled();
    });

    test("merges job metadata when registry entries already exist in Firestore", async () => {
      mockDocGet.mockResolvedValue({
        exists: true,
        data: () => ({
          createdAt: "past-timestamp",
          lastExecutionTime: "some-timestamp",
          successCount: 5,
        }),
      });

      const registeredCount = await registrationService.registerAllCronJobs();
      
      expect(registeredCount).toBeGreaterThan(0);
      expect(mockBatchSet).toHaveBeenCalled();
      expect(mockBatchCommit).toHaveBeenCalled();
    });
  });

  // Verify logging executions correctly increments counters and creates logs
  describe("Job Execution Logging", () => {
    test("updates successful execution statistics and records status logs", async () => {
      const jobId = "send-weekly-summary";
      mockDocGet.mockResolvedValue({
        exists: true,
        data: () => ({
          jobName: "Weekly Summary Emails",
          schedule: "0 9 * * 2",
          successCount: 10,
          failureCount: 2,
        }),
      });

      await registrationService.logJobExecution(jobId, true, 2500);

      expect(mockDocUpdate).toHaveBeenCalledWith(expect.objectContaining({
        lastStatus: "success",
        lastDuration: 2500,
        successCount: 11,
        failureCount: 2,
      }));
      expect(mockCollectionAdd).toHaveBeenCalledWith(expect.objectContaining({
        jobId,
        status: "success",
        duration: 2500,
      }));
    });

    test("updates failure statistics and logs the returned error message", async () => {
      const jobId = "send-weekly-summary";
      mockDocGet.mockResolvedValue({
        exists: true,
        data: () => ({
          jobName: "Weekly Summary Emails",
          schedule: "0 9 * * 2",
          successCount: 10,
          failureCount: 2,
        }),
      });

      await registrationService.logJobExecution(jobId, false, 1200, "Connection refused");

      expect(mockDocUpdate).toHaveBeenCalledWith(expect.objectContaining({
        lastStatus: "failed",
        lastDuration: 1200,
        successCount: 10,
        failureCount: 3,
        lastErrorMessage: "Connection refused",
      }));
      expect(mockCollectionAdd).toHaveBeenCalledWith(expect.objectContaining({
        jobId,
        status: "failed",
        duration: 1200,
        errorMessage: "Connection refused",
      }));
    });
  });

  // Verify readable schedule helper produces formatted strings or fallback cron expression
  describe("Schedule Descriptions", () => {
    test("returns readable schedule next run string", () => {
      const schedule = "0 9 * * 2";
      const description = registrationService.getScheduleDescription(schedule);
      
      expect(description).toContain("Next run: ");
    });

    test("falls back to returning cron expression string when parsing fails", () => {
      const schedule = "invalid-schedule";
      const description = registrationService.getScheduleDescription(schedule);
      
      expect(description).toBe("invalid-schedule");
    });
  });
});
