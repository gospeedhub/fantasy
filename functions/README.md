# GoSpeed Hub Backend

This directory contains the active backend for the Fantasy League platform. It is a Firebase Functions project built with Node.js, Express, Firebase Admin, scheduled functions, callable functions, Pub/Sub workers, Firestore triggers, and operational scripts.

The exported HTTP API is `api` in `index.js`, which wraps the Express app from `express_app.js`.

## Scope

The backend supports:

- User registration, authentication-adjacent workflows, referrals, account deletion, and profile/device tracking.
- Fantasy team, draft team, weekly performance, scoring, unified points, team score, and leaderboard APIs.
- Prediction APIs, admin prediction controls, winner selection, awards, and knockout/bracket workflows.
- Premier League/API-Football data sync, mock EPL data, active season data, master data, fixtures, standings, players, and statistics.
- Admin APIs for users, analytics, logs, server metrics, cron jobs, API-Football usage, awards, winners, user points, active data, and master data.
- Scheduled automation for reminders, cleanup jobs, prediction notifications, gameweek updates, real-time scoring checks, fixture completion, weekly summaries, API usage aggregation, live fixture heartbeat, dynamic scheduler watchdog, system health aggregation, and daily roster sync.
- Email/OTP/password reset workflows using the configured email service.
- Firebase callable functions for SSO tickets, admin invites, admin user creation, email verification, password reset, and email service controls.

## Project Structure

```text
functions/
├── index.js                # Firebase function exports
├── express_app.js          # Express API mounted as the `api` function
├── scheduler.js            # Scheduled Firebase Functions
├── routes/                 # User and admin API route modules
├── services/               # Business logic and integrations
├── models/                 # Backend data models
├── middleware/             # Auth and route middleware
├── config/                 # Runtime app configuration
├── tests/                  # Jest tests
├── env.example             # Local environment variable template
├── package.json            # Node scripts and dependencies
└── package-lock.json       # Locked dependency versions
```

## Main Entry Points

- `index.js`: initializes Firebase Admin, sets global function options, exports the Express API, callable functions, Pub/Sub worker, scheduled functions, and Firestore trigger handlers.
- `express_app.js`: configures Express middleware, CORS, rate limiting, telemetry, static assets, user APIs, admin APIs, mock data endpoints, and route error handling.
- `scheduler.js`: defines scheduled jobs used by automation and operational workflows.
- `services/ExecutionBridgeService.js`: dispatches named cron/manual jobs from admin controls and Pub/Sub workers.

## Setup

Prerequisites:

- Node.js 22, matching `package.json`.
- Firebase CLI installed and authenticated.
- Access to the `gospeed-hub` Firebase project or the intended project for your environment.
- Firebase Admin credentials through the emulator/runtime environment or secure local application default credentials.

Install dependencies:

```bash
cd functions
npm install
```

Create local environment configuration:

```bash
cp env.example .env
```

Fill in `.env` with the email provider and Firebase values needed for your local environment. Do not commit real `.env` values or service credentials.

## Running Locally

Start the Firebase Functions emulator from this directory:

```bash
npm run serve
```

The local HTTP API is served by the `api` function. With the default project ID, the base URL is:

```text
http://127.0.0.1:5001/gospeed-hub/us-central1/api
```

Use that full URL as the Flutter/admin `BACKEND_URL` or `LOCALHOST_URL` when targeting the Functions emulator.

Example admin panel command:

```bash
cd ../gospeed_hub_admin_panel
flutter run -d chrome \
  --dart-define=ENVIRONMENT=local \
  --dart-define=USE_HOSTED_SERVER=false \
  --dart-define=LOCALHOST_URL=http://127.0.0.1:5001/gospeed-hub/us-central1/api
```

Production backend URL:

```text
https://us-central1-gospeed-hub.cloudfunctions.net/api
```

## Firebase Function Exports

Important exports from `index.js`:

- `api`: Express HTTP API.
- `onManualCronTrigger`: callable function used by admin tooling to enqueue a manual cron job.
- `onManualCronTriggerWorker`: Pub/Sub worker that executes queued manual cron jobs.
- `getSSOTicket` and `consumeSSOTicket`: cross-portal SSO handoff.
- Email and password-reset callables: `requestEmailOtp`, `verifyEmailOtp`, `requestPasswordResetOtp`, `requestPasswordResetLink`, `verifyPasswordResetToken`, and `verifyPasswordResetOtp`.
- Admin callables: `createAdminInvite`, `createAdminUser`, `updateAdminProfile`, and email service controls.
- Scheduled jobs exported from `scheduler.js`.
- `trackUserDevice`: Firestore trigger for user session/device tracking.

## Scripts

Useful package scripts:

```bash
npm test
npm run lint
npm run test:core
npm run test:scheduler <jobId>
npm run serve
npm run shell
npm run deploy
npm run logs
```

There are additional one-off scripts in `scripts/` for audits, backfills, data seeding, FPL/API sync, weekly email dry runs, observability initialization, endpoint tests, and cron job testing.

## Deployment

Deploy Functions:

```bash
cd functions
npm run deploy
```

View logs:

```bash
npm run logs
```

## Configuration Notes

- Keep `.env` local and private.
- Keep Firebase service account files and production API keys out of source control.
- CORS, environment checks, and runtime configuration live in `config/app_config.js`.
- The admin panel and main Flutter app should point to the deployed Functions URL in production and the full emulator `api` URL locally.

