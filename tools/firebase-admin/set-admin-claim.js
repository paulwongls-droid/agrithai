/**
 * One-off script to grant Firebase Auth custom claim { admin: true } to a user.
 *
 * Usage (PowerShell):
 *   cd tools/firebase-admin
 *   $env:GOOGLE_APPLICATION_CREDENTIALS="C:\path\to\serviceAccountKey.json"
 *   node .\set-admin-claim.js --uid "FIREBASE_AUTH_UID"
 *
 * Or with npm:
 *   npm run set-admin -- --uid "FIREBASE_AUTH_UID"
 */

const admin = require("firebase-admin");

function usageAndExit(message) {
  if (message) console.error(message);
  console.error(
    [
      "",
      "Usage:",
      "  node set-admin-claim.js --uid <FIREBASE_UID> [--unset]",
      "",
      "Required:",
      "  GOOGLE_APPLICATION_CREDENTIALS env var must point to a Firebase service account JSON key.",
      "",
      "Examples (PowerShell):",
      '  $env:GOOGLE_APPLICATION_CREDENTIALS="C:\\keys\\agrithai-service-account.json"',
      '  node .\\set-admin-claim.js --uid "abc123"',
      '  node .\\set-admin-claim.js --uid "abc123" --unset',
      "",
    ].join("\n"),
  );
  process.exit(2);
}

function parseArgs(argv) {
  const args = { uid: "", unset: false };
  for (let i = 2; i < argv.length; i += 1) {
    const a = argv[i];
    if (a === "--uid") {
      args.uid = String(argv[i + 1] ?? "").trim();
      i += 1;
      continue;
    }
    if (a === "--unset") {
      args.unset = true;
      continue;
    }
    if (a === "--help" || a === "-h") {
      usageAndExit();
    }
    usageAndExit(`Unknown arg: ${a}`);
  }
  if (!args.uid) usageAndExit("Missing --uid.");
  return args;
}

async function main() {
  const { uid, unset } = parseArgs(process.argv);

  // Uses Application Default Credentials from GOOGLE_APPLICATION_CREDENTIALS.
  if (!admin.apps.length) {
    admin.initializeApp({
      credential: admin.credential.applicationDefault(),
    });
  }

  const user = await admin.auth().getUser(uid);
  const prior = user.customClaims ?? {};

  const next = { ...prior };
  if (unset) {
    delete next.admin;
  } else {
    next.admin = true;
  }

  await admin.auth().setCustomUserClaims(uid, next);

  console.log(
    unset
      ? `OK: removed admin claim for uid=${uid}`
      : `OK: set admin=true for uid=${uid}`,
  );
  console.log("Note: user must sign out/in (or refresh token) to see new claim.");
}

main().catch((err) => {
  console.error("Failed to set custom claim.");
  console.error(err?.stack || err);
  process.exit(1);
});

