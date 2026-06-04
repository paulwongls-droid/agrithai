/**
 * Rating aggregates on users/{uid} (cross-user writes blocked for clients).
 *
 * Callable only: Firestore in some regions (e.g. asia-southeast3) cannot attach
 * Gen2 Firestore triggers — Eventarc returns "Trigger region is not supported".
 * The Flutter app calls [syncTransactionReviewRating] after each review write.
 */
const admin = require("firebase-admin");
const {onCall, HttpsError} = require("firebase-functions/v2/https");
const {Translate} = require("@google-cloud/translate").v2;

const MANUAL_PARTY = "manual";

/** @type {Translate | null} */
let translateClient = null;

function getTranslate() {
  if (!translateClient) {
    translateClient = new Translate();
  }
  return translateClient;
}

/**
 * Matches Dart [inferListingContentLocaleFromCopy] for legacy docs.
 * @param {string} title
 * @param {string} description
 * @returns {'th'|'en'}
 */
function inferListingContentLocale(title, description) {
  const sample = String(title || "").trim() || String(description || "").trim();
  if (!sample) {
    return "th";
  }
  let thai = 0;
  let latin = 0;
  for (let i = 0; i < sample.length; ) {
    const codePoint = sample.codePointAt(i);
    i += codePoint > 0xffff ? 2 : 1;
    if (codePoint >= 0xe00 && codePoint <= 0xe7f) {
      thai++;
    } else if (
      (codePoint >= 0x41 && codePoint <= 0x5a) ||
      (codePoint >= 0x61 && codePoint <= 0x7a)
    ) {
      latin++;
    }
  }
  if (thai === 0 && latin > 0) {
    return "en";
  }
  if (latin > thai * 2 && latin >= 3) {
    return "en";
  }
  return "th";
}

/**
 * Plain-text translation only: avoids `is-html` treating descriptions with `<`
 * as HTML (which breaks or skips translation). Long strings are chunked under
 * Translate batch limits.
 * @param {import('@google-cloud/translate').v2.Translate} translate
 * @param {string} text
 * @param {'th'|'en'} sourceLang
 * @param {'th'|'en'} targetLang
 */
async function translatePlainText(translate, text, sourceLang, targetLang) {
  const trimmed = String(text || "").trim();
  if (!trimmed) {
    return "";
  }
  const opts = {from: sourceLang, to: targetLang, format: "text"};
  const maxLen = 4500;
  if (trimmed.length <= maxLen) {
    const [tr] = await translate.translate(trimmed, opts);
    return typeof tr === "string" ? tr : "";
  }
  const chunks = [];
  let rest = trimmed;
  while (rest.length > 0) {
    if (rest.length <= maxLen) {
      chunks.push(rest);
      break;
    }
    let cut = rest.lastIndexOf("\n", maxLen);
    if (cut < maxLen * 0.45) {
      cut = maxLen;
    }
    chunks.push(rest.slice(0, cut));
    rest = rest.slice(cut).replace(/^\s+/, "");
  }
  const [translations] = await translate.translate(chunks, opts);
  if (Array.isArray(translations)) {
    return translations.join("\n");
  }
  return typeof translations === "string" ? translations : "";
}

/**
 * ISO-ish detection narrowed to th/en with heuristic fallback.
 * @param {import('@google-cloud/translate').v2.Translate} translate
 */
async function detectThOrEn(translate, text) {
  const t = String(text || "").trim();
  if (!t) {
    return "th";
  }
  const sample = t.length > 800 ? t.slice(0, 800) : t;
  try {
    const [det] = await translate.detect(sample);
    if (det && det.language) {
      const code = String(det.language).toLowerCase().slice(0, 2);
      if (code === "th") {
        return "th";
      }
      if (code === "en") {
        return "en";
      }
    }
  } catch (err) {
    console.warn("detectThOrEn failed", err);
  }
  return inferListingContentLocale(t, "");
}

function getFirestore() {
  if (!admin.apps.length) {
    admin.initializeApp();
  }
  return admin.firestore();
}

/**
 * @param {FirebaseFirestore.Firestore} db
 * @param {FirebaseFirestore.Transaction} t
 * @param {FirebaseFirestore.DocumentReference} reviewRef
 * @param {string} transactionId
 * @param {string} reviewId
 */
async function applyRatingAggregateInTransaction(
  db,
  t,
  reviewRef,
  transactionId,
  reviewId,
) {
  const revSnap = await t.get(reviewRef);
  if (!revSnap.exists) {
    return {skipped: true, reason: "no_review"};
  }

  const review = revSnap.data();
  if (review.aggregateApplied === true) {
    return {skipped: true, reason: "already_applied"};
  }

  const authorId = String(review.authorId || "").trim();
  if (!authorId || reviewId !== authorId) {
    return {skipped: true, reason: "author_mismatch"};
  }

  const score = Number(review.score);
  if (Number.isNaN(score) || score < 0 || score > 5) {
    return {skipped: true, reason: "bad_score"};
  }

  const txRef = db.collection("transactions").doc(transactionId);
  const txSnap = await t.get(txRef);
  if (!txSnap.exists) {
    return {skipped: true, reason: "no_tx"};
  }

  const tx = txSnap.data();
  if (tx.status !== "completed") {
    return {skipped: true, reason: "tx_not_completed"};
  }

  const buyerId = String(tx.buyerId || "").trim();
  const sellerId = String(tx.sellerId || "").trim();
  if (authorId !== buyerId && authorId !== sellerId) {
    return {skipped: true, reason: "author_not_party"};
  }

  const recipientId = authorId === buyerId ? sellerId : buyerId;
  if (!recipientId || recipientId === MANUAL_PARTY) {
    return {skipped: true, reason: "no_recipient"};
  }

  const userRef = db.collection("users").doc(recipientId);
  const userSnap = await t.get(userRef);
  const data = userSnap.exists ? userSnap.data() : {};

  const countRaw = data.ratingCount;
  const count =
    typeof countRaw === "number"
      ? Math.max(0, Math.floor(countRaw))
      : Math.max(0, parseInt(String(countRaw || 0), 10) || 0);

  const avg = Number(data.rating) || 0;
  let sum =
    data.ratingSum !== undefined && data.ratingSum !== null
      ? Number(data.ratingSum)
      : avg * count;
  if (Number.isNaN(sum)) {
    sum = avg * count;
  }

  const nextCount = count + 1;
  const nextSum = sum + score;
  const nextAvg = nextCount > 0 ? nextSum / nextCount : 0;

  t.set(
    userRef,
    {
      rating: nextAvg,
      ratingCount: nextCount,
      ratingSum: nextSum,
      ratingUpdatedAt: admin.firestore.FieldValue.serverTimestamp(),
    },
    {merge: true},
  );

  t.set(
    reviewRef,
    {
      aggregateApplied: true,
      aggregateAppliedAt: admin.firestore.FieldValue.serverTimestamp(),
    },
    {merge: true},
  );

  return {skipped: false, recipientId, score};
}

exports.syncTransactionReviewRating = onCall(
  {
    region: "asia-southeast1",
    enforceAppCheck: false,
  },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) {
      throw new HttpsError("unauthenticated", "Sign in required.");
    }

    const transactionIdRaw = request.data?.transactionId;
    const transactionId =
      typeof transactionIdRaw === "string" ? transactionIdRaw.trim() : "";
    if (!transactionId) {
      throw new HttpsError("invalid-argument", "transactionId is required.");
    }

    const db = getFirestore();
    const reviewRef = db
      .collection("transactions")
      .doc(transactionId)
      .collection("reviews")
      .doc(uid);

    let result;
    try {
      result = await db.runTransaction(async (t) => {
        return applyRatingAggregateInTransaction(
          db,
          t,
          reviewRef,
          transactionId,
          uid,
        );
      });
    } catch (err) {
      console.error("syncTransactionReviewRating transaction error", err);
      throw new HttpsError("internal", "Could not update rating.");
    }

    if (result.skipped) {
      if (result.reason === "already_applied") {
        return {ok: true, duplicate: true};
      }
      console.warn("syncTransactionReviewRating skipped", result.reason);
      throw new HttpsError(
        "failed-precondition",
        result.reason || "rating_sync_skipped",
      );
    }

    console.log("syncTransactionReviewRating ok", {
      transactionId,
      recipientId: result.recipientId,
      score: result.score,
    });
    return {ok: true};
  },
);

/**
 * Fills listings/{id}.titleTranslated and descriptionTranslated using
 * Cloud Translation. Seller may always re-sync; any signed-in user may
 * invoke when at least one machine translation field is still empty
 * (first-time fill / legacy docs) so buyers can populate cache.
 *
 * Requires Cloud Translation API enabled and the Functions service account
 * granted roles/cloudtranslate.user.
 */
exports.syncListingTranslations = onCall(
  {
    region: "asia-southeast1",
    enforceAppCheck: false,
    timeoutSeconds: 120,
    memory: "512MiB",
  },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) {
      throw new HttpsError("unauthenticated", "Sign in required.");
    }

    const listingIdRaw = request.data?.listingId;
    const listingId =
      typeof listingIdRaw === "string" ? listingIdRaw.trim() : "";
    if (!listingId) {
      throw new HttpsError("invalid-argument", "listingId is required.");
    }

    const db = getFirestore();
    const ref = db.collection("listings").doc(listingId);
    const snap = await ref.get();
    if (!snap.exists) {
      throw new HttpsError("not-found", "Listing not found.");
    }

    const data = snap.data() || {};
    const sellerId = String(data.sellerId || "").trim();
    const title = String(data.title || "");
    const description = String(data.description || "");
    const titleTr = String(data.titleTranslated || "").trim();
    const descTr = String(data.descriptionTranslated || "").trim();
    const needsTitleTr = title.trim().length > 0 && !titleTr;
    const needsDescTr = description.trim().length > 0 && !descTr;
    const isSeller = Boolean(sellerId && sellerId === uid);
    if (!isSeller) {
      if (!needsTitleTr && !needsDescTr) {
        throw new HttpsError(
          "permission-denied",
          "Translations are already filled; only the seller can re-sync.",
        );
      }
    } else if (!sellerId) {
      throw new HttpsError("failed-precondition", "Listing has no sellerId.");
    }

    const translate = getTranslate();

    let titleSrc = "th";
    try {
      if (title.trim()) {
        titleSrc = await detectThOrEn(translate, title);
      }
    } catch (err) {
      console.warn("syncListingTranslations title detect error", err);
      titleSrc = inferListingContentLocale(title, description);
    }

    let descSrc = "th";
    try {
      if (description.trim()) {
        descSrc = await detectThOrEn(translate, description);
      }
    } catch (err) {
      console.warn("syncListingTranslations description detect error", err);
      descSrc = inferListingContentLocale(title, description);
    }

    const titleTarget = titleSrc === "th" ? "en" : "th";
    const descTarget = descSrc === "th" ? "en" : "th";

    let titleTranslated = "";
    let descriptionTranslated = "";
    let titleWritten = false;
    let descriptionWritten = false;

    try {
      if (title.trim()) {
        titleTranslated = await translatePlainText(
          translate,
          title,
          titleSrc,
          titleTarget,
        );
      }
      titleWritten = true;
    } catch (err) {
      console.error("syncListingTranslations title translate error", err);
    }

    try {
      if (description.trim()) {
        descriptionTranslated = await translatePlainText(
          translate,
          description,
          descSrc,
          descTarget,
        );
      }
      descriptionWritten = true;
    } catch (err) {
      console.error(
        "syncListingTranslations description translate error",
        err,
      );
    }

    if (!titleWritten && !descriptionWritten) {
      return {ok: false, reason: "translate_failed"};
    }

    const patch = {
      titleSourceLocale: titleSrc,
      descriptionSourceLocale: descSrc,
      contentLocale: titleSrc,
      translationUpdatedAt: admin.firestore.FieldValue.serverTimestamp(),
    };
    if (titleWritten) {
      patch.titleTranslated = titleTranslated;
    }
    if (descriptionWritten) {
      patch.descriptionTranslated = descriptionTranslated;
    }

    await ref.update(patch);

    return {
      ok: true,
      wroteTitle: titleWritten,
      wroteDescription: descriptionWritten,
    };
  },
);

/**
 * Admin-only: hard block / unblock a Firebase Auth user by toggling `disabled`.
 * Also records an audit log entry in Firestore.
 *
 * Call with: { uid: string, disabled: boolean, reason?: string }
 */
exports.setUserDisabled = onCall(
  {
    region: "asia-southeast1",
    enforceAppCheck: false,
    timeoutSeconds: 30,
  },
  async (request) => {
    const actorUid = request.auth?.uid;
    if (!actorUid) {
      throw new HttpsError("unauthenticated", "Sign in required.");
    }
    if (request.auth?.token?.admin !== true) {
      throw new HttpsError("permission-denied", "Admin access required.");
    }

    const uidRaw = request.data?.uid;
    const targetUid = typeof uidRaw === "string" ? uidRaw.trim() : "";
    if (!targetUid) {
      throw new HttpsError("invalid-argument", "uid is required.");
    }
    const disabled = request.data?.disabled === true;
    const reasonRaw = request.data?.reason;
    const reason =
      typeof reasonRaw === "string" ? reasonRaw.trim().slice(0, 500) : "";

    if (!admin.apps.length) {
      admin.initializeApp();
    }

    try {
      await admin.auth().updateUser(targetUid, {disabled});
      if (disabled) {
        await admin.auth().revokeRefreshTokens(targetUid);
      }
    } catch (err) {
      console.error("setUserDisabled updateUser failed", err);
      throw new HttpsError("internal", "Could not update user state.");
    }

    try {
      await admin.firestore().collection("adminActions").add({
        type: "setUserDisabled",
        targetUid,
        disabled,
        reason,
        actorUid,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    } catch (err) {
      console.warn("setUserDisabled audit log failed", err);
    }

    return {ok: true, uid: targetUid, disabled};
  },
);
